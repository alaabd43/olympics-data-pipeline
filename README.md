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

*(SQL answers in `sql/`)*

---

## Data Quality Rules

*(to be completed)*

---

## How to Run

1. Create a free account on [Databricks Free Edition](https://www.databricks.com/learn/free-edition).
2. In **Catalog → workspace**, create three schemas: `raw`, `clean`, `curated`.
3. In `raw`, create a volume named `raw_files` and upload the five files from `data/`.
4. Import the notebooks from `notebooks/`.
5. Run the Job, or run the notebooks in order: `01_ingest` → `02_clean` → `03_curated`.

No passwords or keys are used anywhere in this project.

---

## Repository Structure

```
├── README.md
├── data/            source files and country_mapping.csv
├── notebooks/       01_ingest, 02_clean, 03_curated, 04_csv_vs_parquet
├── sql/             the 5 SQL queries
└── screenshots/     results of each step
```

---

## Team

| Member | Parts built |
|---|---|
| *Alaa Badawee* | Data download, country mapping table, `01_ingest`, `03_curated`, Databricks Job, CSV vs Parquet comparison, GitHub |
| *Baylasan Saleh* | Questions and quality rules, pipeline diagram, `02_clean`, SQL queries, dashboard, Delta Time Travel |
