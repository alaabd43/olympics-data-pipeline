# My Part – Ingest, Curated Layer, Job and Format Comparison

This file explains the parts of the **Olympics Data Pipeline** that I built.

---

## 1. Getting the Data

| File | Format | Source |
|---|---|---|
| `athlete_events.csv` | CSV | Kaggle – 120 years of Olympic history |
| `noc_regions.csv` | CSV | Same Kaggle dataset |
| `population.json` | JSON | World Bank API (`SP.POP.TOTL`, 1960–2016) |
| `gdp.json` | JSON | World Bank API (`NY.GDP.PCAP.CD`, 1960–2016) |
| `country_mapping.csv` | CSV | Built by me |

**Why `country_mapping.csv`?** The Olympics and the World Bank use different country codes for some countries (for example Germany is `GER` in the Olympics and `DEU` in the World Bank). The file holds 103 such pairs, including countries that no longer exist, which are linked to the country that came after them (Soviet Union `URS` → Russia `RUS`, East Germany `GDR` → Germany `DEU`). Without it, these countries could not be joined to their population and GDP.

---

## 2. Setup on Databricks

- Created the Databricks Free Edition workspace.
- Created three schemas in `workspace`: `raw`, `clean`, `curated`.
- Created the volume `workspace.raw.raw_files` and uploaded the five source files.
- Added my teammate to the workspace with read and write access.

---

## 3. `01_ingest` – Raw Layer

Reads every source file and saves it as a table in `workspace.raw` **without changing anything**, so the raw zone is an exact copy of what we received.

- CSV files are read with their header row; every column stays as text.
- The World Bank JSON files have two parts: page information first, then the data. The notebook takes the data part and keeps four fields from each record: country code, country name, year and value. Values stay as text in raw; they are converted to numbers in the clean step.

| Raw table | Rows |
|---|---|
| `athlete_events` | 271,116 |
| `noc_regions` | 230 |
| `country_mapping` | 103 |
| `population` | 15,162 |
| `gdp` | 15,162 |

![Raw row counts](screenshots/01_raw_counts.png)

---

## 4. `03_curated` – Star Schema

Builds the final tables in `workspace.curated` from the clean tables.

| Table | Rows | How it is built |
|---|---|---|
| `dim_country` | 229 | One row per Olympic code, with country name and World Bank code |
| `dim_athlete` | 135,225 | One athlete can have many rows (one per event), so rows are grouped by athlete id |
| `dim_games` | 51 | One row per Games (e.g. `1992 Summer`) with year, season and city |
| `dim_event` | 765 | One row per event with its sport |
| `dim_country_economy` | 12,339 | Population and GDP joined on country **and** year. An outer join keeps years that have only one of the two values (e.g. Jordan has population from 1960 but GDP only from 1965) |
| `fact_results` | 269,066 | One row per athlete per event, joined to `dim_country` to get the World Bank code, plus a new column `is_medal` (1 = gold, silver or bronze, 0 = no medal) |

**Checks:** `fact_results` has exactly the same number of rows as the clean athlete table (269,066), so no row was lost in the join. It contains 39,763 medal rows.

![Curated results](screenshots/03_curated_results.png)
![Curated tables](screenshots/03_curated_tables.png)

---

## 5. Databricks Job

Created the Job `olympics_pipeline` with three tasks that run in order, each waiting for the one before it:

```
ingest  →  clean  →  curated
```

All tasks run on Serverless compute. A full run finishes in about 1 minute 46 seconds.

![Job tasks](screenshots/04_job_tasks.png)
![Successful job run](screenshots/04_job_run.png)

---

## 6. `04_csv_vs_parquet` – Format Comparison

The athlete data was saved in Parquet next to the original CSV. Then the same query (count of athletes per country) was run 3 times on each format and the average time was taken.

| Format | Size | Average query time |
|---|---|---|
| CSV | 39.6 MB | 1.77 s |
| Parquet | 5.9 MB | 1.06 s |

Parquet is about **7× smaller** and **40% faster** because:

- it stores data **by column**, so the query reads only the `NOC` column instead of the whole file;
- it is **compressed**;
- it **keeps the type** of each column, so Spark does not have to guess types while reading.

![CSV vs Parquet](screenshots/05_csv_vs_parquet.png)

---

## 7. GitHub

Created the repository, the main README and the project banner, and uploaded the notebooks, data files and screenshots.
