-- Создание денормализованной таблицы
DROP TABLE IF EXISTS partner_1.well_measurement_flat;

CREATE TABLE partner_1.well_measurement_flat (
    field_code       VARCHAR(30),
    field_name       VARCHAR(150),
    region_name      VARCHAR(100),
    well_code        VARCHAR(40),
    well_type        VARCHAR(20),
    well_status      VARCHAR(20),
    parameter_code   VARCHAR(30),
    parameter_name   VARCHAR(120),
    unit_name        VARCHAR(30),
    measured_at      TIMESTAMPTZ,
    device_code      VARCHAR(30),
    device_type      VARCHAR(80),
    manufacturer     VARCHAR(100),
    operator_full_name VARCHAR(200),
    measured_value   NUMERIC(14,4),
    quality_flag     VARCHAR(20)
);

-- Наполнение 1000 строк
INSERT INTO partner_1.well_measurement_flat
SELECT
    'SYN-FLD-' || lpad(((n-1)/100 + 1)::text, 3, '0'),
    'Месторождение ' || ((n-1)/100 + 1),
    CASE ((n-1)/100 + 1) % 3
        WHEN 0 THEN 'Северный регион'
        WHEN 1 THEN 'Центральный регион'
        ELSE 'Южный регион'
    END,
    'SYN-W-' || lpad(((n-1)%100 + 1)::text, 3, '0'),
    'production',
    'active',
    CASE (n % 4)
        WHEN 0 THEN 'OIL_RATE'
        WHEN 1 THEN 'WATER_CUT'
        WHEN 2 THEN 'RESERVOIR_PRESSURE'
        ELSE 'TEMPERATURE'
    END,
    CASE (n % 4)
        WHEN 0 THEN 'Дебит нефти'
        WHEN 1 THEN 'Обводнённость'
        WHEN 2 THEN 'Пластовое давление'
        ELSE 'Температура'
    END,
    CASE (n % 4)
        WHEN 0 THEN 'м3/сут'
        WHEN 1 THEN '%'
        WHEN 2 THEN 'МПа'
        ELSE '°C'
    END,
    TIMESTAMPTZ '2024-01-01' + (n || ' hours')::interval,
    'SYN-MDEV-' || lpad((n % 10 + 1)::text, 3, '0'),
    CASE (n % 3)
        WHEN 0 THEN 'Дебитомер'
        WHEN 1 THEN 'Манометрический комплекс'
        ELSE 'Уровнемер'
    END,
    'Завод ' || chr(65 + (n % 3)),
    CASE (n % 10)
        WHEN 0 THEN 'Иванов Иван Иванович'
        WHEN 1 THEN 'Петров Пётр Петрович'
        WHEN 2 THEN 'Сидоров Сидор Сидорович'
        WHEN 3 THEN 'Кузнецов Алексей Николаевич'
        WHEN 4 THEN 'Смирнов Сергей Владимирович'
        WHEN 5 THEN 'Попов Андрей Викторович'
        WHEN 6 THEN 'Васильев Василий Васильевич'
        WHEN 7 THEN 'Соколов Николай Александрович'
        WHEN 8 THEN 'Михайлов Михаил Юрьевич'
        ELSE 'Новиков Дмитрий Сергеевич'
    END,
    (10 + (n % 90))::numeric(14,4),
    'valid'
FROM generate_series(1, 1000) AS n;


-- =========================================================
-- ЧАСТЬ 1. Нарушение 1НФ: ФИО одной строкой
-- =========================================================
SELECT operator_full_name,
       split_part(operator_full_name, ' ', 1) AS last_name,
       split_part(operator_full_name, ' ', 2) AS first_name,
       split_part(operator_full_name, ' ', 3) AS middle_name
FROM partner_1.well_measurement_flat
LIMIT 5;

-- Создаём таблицу в 1НФ
DROP TABLE IF EXISTS partner_1.well_measurement_1nf;

CREATE TABLE partner_1.well_measurement_1nf AS
SELECT
    field_code, field_name, region_name,
    well_code, well_type, well_status,
    parameter_code, parameter_name, unit_name,
    measured_at,
    device_code, device_type, manufacturer,
    split_part(operator_full_name, ' ', 1) AS last_name,
    split_part(operator_full_name, ' ', 2) AS first_name,
    split_part(operator_full_name, ' ', 3) AS middle_name,
    measured_value, quality_flag
FROM partner_1.well_measurement_flat;


SELECT COUNT(*) AS rows_1nf FROM partner_1.well_measurement_1nf;
-- 1000
select * from partner_1.well_measurement_1nf
-- =========================================================
-- ЧАСТЬ 2. Аномалия ВСТАВКИ
-- =========================================================
-- Пытаемся добавить новый параметр DENSITY без замера
INSERT INTO partner_1.well_measurement_1nf
(field_code, field_name, region_name, well_code, well_type, well_status,
 parameter_code, parameter_name, unit_name, measured_at,
 device_code, device_type, manufacturer,
 last_name, first_name, middle_name, measured_value, quality_flag)
VALUES
('SYN-FLD-001', 'Месторождение 1', 'Северный регион', 'SYN-W-001', 'production', 'active',
 'DENSITY', 'Плотность нефти', 'кг/м3', NOW(),
 'SYN-MDEV-001', 'Дебитомер', 'Завод А',
 'Иванов', 'Иван', 'Иванович', 850.0, 'valid');

SELECT * FROM partner_1.well_measurement_1nf WHERE parameter_code = 'DENSITY';
-- Фиктивная строка — аномалия вставки

-- =========================================================
-- ЧАСТЬ 3. Аномалия ОБНОВЛЕНИЯ
-- =========================================================
UPDATE partner_1.well_measurement_1nf
SET field_name = 'Северное (новое)'
WHERE field_code = 'SYN-FLD-001';

SELECT COUNT(*) AS rows_updated
FROM partner_1.well_measurement_1nf
WHERE field_code = 'SYN-FLD-001';
-- ~100 строк. Столько пришлось бы править

-- =========================================================
-- ЧАСТЬ 4. Аномалия УДАЛЕНИЯ
-- =========================================================
SELECT COUNT(*) AS device_rows
FROM partner_1.well_measurement_1nf
WHERE device_code = 'SYN-MDEV-001';
-- ~100 строк

DELETE FROM partner_1.well_measurement_1nf
WHERE device_code = 'SYN-MDEV-001';

SELECT COUNT(*) AS device_rows_after
FROM partner_1.well_measurement_1nf
WHERE device_code = 'SYN-MDEV-001';
-- 0. Информация о приборе исчезла

-- =========================================================
-- ЧАСТЬ 5. Чистка
-- =========================================================
-- Восстанавливаем данные (пересоздаём таблицу)
DROP TABLE IF EXISTS partner_1.well_measurement_1nf;

