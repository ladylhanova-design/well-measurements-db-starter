-- Функция: процент изменения дебита нефти между двумя периодами.
-- Возвращает NULL, если:
--   * нет замера в одном из периодов;
--   * базовый дебит = 0 (деление на ноль невозможно);
--   * замер отклонён (quality_flag <> 'valid') или сессия не valid.

CREATE OR REPLACE FUNCTION partner_1.oil_rate_change_pct(
    p_well_id       bigint,
    p_period_from   int,
    p_period_to     int
) RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
    v_from numeric;
    v_to   numeric;
BEGIN
    SELECT wm.measured_value INTO v_from
    FROM partner_1.measurement_session ms
    JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
    JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
    WHERE ms.source_well_id = p_well_id
      AND ms.period_no = p_period_from
      AND mp.parameter_code = 'OIL_RATE'
      AND ms.quality_status = 'valid'
      AND wm.quality_flag = 'valid';

    SELECT wm.measured_value INTO v_to
    FROM partner_1.measurement_session ms
    JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
    JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
    WHERE ms.source_well_id = p_well_id
      AND ms.period_no = p_period_to
      AND mp.parameter_code = 'OIL_RATE'
      AND ms.quality_status = 'valid'
      AND wm.quality_flag = 'valid';

    IF v_from IS NULL OR v_to IS NULL THEN
        RETURN NULL;
    END IF;

    IF v_from = 0 THEN
        RETURN NULL;
    END IF;

    RETURN ROUND((v_to - v_from) / v_from * 100, 2);
END;
$$;

COMMENT ON FUNCTION partner_1.oil_rate_change_pct(bigint, int, int) IS
'Процент изменения дебита нефти между двумя периодами. NULL при отсутствии данных или нулевом базовом значении.';


-- 1) Нормальный случай: скважина 1, период 0 → 1
SELECT partner_1.oil_rate_change_pct(1, 0, 1) AS change_pct;

-- 2) Период не существует → должен вернуть NULL (а не ошибку)
SELECT partner_1.oil_rate_change_pct(1, 0, 999) AS change_pct_null_period;

-- 3) Скважина не существует → должен вернуть NULL
SELECT partner_1.oil_rate_change_pct(9999, 0, 1) AS change_pct_null_well;