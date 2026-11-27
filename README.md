# Analiza i usporedba OLAP alata

Fakultet: [Fakultet informatike u Puli](https://fipu.unipu.hr)\
Diplomski rad: [Diplomski rad](https://fipu.unipu.hr/fipu/predmet/diprad_a)\
Mentor: [izv. prof. dr. sc. Goran Oreški](https://fipu.unipu.hr/fipu/en/goran.oreski)\
Student: Thomas Siard

U radu uspoređujem pet alata za analizu podataka na istom skupu podataka
([Instacart Market Basket Analysis](https://www.kaggle.com/datasets/psparks/instacart-market-basket-analysis):
3,4 milijuna narudžbi i 32,4 milijuna zapisa o kupljenim proizvodima):

- **ClickHouse**, baza podataka (jedinstveni izvor podataka i osnovna linija mjerenja)
- **Apache Superset**
- **Metabase**
- **Power BI** (Desktop)
- **Tableau Public** (Tableau Desktop Public Edition)

Mjereno je 9 upita (Q1–Q9) i 4 koraka skalabilnosti (S1–S4), uz jedno odbačeno zagrijavanje te 10 ponavljanja
kod automatskih (ClickHouse, Superset, Metabase) i 5 kod ručnih mjerenja (Power BI, Tableau Public).
Tableau Public izveo je samo Q1–Q5 i S1–S3, jer je ograničen na 15 milijuna redaka po izvoru podataka.

## Rezultati

Ukupno vrijeme do prikaza (dohvat podataka + crtanje grafikona), medijan u milisekundama:

| Upit | ClickHouse* | Superset | Metabase | Power BI | Tableau Public |
|---|---:|---:|---:|---:|---:|
| Q1 – mali upit (products) | 11 | 447 | 203 | 199 | 46 |
| Q8 – 32,4 M zapisa, 3 tablice | 279 | 723 | 544 | 493 | n/p |
| Q9 – 32,4 M zapisa, 4 tablice | 843 | 1.321 | 1.079 | 6.278 | n/p |

\* ClickHouse nema vizualizacijski sloj, pa je kod njega prikazano samo vrijeme dohvata podataka.\
n/p – nije izvedivo (izvor prelazi ograničenje Tableau Publica od 15 milijuna redaka).

Svi rezultati, tablice i grafovi nalaze se u mapi [`olap-benchmark/results`](olap-benchmark/results).

## Sadržaj

| Mapa / datoteka | Što je unutra |
|---|---|
| `olap-benchmark/` | skripte za mjerenje i obradu, upiti (`queries.json`) i rezultati |
| `data/` | SQL za učitavanje podataka u ClickHouse i za izvoz CSV datoteka za Tableau Public |
| `superset/` | Dockerfile koji u Superset dodaje ClickHouse konektor (`clickhouse-connect`) |
| `powerbi/`, `tableau/` | Power BI (.pbix) i Tableau (.twb) datoteke korištene za mjerenje |
| `docker-compose.yml` | pokreće ClickHouse, Superset i Metabase (inačice korištene u radu) |

Korištene inačice: ClickHouse 26.8.2.7, Apache Superset 6.1.0, Metabase v0.63.16.3,
Power BI Desktop 2.155.756.0, Tableau Desktop Public Edition 2026.2.3.

## Pokretanje

1. Preuzmi i raspakiraj CSV datoteke s [Kagglea](https://www.kaggle.com/datasets/psparks/instacart-market-basket-analysis)
   u mapu `data/` (`aisles.csv`, `departments.csv`, `products.csv`, `orders.csv`,
   `order_products__prior.csv`, `order_products__train.csv`).
2. Pokreni kontejnere (prvi put se izgrađuje Superset slika s ClickHouse konektorom):
   ```
   docker compose up -d --build
   ```
3. Izradi tablice i učitaj podatke u ClickHouse:
   ```
   # bash / cmd
   docker exec -i clickhouse clickhouse-client --password clickhouse123 --multiquery < data/setup_instacart.sql
   # PowerShell (ne podržava preusmjeravanje "<")
   Get-Content data/setup_instacart.sql | docker exec -i clickhouse clickhouse-client --password clickhouse123 --multiquery
   ```
4. Inicijaliziraj Superset (samo prvi put):
   ```
   docker exec superset superset db upgrade
   docker exec superset superset fab create-admin --username admin --firstname Admin --lastname User --email admin@example.com --password admin123
   docker exec superset superset init
   ```
5. Poveži alate na ClickHouse:
   - **Superset** (http://localhost:8088): *Settings → Database Connections → + Database → ClickHouse Connect*,
     URI `clickhousedb://default:clickhouse123@clickhouse:8123/instacart`
   - **Metabase** (http://localhost:3000): *Admin → Databases → Add database → ClickHouse*, host `clickhouse`,
     port `8123`, baza `instacart`, korisnik `default`, lozinka `clickhouse123`
   - **Power BI Desktop**: *Get data → ClickHouse* (zahtijeva ClickHouse ODBC upravljački program), host `localhost`,
     port `8123`, način **DirectQuery**
   - **Tableau Public**: *Connect → Text file*, CSV datoteke iz mape `data/` (vidi `data/export_for_tableau.sql`)

Unutar Docker mreže Superset i Metabase bazi pristupaju preko naziva servisa `clickhouse`,
a Power BI (izvan Dockera) preko `localhost`.

Upute za mjerenje: [`olap-benchmark/README.md`](olap-benchmark/README.md)
