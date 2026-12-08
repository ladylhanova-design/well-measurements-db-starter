-- =========================================================
-- ЧАСТЬ 1. 2НФ: выносим параметры, приборы, операторов
-- =========================================================
DROP TABLE IF EXISTS partner_1.measurement_parameter_2nf;
CREATE TABLE partner_1.measurement_parameter_2nf AS
SELECT DISTINCT
    ROW_NUMBER() OVER (ORDER BY parameter_code) AS parameter_id,
    parameter_code, parameter_name, unit_name
FROM partner_1.well_measurement_flat;

DROP TABLE IF EXISTS partner_1.measuring_device_2nf;
CREATE TABLE partner_1.measuring_device_2nf AS
SELECT DISTINCT
    ROW_NUMBER() OVER (ORDER BY device_code) AS device_id,
    device_code, device_type, manufacturer
FROM partner_1.well_measurement_flat;

DROP TABLE IF EXISTS partner_1.measurement_operator_2nf;
CREATE TABLE partner_1.measurement_operator_2nf AS
SELECT DISTINCT
    ROW_NUMBER() OVER (ORDER BY last_name, first_name, middle_name) AS operator_id,
    last_name, first_name, middle_name
FROM (
    SELECT
        split_part(operator_full_name, ' ', 1) AS last_name,
        split_part(operator_full_name, ' ', 2) AS first_name,
        split_part(operator_full_name, ' ', 3) AS middle_name
    FROM partner_1.well_measurement_flat
) t;

-- Таблица 2НФ
DROP TABLE IF EXISTS partner_1.well_measurement_2nf;
CREATE TABLE partner_1.well_measurement_2nf AS
SELECT
    w.field_code, w.well_code, w.measured_at,
    p.parameter_id, d.device_id, o.operator_id,
    w.measured_value, w.quality_flag
FROM partner_1.well_measurement_flat w
JOIN partner_1.measurement_parameter_2nf p ON p.parameter_code = w.parameter_code
JOIN partner_1.measuring_device_2nf d ON d.device_code = w.device_code
JOIN partner_1.measurement_operator_2nf o
  ON o.last_name = split_part(w.operator_full_name, ' ', 1)
 AND o.first_name = split_part(w.operator_full_name, ' ', 2)
 AND o.middle_name = split_part(w.operator_full_name, ' ', 3);

SELECT COUNT(*) AS rows_2nf FROM partner_1.well_measurement_2nf;
-- 1000

-- =========================================================
-- ЧАСТЬ 2. 3НФ: выносим месторождения и скважины
-- =========================================================
DROP TABLE IF EXISTS partner_1.source_field_3nf;
CREATE TABLE partner_1.source_field_3nf AS
SELECT DISTINCT field_code, field_name, region_name
FROM partner_1.well_measurement_flat;

DROP TABLE IF EXISTS partner_1.source_well_3nf;
CREATE TABLE partner_1.source_well_3nf AS
SELECT DISTINCT well_code, field_code, well_type, well_status
FROM partner_1.well_measurement_flat;

-- Сессии
DROP TABLE IF EXISTS partner_1.measurement_session_3nf;
CREATE TABLE partner_1.measurement_session_3nf AS
SELECT
    ROW_NUMBER() OVER () AS session_id,
    well_code, device_id, operator_id, measured_at
FROM partner_1.well_measurement_2nf;

-- Замеры (факты)
DROP TABLE IF EXISTS partner_1.well_measurement_3nf;
CREATE TABLE partner_1.well_measurement_3nf AS
SELECT
    s.session_id, w.parameter_id, w.measured_value, w.quality_flag
FROM partner_1.well_measurement_2nf w
JOIN partner_1.measurement_session_3nf s
  ON s.well_code = w.well_code
 AND s.measured_at = w.measured_at;

SELECT COUNT(*) AS rows_3nf FROM partner_1.well_measurement_3nf;
-- 1000

-- =========================================================
-- ЧАСТЬ 3. Проверка: данные не потерялись
-- =========================================================
SELECT 'flat' AS table_name, COUNT(*) FROM partner_1.well_measurement_flat
UNION ALL SELECT '2nf', COUNT(*) FROM partner_1.well_measurement_2nf
UNION ALL SELECT '3nf', COUNT(*) FROM partner_1.well_measurement_3nf;
-- Везде 1000