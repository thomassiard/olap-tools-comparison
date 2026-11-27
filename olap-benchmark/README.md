# Mjerenje performansi OLAP alata (Instacart / ClickHouse)

Skripte i protokol za diplomski rad *Analiza i usporedba OLAP alata* (potpoglavlja 4.5 i 5.6). Mjeri se **isti skup od
9 upita (Q1–Q9) i 4 koraka skalabilnosti (S1–S4)**, uz **ponovljena pokretanja**, a za svaki upit se bilježe
**dvije metrike**:

| Metrika | Značenje |
|---|---|
| `data_ms` – vrijeme dohvata podataka | od slanja upita do primitka rezultata |
| `render_ms` – vrijeme generiranja vizualizacije | od primitka podataka do iscrtanog grafikona |

Ukupno vrijeme do prikaza = `data_ms` + `render_ms`. ClickHouse (HTTP) služi kao **osnovna linija** (nema
vizualizacije, samo `data_ms`; `server_ms` je vrijeme koje izvješćuje sam poslužitelj).
Tableau Public izvodi samo Q1–Q5 i S1–S3 (ograničenje od 15 M redaka po izvoru, vidi odjeljak 6).

## 1. Skup upita

Definirani su u `queries.json` (SQL za ClickHouse, baza `instacart`). Obujam podataka: **mali** (≤ 50 tis. redaka,
`products`, `aisles`, `departments`), **srednji** (`orders` 3,42 M i `order_products_train` 1,38 M), **veliki**
(`order_products_prior` 32,43 M). Složenost: filtriranje, grupiranje, spajanje 2/3/4 tablice. Upiti Q8 i Q9 imaju
kontrolnu sumu (zbroj stupca `n` mora iznositi 32.434.489) – skripta upozori ako ne odgovara. Skalabilnost: upit kao Q7
nad podskupovima S1–S4 (993.772, 4.993.029, 9.992.028 i 32.434.489 redaka; granica po `order_id`).

## 2. Priprema (Windows PowerShell)

```powershell
cd olap-benchmark
python -m venv .venv ; .\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
playwright install chromium          # samo za mjerenje crtanja u Supersetu/Metabaseu
copy config.example.json config.json # upiši lozinke i ID baza; config.json je u .gitignore
python bench.py sysinfo              # zapisuje OS/CPU/RAM u results\sysinfo.json
python bench.py rows                 # stvarni broj redaka u S1..S4 -> results\scale_rows.json
```
ID baze: Superset *Settings → Database Connections* (broj u URL-u/API-ju), Metabase *Admin → Databases* (broj u URL-u).

**Uvjeti mjerenja:** isto računalo za sve alate (ASUS VivoBook M3502QA, AMD Ryzen 7 5800H, 16 GB RAM, Windows 11,
Docker Desktop s WSL 2 pozadinom); zatvorene ostale aplikacije; računalo na struji; mjerenja jedno za drugim, ne paralelno.
1 zagrijavanje (odbačeno) + **10 ponavljanja** za automatska mjerenja, **5 ponavljanja** za ručna (Power BI, Tableau Public).
Izvješćuju se medijan, min–maks, kvartili i koeficijent varijacije (`results/summary.csv`).

## 3. Automatska mjerenja (ClickHouse, Superset, Metabase)

```powershell
python bench.py clickhouse
python bench.py superset
python bench.py metabase
```
Svaka podkomanda ispisuje medijan po upitu i dodaje retke u `results\raw.csv`. Pojedinačni upiti: `--only Q1,Q4,S2`.
*Superset:* upiti se šalju kroz SQL Lab (`/api/v1/sqllab/execute/`), koji ne koristi cache grafikona.
*Metabase:* nativni SQL upiti (`/api/dataset`); cache je prema zadanim postavkama isključen (Admin → Performance).

## 4. Vrijeme crtanja u Supersetu i Metabaseu (preglednik)

Grafikone za svih 13 upita izradi automatski (isti SQL u oba alata), a URL-ovi se sami upišu u `config.json`:
```powershell
python make_charts.py all
python bench.py browser --tool superset
python bench.py browser --tool metabase
```
Metoda: Playwright (Chromium) otvori grafikon u čistom kontekstu, pronađe zahtjev za podacima (`data_url_contains`) i
mjeri vrijeme od **kraja odgovora s podacima** do **zadnje promjene sadržaja stranice** (tišina `quiet_ms`).
Za mjerenje u pregledniku u Supersetu isključi cache grafikona (Database → Advanced → Chart cache timeout `-1`),
jer grafikoni dohvaćaju podatke preko `/api/v1/chart/data`.
`python make_compare.py` izrađuje usporedni grafikon (narudžbe po danu u tjednu) za potpoglavlje 5.7.

## 5. Power BI Desktop

1. *Get data → ClickHouse* (službeni ClickHouse konektor; zahtijeva instaliran ClickHouse ODBC upravljački program),
   host `localhost`, port `8123`, baza `instacart`, način **DirectQuery**; učitaj svih 6 tablica.
2. Model: 5 relacija (products–departments, products–aisles, order_products_prior–products,
   order_products_train–products, order_products_prior–orders; *:1, *Assume referential integrity*) i mjere `COUNTROWS`
   (Broj proizvoda, Broj narudzbi, Broj stavki train, Broj stavki prior); stupce s ID-evima postavi na *Whole number*.
3. Jedna stranica = jedan stupčasti grafikon za upit (Q1–Q9, S1–S3; S4 je identičan Q7, pa se koriste mjerenja Q7).
   Upite generira Power BI iz modela, pa nisu doslovno isti SQL kao u `queries.json`, ali vraćaju jednake rezultate.
4. *Optimize → Performance analyzer → Clear → Start recording → 6× Refresh visuals → Stop → Export* (`pbi_QX.json`).
5. `python parse_pbi.py pbi_QX.json --query QX` (prvo osvježavanje se odbacuje; `data_ms` = događaj *Query*,
   `render_ms` = *Render*, `server_ms` = *Execute Direct Query*).

Izvezeni zapisi Performance Analyzera nalaze se u ovoj mapi (`pbi_Q1.json` … `pbi_S3.json`), a izvještaj u
`../powerbi/PowerBI_benchmark.pbix`.

## 6. Tableau Public (Tableau Desktop Public Edition)

Tableau Desktop Public Edition ne može se povezati na bazu podataka (samo datoteke), ograničen je na **15 M redaka po
izvoru** i **nema** ugrađeno snimanje performansi (*Performance Recording* postoji samo u Tableau Desktopu). Zato radi
nad CSV datotekama, a vremena se čitaju iz njegova dnevnika rada; Q6–Q9 i S4 nisu izvedivi (n/p).

Q1–Q5 koriste izvorne Kaggle CSV datoteke iz mape `data/`. Podskupove za S1–S3 (`opp_S1.csv`, `opp_S2.csv`,
`opp_S3.csv`) izvozi skripta:
```powershell
Get-Content ..\data\export_for_tableau.sql | docker exec -i clickhouse clickhouse-client --password clickhouse123 --multiquery
```
Radna knjiga: `../tableau/olap_benchmark.twb` (izvori podataka upućuju na mapu `C:/olap-tools-comparison/data`; ako je
repozitorij drugdje, Tableau pri otvaranju traži da se odabere mapa `data/`). Za svaki upit: otvori list s grafikonom → 6× *Data → izvor → Refresh*
→ `python parse_tableau.py --query QX`. Skripta čita dnevnik `Documents/My Tableau Repository/Logs/log*.txt`:
`data_ms` = *compute-worksheet-data*, `render_ms` = *update-visual-model* − `data_ms`, `reload_ms` = cijelo osvježavanje
(ponovno čitanje CSV datoteke).

## 7. Obrada

```powershell
python analyze.py
```
Stvara u `results\`: `summary.csv` (medijan, min, maks, kvartili, standardna devijacija, koeficijent varijacije),
`table_*_ms.csv` (tablice za rad), `fig_data_time.png`, `fig_render_time.png`, `fig_total_time.png`,
`fig_scalability.png`, `fig_heatmap.png`, `scores_auto.json` (ocjene za kriterije K3 *Brzina* i K8 *Skalabilnost*
prema pravilima iz rada) i `consistency.txt` (provjera da svi alati vraćaju isti rezultat po upitu).

**Pravila ocjenjivanja** (1–5, Tablica 4 u radu): *K3 Brzina* – geometrijska sredina omjera ukupnog vremena prema
najbržem vizualizacijskom alatu po upitu (Q1–Q9; za Tableau Public samo Q1–Q5): ≤1,25 → 5; ≤1,75 → 4; ≤2,5 → 3;
≤4 → 2; inače 1. ClickHouse se u K3 ne ocjenjuje (osnovna linija). *K8 Skalabilnost* – nagib b pravca
log(vrijeme) ~ log(broj redaka) kroz S1–S4: ≤0,6 → 5; ≤0,8 → 4; ≤1,0 → 3; ≤1,3 → 2; inače 1; alat koji ne može obraditi
S4 (32,4 M redaka) → 1.

**Napomena o `raw.csv`:** datoteka sadrži sva pokretanja, uključujući 5 neuspjelih pokušaja mjerenja u pregledniku
(`status = error`, npr. istek vremena pri prijavi u Superset) i 2 probna pokretanja za Q2 u Supersetu i Metabaseu.
`analyze.py` neuspjele retke odbacuje, a za svaki redni broj ponavljanja koristi zadnje mjerenje, pa su u obradi
točno 10 (odnosno 5) ponavljanja po upitu.

## 8. Valjanost i ograničenja

- Mjerenja su na jednom računalu s Docker okruženjem; apsolutne vrijednosti ovise o hardveru, a važni su relativni odnosi.
- Alati se mjere različitim mehanizmima (REST sučelja, preglednik, Power BI Performance Analyzer, dnevnik rada
  Tableau Publica); `data_ms` je „vrijeme dohvata iz perspektive alata“, a ne identičan unutarnji događaj.
- Tableau Public radi nad datotekama (ekstrakt), pa njegov `data_ms` nije izravno usporediv s alatima koji šalju upit bazi;
  osvježavanje ekstrakta (`reload_ms`) traje 1,2 do 23,1 s.
- Cache poslužitelja i OS-a: zagrijavanje je odbačeno, rezultati su „topli“; hladni start nije mjeren.
- Kod `bench.py`/`analyze.py` provjeren je i na lažnim poslužiteljima (`tests/`); selektori i URL-ovi za preglednik
  mogu zahtijevati prilagodbu na drugoj instalaciji.

## 9. Struktura mape

```
olap-benchmark/
  bench.py              mjerenje: ClickHouse, Superset, Metabase (REST) i crtanje u pregledniku (Playwright)
  make_charts.py        izrada 13 grafikona u Supersetu i Metabaseu
  make_compare.py       usporedni grafikon za potpoglavlje 5.7
  parse_pbi.py          uvoz Power BI Performance Analyzer zapisa (pbi_*.json) u raw.csv
  parse_tableau.py      uvoz vremena iz dnevnika Tableau Publica u raw.csv
  analyze.py            obrada rezultata, tablice, grafovi i ocjene K3/K8
  queries.json          upiti Q1–Q9 i S1–S4
  pbi_Q1.json … pbi_S3.json   izvozi Performance Analyzera
  config.example.json  manual_template.csv  requirements.txt  .gitignore
  results/              raw.csv, summary.csv, table_*.csv, fig_*.png, scores_auto.json, consistency.txt,
                        sysinfo.json, scale_rows.json, screenshots/
  tests/                lažni poslužitelji za provjeru koda (brojke nisu stvarne)
```
Snimke zaslona usporednih vizualizacija i Performance Analyzera nalaze se u `results/screenshots/`.

**Literatura:** Microsoft Corporation (2026b) *Use Performance Analyzer to examine report performance*;
Microsoft Corporation (2026c) *Playwright for Python: Getting started*; Tableau Software, LLC (2026a) *Record and analyze
workbook performance*; Tableau Software, LLC (2026b) *Tableau Desktop Public Edition, Free Edition, and Professional
Edition feature comparison*.
