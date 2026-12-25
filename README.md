![Olympics Data Pipeline](banner.png)

# Olympics Data Pipeline

A data pipeline built on **Databricks** that takes 120 years of Olympic results and World Bank economy data, cleans them, and organizes them into analysis-ready tables.

**Main question:** Do richer or larger countries win more Olympic medals?

> Data Engineering Project · Course 908402 · Al al-Bayt University · First Semester 2026/2027
> Instructor: Dr. Mohammad Aloun

---

## Pipeline

```
 Source files            RAW                 CLEAN                 CURATED
 ────────────      ─────────────      ──────────────────      ──────────────────
 CSV  (Kaggle)  ─►  as received   ─►  fixed & checked    ─►   fact + dimensions
 JSON (World Bank)  01_ingest         02_clean                03_curated
```

All three notebooks run in order from **one Databricks Job** (`olympics_pipeline`, one start button).

![Job tasks](screenshots/04_job_tasks.png)

| Zone | Schema | What it holds |
|---|---|---|
| Raw | `workspace.raw` | The data exactly as received, all columns as text |
| Clean | `workspace.clean` | Fixed types, no duplicates, missing values handled, country codes unified |
| Curated | `workspace.curated` | Star schema ready for SQL questions |

---

## Data Sources

| Dataset | Format | Rows | Source |
|---|---|---|---|
| Olympic athletes and results (1896–2016) | CSV | 271,116 | [Kaggle – 120 years of Olympic history](https://www.kaggle.com/datasets/heesoo37/120-years-of-olympic-history-athletes-and-results) |
| Olympic country codes (NOC regions) | CSV | 230 | Same Kaggle dataset |
| Population by country and year | JSON | 15,162 | [World Bank API – SP.POP.TOTL](https://api.worldbank.org/v2/country/all/indicator/SP.POP.TOTL?format=json&date=1960:2016&per_page=20000) |
| GDP per capita by country and year | JSON | 15,162 | [World Bank API – NY.GDP.PCAP.CD](https://api.worldbank.org/v2/country/all/indicator/NY.GDP.PCAP.CD?format=json&date=1960:2016&per_page=20000) |
| Olympic code → World Bank code mapping | CSV | 103 | Built by the team (`data/country_mapping.csv`) |

Both sources are free and open for educational use.

![Raw row counts](screenshots/01_raw_counts.png)

---

## Curated Tables (Star Schema)

| Table | Type | Rows | Description |
|---|---|---|---|
| `fact_results` | Fact | 269,066 | One row per athlete per event, with medal and `is_medal` flag |
| `dim_athlete` | Dimension | 135,225 | Athlete name and sex |
| `dim_country` | Dimension | 229 | Olympic code, country name, World Bank code |
| `dim_games` | Dimension | 51 | Year, season and host city of each Games |
| `dim_event` | Dimension | 765 | Event and its sport |
| `dim_country_economy` | Dimension | 12,339 | Population and GDP per capita by country and year |

![Curated tables](screenshots/03_curated_tables.png)

---

## Running the Pipeline

The Job runs `ingest → clean → curated` in order. A full run finishes in under 2 minutes on Serverless compute.

![Successful job run](screenshots/04_job_run.png)

---

## CSV vs Parquet

The same data (`athlete_events`, 271,116 rows) was saved in both formats, then the same query (count of athletes per country) was run 3 times on each.

| Format | Size | Average query time |
|---|---|---|
| CSV | 39.6 MB | 1.77 s |
| Parquet | 5.9 MB | 1.06 s |

**Result:** Parquet is about **7× smaller** and **40% faster**, because it stores data by column (the query reads only the `NOC` column), compresses it, and keeps the type of each column.

![CSV vs Parquet](screenshots/05_csv_vs_parquet.png)

---

## Questions

1. Which countries won the most medals in history?
2. Do richer countries (higher GDP per capita) win more medals?
3. How did women's participation change over the years?
4. What is the average age and height of medal winners in each sport?
5. Does the host country win more medals in the year it hosts?

The queries are in `sql/five_questions.sql`. A team medal is counted once per country, not once per athlete.

### Answers

**1. The USA won the most medals (2,823), then Russia (1,916) and Germany (1,766).** Historical countries count with the country that came after them, for example the Soviet Union with Russia.

**2. Yes, both richer and larger countries win more.** Summer Games from 1960, with the countries of each Games split into four equal groups:

| Group of countries | Average medals, grouped by GDP per capita | Average medals, grouped by population |
|---|---|---|
| 1 – lowest | 0.7 | 0.2 |
| 2 | 2.2 | 1.4 |
| 3 | 5.0 | 3.8 |
| 4 – highest | 11.1 | 13.8 |

This is a relationship, not proof that money or size is the cause.

**3. Women went from 0% of athletes in 1896 to 45% in 2016.** At the Winter Games the share was 40.2% in 2014.

**4. Age and height depend strongly on the sport.** Winners in equestrianism are the oldest (35.4 years on average) and in rhythmic gymnastics the youngest (18.9). Basketball has the tallest men (197.6 cm) and women (183.0 cm), and gymnastics the shortest (166.3 cm and 155.1 cm).

**5. Yes, usually.** In 47 of 51 Games the host won a larger share of the medals than its average in the Games just before and after. Since 1948 the average host share is 8.8%, compared with 5.3% before and after. The boycotts of 1980 and 1984 make the effect look larger in those years.

---

## Dashboard

`dashboard/olympics.lvdash.json` shows the five answers on one page. To open it in Databricks: **Dashboards → Import dashboard from file**.

![Dashboard: totals, top countries, income and population](screenshots/06_dashboard_1.png)
![Dashboard: women's participation, age and height of winners](screenshots/06_dashboard_2.png)
![Dashboard: host country](screenshots/06_dashboard_3.png)

---

## Data Quality Rules

`02_clean` checks these 8 rules on the saved tables in every run. If one fails, the notebook stops and so does the Job.

| # | Rule | What we do |
|---|---|---|
| 1 | No `NA` written as text | Replace with NULL, keep the row |
| 2 | Numeric columns are stored as numbers and every row has a year | Convert the text to numbers |
| 3 | No duplicate rows | Keep one copy (1,385 rows removed) |
| 4 | World Bank tables hold countries only | Remove regions such as World and Arab World |
| 5 | Country codes are unified | Add `country_code` using `country_mapping` |
| 6 | No rows with the code ISR | Remove them (665 rows in the results table) |
| 7 | Age 8–100, height 100–250 cm, weight 20–250 kg | Replace values outside the range with NULL |
| 8 | Medal is Gold, Silver, Bronze or empty, and one row per country and year in the World Bank tables | Stop and review the data |

Because of rule 6, our totals of athletes and medals are lower than the official ones.

**A problem the rules caught:** some names contain quotes and a comma, such as `Robert "Bobby" Aitken, Jr.`. In raw, 673 of these rows were split in the wrong place, so their columns moved and the medal was lost. Rule 8 failed and showed it. `02_clean` moves the columns back and takes the lost values from a [public copy of the same data](https://github.com/rfordatascience/tidytuesday/tree/master/data/2021/2021-07-27).

**Codes without a World Bank match:** Taiwan, the Cook Islands, the Netherlands Antilles, the West Indies Federation, independent athletes, the refugee team and unknown. Their results stay in the data, but they are not part of question 2.

---

## Delta Time Travel

Every change to a Delta table is saved as a new version. `05_time_travel` shows this on a copy of the athlete table:

1. Create the copy (269,066 rows).
2. Delete all gold medals by mistake (255,698 rows left).
3. Read the old version with `VERSION AS OF`, without changing the table.
4. Bring the table back with `RESTORE TABLE` (269,066 rows again).

![Time travel: the restored table and its history](screenshots/07_time_travel.png)

---

## How to Run

1. Create a free account on [Databricks Free Edition](https://www.databricks.com/learn/free-edition).
2. In **Catalog → workspace**, create three schemas: `raw`, `clean`, `curated`.
3. In `raw`, create a volume named `raw_files` and upload the four files from `data/` and `athlete_events.csv` from [Kaggle](https://www.kaggle.com/datasets/heesoo37/120-years-of-olympic-history-athletes-and-results) (it is not in this repository because of its size).
4. Import the notebooks from `notebooks/`.
5. Run the Job, or run the notebooks in order: `01_ingest` → `02_clean` → `03_curated`.
6. Import and run `sql/five_questions.sql` and `05_time_travel`, then import the dashboard.

No passwords or keys are used anywhere in this project.

---

## Repository Structure

```
├── README.md
├── data/            source files and country_mapping.csv
├── notebooks/       01_ingest, 02_clean, 03_curated, 04_csv_vs_parquet, 05_time_travel
├── sql/             the 5 SQL queries
├── dashboard/       the Databricks dashboard file
└── screenshots/     results of each step
```

---

## Team

| Member | Parts built |
|---|---|
| *Alaa Badawee* | Data download, country mapping table, `01_ingest`, `03_curated`, Databricks Job, CSV vs Parquet comparison, GitHub |
| *Baylasan Saleh* | Questions and quality rules, pipeline diagram, `02_clean`, SQL queries, dashboard, Delta Time Travel |
