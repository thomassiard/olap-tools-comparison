-- CSV datoteke za Tableau Public (Tableau Desktop Public Edition), koji se ne može povezati na bazu podataka.
-- Pokretanje iz korijena repozitorija:
--   bash / cmd:  docker exec -i clickhouse clickhouse-client --password clickhouse123 --multiquery < data/export_for_tableau.sql
--   PowerShell:  Get-Content data/export_for_tableau.sql | docker exec -i clickhouse clickhouse-client --password clickhouse123 --multiquery
-- Datoteke nastaju u mapi data/ (u kontejneru /data). INTO OUTFILE javlja grešku ako datoteka već postoji.

-- =====================================================================================
-- 1. Mjerenje performansi (potpoglavlje 5.6)
-- =====================================================================================
-- Upiti Q1–Q5 koriste izvorne Kaggle datoteke iz mape data/ (products.csv, departments.csv, aisles.csv,
-- orders.csv, order_products__train.csv), pa ih nije potrebno izvoziti.
-- Upiti Q6–Q9 i korak S4 nisu izvedivi: order_products_prior (32,4 M redaka) prelazi ograničenje od 15 M redaka.
-- Podskupovi za korake skalabilnosti S1–S3 (granica po order_id, kao u queries.json):

SELECT * FROM instacart.order_products_prior WHERE order_id <= 105000
INTO OUTFILE '/data/opp_S1.csv' FORMAT CSVWithNames;      -- 993.772 retka

SELECT * FROM instacart.order_products_prior WHERE order_id <= 527000
INTO OUTFILE '/data/opp_S2.csv' FORMAT CSVWithNames;      -- 4.993.029 redaka

SELECT * FROM instacart.order_products_prior WHERE order_id <= 1055000
INTO OUTFILE '/data/opp_S3.csv' FORMAT CSVWithNames;      -- 9.992.028 redaka

-- =====================================================================================
-- 2. Agregirani izvaci za primjer vizualizacije (potpoglavlje 5.5)
-- =====================================================================================

-- Broj zapisa o kupljenim proizvodima i ponovnih kupnji po odjelu i prolazu (Slika 13: deset najčešćih prolaza)
SELECT
    d.department,
    a.aisle,
    count() AS times_ordered,
    sum(op.reordered) AS times_reordered,
    round(sum(op.reordered) / count() * 100, 2) AS reorder_rate_pct
FROM instacart.order_products_prior op
JOIN instacart.products p ON op.product_id = p.product_id
JOIN instacart.aisles a ON p.aisle_id = a.aisle_id
JOIN instacart.departments d ON p.department_id = d.department_id
GROUP BY d.department, a.aisle
ORDER BY times_ordered DESC
INTO OUTFILE '/data/tableau_department_aisle_summary.csv' FORMAT CSVWithNames;

-- Broj narudžbi po danu u tjednu i satu
SELECT
    order_dow,
    order_hour_of_day,
    count() AS order_count,
    round(avg(days_since_prior_order), 2) AS avg_days_since_prior
FROM instacart.orders
GROUP BY order_dow, order_hour_of_day
ORDER BY order_dow, order_hour_of_day
INTO OUTFILE '/data/tableau_order_time_patterns.csv' FORMAT CSVWithNames;

-- Sto najčešće kupljenih proizvoda sa stopom ponovne kupnje
SELECT
    p.product_name,
    a.aisle,
    d.department,
    count() AS times_ordered,
    round(sum(op.reordered) / count() * 100, 2) AS reorder_rate_pct
FROM instacart.order_products_prior op
JOIN instacart.products p ON op.product_id = p.product_id
JOIN instacart.aisles a ON p.aisle_id = a.aisle_id
JOIN instacart.departments d ON p.department_id = d.department_id
GROUP BY p.product_name, a.aisle, d.department
ORDER BY times_ordered DESC
LIMIT 100
INTO OUTFILE '/data/tableau_top100_products.csv' FORMAT CSVWithNames;
