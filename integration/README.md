# Интеграционные скрипты

Интеграционные SQL-файлы предназначены для общей базы `test`, в которой уже существуют и заполнены `frac_core`, `frac_mart` и `partner_1`.

Порядок:
1. `06_create_cross_domain_views.sql`
2. `../queries/07_integration_validation.sql`

Скрипты создают только представления в `frac_mart`; исходные данные не изменяются.
