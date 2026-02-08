CREATE DATABASE IF NOT EXISTS restaurant_db;
USE restaurant_db;

CREATE TABLE IF NOT EXISTS menu (
    id UInt32 COMMENT 'Уникальный идентификатор блюда',
    dish_name LowCardinality(String) COMMENT 'Название блюда',
    category LowCardinality(String) COMMENT 'Категория: закуска, основное, десерт, напиток',
    price Decimal(10, 2) COMMENT 'Цена в рублях',
    weight_grams Nullable(UInt16) COMMENT 'Вес порции в граммах (может быть не указан для напитков)',
    is_vegetarian Bool DEFAULT false COMMENT 'Признак вегетарианского блюда (хранится как UInt8)',
    created_at DateTime DEFAULT now() COMMENT 'Дата добавления в меню'
)
ENGINE = MergeTree()
ORDER BY (category, id)
PARTITION BY category
COMMENT 'Меню ресторана с блюдами по категориям';

INSERT INTO menu (id, dish_name, category, price, weight_grams, is_vegetarian) VALUES
(1, 'Салат Цезарь', 'закуска', 350.00, 280, false),
(2, 'Брускетта с томатами', 'закуска', 220.00, 150, true),
(3, 'Стейк Рибай', 'основное', 890.00, 350, false),
(4, 'Паста Карбонара', 'основное', 420.00, 320, false),
(5, 'Тирамису', 'десерт', 320.00, 180, true),
(6, 'Чизкейк', 'десерт', 280.00, 150, true),
(7, 'Капучино', 'напиток', 180.00, NULL, true),
(8, 'Свежевыжатый сок', 'напиток', 250.00, NULL, true),
(9, 'Греческий салат', 'закуска', 290.00, 300, true),
(10, 'Суп-пюре грибной', 'основное', 310.00, 350, true);

SELECT * FROM menu ORDER BY category, id;

-- --- CREATE (INSERT) добавляем ещё одну запись ---
INSERT INTO menu (id, dish_name, category, price, weight_grams, is_vegetarian) VALUES
(11, 'Мохито', 'напиток', 350.00, NULL, true);


SELECT * FROM menu;

-- Выборка с условием: только десерты дешевле 300 руб
SELECT id, dish_name, category, price 
FROM menu 
WHERE category = 'десерт' AND price < 300;

-- Агрегация: средняя цена по категориям
SELECT category, count() AS cnt, avg(price) AS avg_price 
FROM menu 
GROUP BY category;

-- --- UPDATE  ---
-- Повышаем цену Тирамису на 50 руб
ALTER TABLE menu UPDATE price = 370.00 WHERE id = 5;


SELECT id, dish_name, price FROM menu WHERE id = 5;

-- --- DELETE---
-- Удаляем запись с id = 11 (Мохито)
ALTER TABLE menu DELETE WHERE id = 11;


SELECT * FROM menu WHERE id = 11;


SELECT * FROM menu ORDER BY category, id;

-- Добавляем несколько новых полей
ALTER TABLE menu ADD COLUMN calories Nullable(UInt16) COMMENT 'Калорийность на порцию (ккал)';
ALTER TABLE menu ADD COLUMN cooking_time_min Nullable(UInt8) COMMENT 'Время приготовления в минутах';
ALTER TABLE menu ADD COLUMN description String DEFAULT '' COMMENT 'Краткое описание блюда';



-- Заполняем новые поля данными
ALTER TABLE menu UPDATE calories = 450, cooking_time_min = 15, description = 'Классический салат с курицей и соусом цезарь' WHERE id = 1;
ALTER TABLE menu UPDATE calories = 320, cooking_time_min = 10, description = 'Хрустящий хлеб с томатами и базиликом' WHERE id = 2;
ALTER TABLE menu UPDATE calories = 650, cooking_time_min = 25, description = 'Сочный стейк прожарки medium' WHERE id = 3;
ALTER TABLE menu UPDATE calories = 520, cooking_time_min = 20, description = 'Паста с беконом и сливочным соусом' WHERE id = 4;
ALTER TABLE menu UPDATE calories = 380, cooking_time_min = 0, description = 'Итальянский десерт с маскарпоне' WHERE id = 5;
ALTER TABLE menu UPDATE calories = 420, cooking_time_min = 0, description = 'Нежный творожный десерт' WHERE id = 6;
ALTER TABLE menu UPDATE calories = 120, cooking_time_min = 5, description = 'Эспрессо с молочной пенкой' WHERE id = 7;
ALTER TABLE menu UPDATE calories = 90, cooking_time_min = 3, description = 'Апельсиновый или яблочный сок' WHERE id = 8;
ALTER TABLE menu UPDATE calories = 280, cooking_time_min = 12, description = 'Салат с сыром фета и оливками' WHERE id = 9;
ALTER TABLE menu UPDATE calories = 180, cooking_time_min = 25, description = 'Крем-суп из шампиньонов' WHERE id = 10;

SELECT * FROM menu ORDER BY category, id;

-- Удаляем
ALTER TABLE menu DROP COLUMN weight_grams;
ALTER TABLE menu DROP COLUMN created_at;

-- Проверка структуры и данных
DESCRIBE TABLE menu;
SELECT id, dish_name, category, price, calories, cooking_time_min, is_vegetarian, description 
FROM menu 
ORDER BY category, id 
LIMIT 5;


SELECT
    trip_id, pickup_datetime, dropoff_datetime,
    pickup_longitude, pickup_latitude, dropoff_longitude, dropoff_latitude,
    passenger_count, trip_distance, fare_amount, extra, tip_amount, tolls_amount, total_amount,
    payment_type, pickup_ntaname, dropoff_ntaname
FROM s3(
    'https://datasets-documentation.s3.eu-west-3.amazonaws.com/nyc-taxi/trips_{0..2}.gz',
    'TabSeparatedWithNames'
)
LIMIT 100;


CREATE TABLE IF NOT EXISTS nyc_taxi.trips_small_snapshot
ENGINE = MergeTree
PRIMARY KEY (pickup_datetime, dropoff_datetime)
SETTINGS allow_nullable_key = 1
AS SELECT * FROM s3(
    'https://datasets-documentation.s3.eu-west-3.amazonaws.com/nyc-taxi/trips_{0..2}.gz',
    'TabSeparatedWithNames'
);

-- Выборка
SELECT count() FROM nyc_taxi.trips_small_snapshot;

SELECT *
FROM nyc_taxi.trips_small_snapshot
LIMIT 10;

USE restaurant_db;

-- Наша таблица menu создана с PARTITION BY category,
-- поэтому партиции соответствуют значениям: закуска, основное, десерт, напиток
-- Если в system.parts partition_id отображается иначе (например, хэш), подставьте его в команды ниже

-- Просмотр партиций таблицы menu
SELECT partition, partition_id, name, rows 
FROM system.parts 
WHERE database = 'restaurant_db' AND table = 'menu' AND active
ORDER BY partition_id;

-- --- 1. DETACH PARTITION — отключаем партицию от таблицы (данные остаются на диске) ---
-- Отключаем партицию 'напиток'
ALTER TABLE menu DETACH PARTITION 'напиток';

-- Проверка: партиция 'напиток' не участвует в выборках
SELECT * FROM menu;

SELECT partition, partition_id, name, active FROM system.parts 
WHERE database = 'restaurant_db' AND table = 'menu';

-- --- 2. ATTACH PARTITION — подключаем партицию обратно ---
ALTER TABLE menu ATTACH PARTITION 'напиток';

-- Проверка: напитки снова в таблице
SELECT * FROM menu WHERE category = 'напиток';

-- --- 3. DROP PARTITION — удаляем партицию и её данные с диска ---
-- Внимание: данные партиции будут удалены безвозвратно!
-- Для демонстрации отключаем партицию 'десерт', затем удаляем её.
--ALTER TABLE menu DETACH PARTITION 'десерт';

-- Удаляем отключённую партицию с диска (в каталоге detached)
-- В ClickHouse: DROP DETACHED PARTITION — удаляет данные из detached
--ALTER TABLE menu DROP DETACHED PARTITION 'десерт';

-- Либо если нужно удалить партицию напрямую (данные партиции удаляются):
ALTER TABLE menu DROP PARTITION 'десерт';

SELECT * FROM menu ORDER BY category, id;

-- Восстановим десерты: заново вставим данные в партицию 'десерт'
-- (так как мы могли удалить партицию — вставляем заново)
INSERT INTO menu (id, dish_name, category, price, calories, cooking_time_min, is_vegetarian, description) VALUES
(5, 'Тирамису', 'десерт', 370.00, 380, 0, true, 'Итальянский десерт с маскарпоне'),
(6, 'Чизкейк', 'десерт', 280.00, 420, 0, true, 'Нежный творожный десерт');

-- --- 4. Добавление новых данных в первоначально созданную таблицу menu ---
INSERT INTO menu (id, dish_name, category, price, calories, cooking_time_min, is_vegetarian, description) VALUES
(12, 'Латте', 'напиток', 200.00, 180, 5, true, 'Кофе с молоком'),
(13, 'Крем-брюле', 'десерт', 340.00, 410, 0, true, 'Классический французский десерт'),
(14, 'Сырная тарелка', 'закуска', 520.00, 380, 5, true, 'Ассорти сыров с орехами и мёдом');

-- Итоговая выборка
SELECT * FROM menu ORDER BY category, id;

