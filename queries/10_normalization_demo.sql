-- Демонстрация нормализации: широкая таблица → 3НФ.
-- Показывает аномалии вставки/обновления/удаления в денормализованной модели
-- и их отсутствие в нормализованной partner_1.
-- Выполнять после ddl/01_create_schema_tables.sql и data/02-03.

-- =========================================================
-- ЧАСТЬ 1. Денормализованная таблица well_measurement_flat
-- =========================================================
DROP TABLE IF EXISTS partner_1.well_measurement_flat;

CREATE TABLE partner_1.well_measurement_flat AS
SELECT
    sf.field_code, sf.field_name, sf.region_name,
    sw.well_code, sw.well_type,
    mp.parameter_code, mp.parameter_name, mp.unit_name,
    ms.measured_at,
    d.device_code, d.device_type, d.manufacturer,
    o.operator_code,
    o.last_name || ' ' || o.first_name || COALESCE(' ' || o.middle_name, '') AS operator_full_name,
    wm.measured_value, wm.quality_flag
FROM partner_1.well_measurement wm
JOIN partner_1.measurement_session ms ON ms.session_id = wm.session_id
JOIN partner_1.source_well sw ON sw.source_well_id = ms.source_well_id
JOIN partner_1.source_field sf ON sf.source_field_id = sw.source_field_id
JOIN partner_1.measurement_parameter mp ON mp.parameter_id = wm.parameter_id
JOIN partner_1.measuring_device d ON d.device_id = ms.device_id
JOIN partner_1.measurement_operator o ON o.operator_id = ms.operator_id;

SELECT COUNT(*) AS total_rows FROM partner_1.well_measurement_flat;
-- Ожидаемо: 34 400 строк.

SELECT COUNT(*) AS copies_of_parameter_name
FROM partner_1.well_measurement_flat
WHERE parameter_name = 'Дебит нефти';
-- Ожидаемо: 4 300 копий.

-- =========================================================
-- ЧАСТЬ 1.5. Аномалия 1НФ: ФИО оператора одной строкой
-- =========================================================
-- В плоской таблице ФИО хранится одной строкой — нарушение 1НФ.
SELECT DISTINCT operator_full_name
FROM partner_1.well_measurement_flat
LIMIT 5;

-- В нормализованной модели — три атомарных поля:
SELECT operator_id, last_name, first_name, middle_name
FROM partner_1.measurement_operator
ORDER BY operator_id LIMIT 5;
-- =========================================================
-- ЧАСТЬ 2. Аномалия ВСТАВКИ
-- =========================================================
INSERT INTO partner_1.well_measurement_flat
(field_code, field_name, region_name, well_code, well_type,
 parameter_code, parameter_name, unit_name, measured_at,
 device_code, device_type, manufacturer,
 operator_code, operator_full_name, measured_value, quality_flag)
VALUES
('SYN-FLD-001','Северное тестовое месторождение 01','Северный учебный регион',
 'SYN-W-001','production',
 'DENSITY','Плотность нефти','кг/м3','2024-01-01 00:00:00+05',
 'SYN-MDEV-001','Дебитомер','Учебный приборостроительный завод А',
 'SYN-OP-001','Иванов Иван Иванович', 850.0, 'valid');

SELECT * FROM partner_1.well_measurement_flat WHERE parameter_code = 'DENSITY';
-- Фиктивная строка без реального замера — аномалия вставки.

-- В нормализованной модели — одна строка в справочник:
INSERT INTO partner_1.measurement_parameter
(parameter_code, parameter_name, unit_name, min_value, max_value, description)
VALUES ('DENSITY','Плотность нефти','кг/м3', 700, 1100, 'Плотность нефти.')
ON CONFLICT (parameter_code) DO NOTHING;

-- =========================================================
-- ЧАСТЬ 3. Аномалия ОБНОВЛЕНИЯ
-- =========================================================
UPDATE partner_1.well_measurement_flat
SET field_name = 'Северное месторождение (новое)'
WHERE field_code = 'SYN-FLD-001';

SELECT COUNT(*) AS rows_updated_in_flat
FROM partner_1.well_measurement_flat
WHERE field_name = 'Северное месторождение (новое)';
-- ~3 440 строк.

-- В нормализованной модели — одна строка:
UPDATE partner_1.source_field
SET field_name = 'Северное месторождение (новое)'
WHERE field_code = 'SYN-FLD-001';

-- =========================================================
-- ЧАСТЬ 4. Аномалия УДАЛЕНИЯ
-- =========================================================
SELECT COUNT(*) AS mdev_012_rows
FROM partner_1.well_measurement_flat
WHERE device_code = 'SYN-MDEV-012';

DELETE FROM partner_1.well_measurement_flat
WHERE device_code = 'SYN-MDEV-012';

SELECT COUNT(*) AS mdev_012_rows_after_delete
FROM partner_1.well_measurement_flat
WHERE device_code = 'SYN-MDEV-012';
-- 0

-- В нормализованной модели справочник приборов не тронут:
SELECT device_code, device_type, manufacturer, calibration_date
FROM partner_1.measuring_device WHERE device_code = 'SYN-MDEV-012';

-- =========================================================
-- ЧАСТЬ 5. 1НФ → 2НФ → 3НФ (комментарии)
-- =========================================================
-- 1НФ: атомарные значения. Ключ: (well_code, measured_at, parameter_code).
-- 2НФ: выносим атрибуты, зависящие от ЧАСТИ ключа.
-- 3НФ: выносим транзитивные зависимости.

-- =========================================================
-- ЧАСТЬ 6. Уборка
-- =========================================================
UPDATE partner_1.source_field
SET field_name = 'Северное тестовое месторождение 01'
WHERE field_code = 'SYN-FLD-001';

DELETE FROM partner_1.measurement_parameter
WHERE parameter_code = 'DENSITY';

DROP TABLE IF EXISTS partner_1.well_measurement_flat;