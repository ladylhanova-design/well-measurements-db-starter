-- Эксперимент с индексами: EXPLAIN ANALYZE до и после.
-- Выполнять в базе, где уже есть partner_1 с данными (4 300 сессий, 34 400 замеров).
-- Показывает, как partial-индекс и BRIN влияют на план выполнения.

-- =========================================================
-- ЧАСТЬ 0. Какие индексы есть сейчас
-- =========================================================
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'partner_1' AND indexname LIKE 'idx_p1%'
ORDER BY indexname;

-- =========================================================
-- ЧАСТЬ 1. Partial-индекс: ДО
-- =========================================================
-- Удаляем partial-индекс, чтобы снять план «до».
DROP INDEX IF EXISTS partner_1.idx_p1_session_valid_well_time;

-- Снимаем EXPLAIN без partial-индекса.
EXPLAIN (ANALYZE, BUFFERS)
SELECT ms.session_id, ms.measured_at, wm.measured_value
FROM partner_1.measurement_session ms
JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
WHERE ms.source_well_id = 1
  AND ms.quality_status = 'valid'
  AND mp.parameter_code = 'OIL_RATE'
ORDER BY ms.measured_at DESC
LIMIT 10;

-- =========================================================
-- ЧАСТЬ 2. Partial-индекс: ПОСЛЕ
-- =========================================================
-- Создаём partial-индекс обратно.
CREATE INDEX IF NOT EXISTS idx_p1_session_valid_well_time
    ON partner_1.measurement_session (source_well_id, measured_at DESC)
    WHERE quality_status = 'valid';

-- Снимаем EXPLAIN с partial-индексом.
EXPLAIN (ANALYZE, BUFFERS)
SELECT ms.session_id, ms.measured_at, wm.measured_value
FROM partner_1.measurement_session ms
JOIN partner_1.well_measurement wm ON wm.session_id = ms.session_id
JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
WHERE ms.source_well_id = 1
  AND ms.quality_status = 'valid'
  AND mp.parameter_code = 'OIL_RATE'
ORDER BY ms.measured_at DESC
LIMIT 10;

-- =========================================================
-- ЧАСТЬ 3. BRIN: ДО
-- =========================================================
DROP INDEX IF EXISTS partner_1.idx_p1_session_measured_at_brin;

EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*)
FROM partner_1.measurement_session
WHERE measured_at BETWEEN '2024-01-01' AND '2024-12-31';

-- =========================================================
-- ЧАСТЬ 4. BRIN: ПОСЛЕ
-- =========================================================
CREATE INDEX IF NOT EXISTS idx_p1_session_measured_at_brin
    ON partner_1.measurement_session USING BRIN (measured_at);

EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*)
FROM partner_1.measurement_session
WHERE measured_at BETWEEN '2024-01-01' AND '2024-12-31';