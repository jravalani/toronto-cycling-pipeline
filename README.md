# Toronto Bike Share Pipeline

An ELT pipeline that loads 74 files of Toronto Bike Share ridership (January 2017 to September 2026, **44.3 million rides**) into Postgres, cleans and models them with dbt, and builds nine tables that answer questions about the data. The source data is messy, so much of the work was finding the problems and documenting each decision. They are in [docs/FINDINGS.md](docs/FINDINGS.md).

## Features

- Downloads the files from Open Data Toronto and loads them into Postgres, handling 5 column layouts and 2 text encodings
- Keeps the raw data untouched, with fixes written as scripts that can be repeated
- dbt models for staging, a clean rides table and a station table, with 31 tests
- Nine marts: rides per month, growth, running totals, busiest stations, top routes and more

## Tech stack

Python (uv), PostgreSQL in Docker, dbt. Airflow is next.

## Architecture

```
Open Data Toronto (74 CSV files)
        │  download.py, load.py
        ▼
raw.rides     (Postgres in Docker, every column as text)
        │  dbt
        ▼
stg_rides → int_rides_ids_fixed → rides_clean ──┐
                                  dim_stations ─┴→ 9 marts   (31 tests)
```

## Getting started

1. Install the packages: `uv sync`
2. Copy `.env.example` to `.env` and set a database user, password and name.
3. Create the data folders: `mkdir -p data/raw data/fixed`
4. Start Postgres: `docker compose up -d`
5. Download the files: `uv run src/toronto_cycling_pipeline/download.py`, then unzip `data/raw/bikeshare-ridership-2022/Bike share ridership 2022-11.zip` by hand.
6. Repair one file: `uv run src/toronto_cycling_pipeline/repair.py`
7. Create the raw tables by running `sql/01_load_raw_data.sql` against `127.0.0.1:5432`.
8. Load the files: `uv run src/toronto_cycling_pipeline/load.py`
9. Run the two fix scripts in `sql/`: `remove_duplicate_trip_ids.sql` and `fix_bad_end_time.sql`.
10. Set up the dbt connection: a profile named `cycling_dbt` in `~/.dbt/profiles.yml` (type `postgres`, host `127.0.0.1`, port `5432`, your database values, schema `analytics`). Keep this file out of the repo.
11. Build and test: `uv run dbt seed`, `uv run dbt run` and `uv run dbt test`, each with `--project-dir cycling_dbt`.

The SQL files `sql/02` to `sql/05` are an earlier SQL-only version of the dbt models. Use one or the other.

## Project structure

```
src/toronto_cycling_pipeline/   download.py, load.py, repair.py
sql/                            raw tables, fix scripts, earlier SQL-only version
cycling_dbt/
  models/staging/               stg_rides, int_rides_ids_fixed, rides_clean
  models/marts/                 dim_stations and the nine marts
  seeds/                        station id merge and station name overrides
docs/FINDINGS.md                findings, decisions and a checklist of data checks
docker-compose.yml              Postgres
```

## Results

- The busiest start station changed from Union Station (2017) to `York St / Queens Quay W`, then `Bay St / College St (East Side)`, and the `Centre Island Ferry Dock` in 2025 and 2026. Many busy stations are on the waterfront.
- 7 of the 10 most common routes are round trips, mostly at ferry docks and parks.
- Rider labels in the source look wrong for 2022 and 2023 (annual share of 37.7% and 6.4%, against 60 to 82% in most other years), so I treat those two years as unreliable.

## Limitations and next steps

About 161,000 rides (0.36%) have no station id, and there is no data after September 2026. The full list is in [docs/FINDINGS.md](docs/FINDINGS.md).

Next: orchestrate the whole pipeline with Airflow.
