--1 Бизнес-вопрос: «Как менялись средние дебит нефти и обводнённость по месторождениям по кварталам?»

WITH session_metrics AS (
    SELECT
        ms.session_id,
        sf.field_code,
        sf.field_name,
        date_trunc('quarter', ms.measured_at)::date AS quarter_start,
        MAX(wm.measured_value) FILTER (WHERE mp.parameter_code = 'OIL_RATE') AS oil_rate,
        MAX(wm.measured_value) FILTER (WHERE mp.parameter_code = 'WATER_CUT') AS water_cut
    FROM partner_1.measurement_session ms
    JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
    JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
    JOIN partner_1.source_well sw ON sw.source_well_id = ms.source_well_id
    JOIN partner_1.source_field sf ON sf.source_field_id = sw.source_field_id
    WHERE ms.quality_status = 'valid'
      AND wm.quality_flag = 'valid'
    GROUP BY ms.session_id, sf.field_code, sf.field_name,
             date_trunc('quarter', ms.measured_at)
)
SELECT
    field_code,
    field_name,
    quarter_start,
    COUNT(*) AS sessions_count,
    ROUND(AVG(oil_rate), 2) AS avg_oil_rate,
    ROUND(AVG(water_cut), 2) AS avg_water_cut
FROM session_metrics
GROUP BY field_code, field_name, quarter_start
ORDER BY quarter_start, field_code;


--2 Бизнес-вопрос: «Как менялся дебит нефти конкретной скважины по месяцам, и насколько он отличается от предыдущего месяца?»

WITH well_monthly AS (
    SELECT
        sw.source_well_id,
        sf.field_code,
        sw.well_code,
        date_trunc('month', ms.measured_at)::date AS month_start,
        AVG(wm.measured_value) FILTER (WHERE mp.parameter_code = 'OIL_RATE') AS avg_oil_rate
    FROM partner_1.source_well sw
    JOIN partner_1.source_field sf ON sf.source_field_id = sw.source_field_id
    JOIN partner_1.measurement_session ms ON ms.source_well_id = sw.source_well_id
    JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
    JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
    WHERE ms.quality_status = 'valid'
      AND wm.quality_flag = 'valid'
      AND sf.field_code = 'SYN-FLD-001'
      AND sw.well_code = 'SYN-W-001'
    GROUP BY sw.source_well_id, sf.field_code, sw.well_code,
             date_trunc('month', ms.measured_at)
)
SELECT
    field_code,
    well_code,
    month_start,
    ROUND(avg_oil_rate, 2) AS avg_oil_rate,
    ROUND(LAG(avg_oil_rate) OVER (PARTITION BY source_well_id ORDER BY month_start), 2)
        AS prev_month_rate,
    ROUND(avg_oil_rate - LAG(avg_oil_rate) OVER (PARTITION BY source_well_id ORDER BY month_start), 2)
        AS delta_vs_prev
FROM well_monthly
ORDER BY month_start;



--3 Бизнес-вопрос: «Какие скважины дают обводнённость выше средней по своему месторождению?»
SELECT
    sf.field_code,
    sw.well_code,
    ms.measured_at,
    wm.measured_value AS water_cut_pct
FROM partner_1.measurement_session ms
JOIN partner_1.source_well sw ON sw.source_well_id = ms.source_well_id
JOIN partner_1.source_field sf ON sf.source_field_id = sw.source_field_id
JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
WHERE mp.parameter_code = 'WATER_CUT'
  AND ms.quality_status = 'valid'
  AND wm.quality_flag = 'valid'
  AND wm.measured_value > (
        SELECT AVG(wm2.measured_value)
        FROM partner_1.well_measurement wm2
        JOIN partner_1.measurement_session ms2 ON ms2.session_id = wm2.session_id
        JOIN partner_1.source_well sw2 ON sw2.source_well_id = ms2.source_well_id
        WHERE sw2.source_field_id = sw.source_field_id   -- ← вот эта связь с внешним запросом
          AND wm2.parameter_id = mp.parameter_id
          AND ms2.quality_status = 'valid'
    )
ORDER BY sf.field_code, wm.measured_value DESC
LIMIT 20;


--4 Бизнес-вопрос: «Какие 5 скважин в каждом месторождении имеют самую высокую обводнённость в последнем периоде?»
WITH ranked AS (
    SELECT
        sf.field_code,
        sw.well_code,
        ms.period_no,
        wm.measured_value AS water_cut,
        RANK() OVER (
            PARTITION BY sf.field_code, ms.period_no
            ORDER BY wm.measured_value DESC
        ) AS rn
    FROM partner_1.source_field sf
    JOIN partner_1.source_well sw ON sw.source_field_id = sf.source_field_id
    JOIN partner_1.measurement_session ms ON ms.source_well_id = sw.source_well_id
    JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
    JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
    WHERE mp.parameter_code = 'WATER_CUT'
      AND ms.quality_status = 'valid'
      AND wm.quality_flag = 'valid'
      AND ms.period_no = (SELECT MAX(period_no) FROM partner_1.measurement_session)
)
SELECT *
FROM ranked
WHERE rn <= 5
ORDER BY field_code, rn;



-- 5 Бизнес-вопрос: «По каким приборам доля сомнительных/отклонённых сессий выше?»
SELECT
    d.device_code,
    d.device_type,
    COUNT(ms.session_id) AS total_sessions,
    COUNT(*) FILTER (WHERE ms.quality_status = 'valid') AS valid_sessions,
    COUNT(*) FILTER (WHERE ms.quality_status <> 'valid') AS problematic_sessions,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE ms.quality_status <> 'valid')
        / NULLIF(COUNT(ms.session_id), 0),
        2
    ) AS problem_share_pct
FROM partner_1.measuring_device d
LEFT JOIN partner_1.measurement_session ms ON ms.device_id = d.device_id
GROUP BY d.device_code, d.device_type
ORDER BY problem_share_pct DESC NULLS LAST;