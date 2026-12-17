# Toronto Cycling Pipeline

A data pipeline project that downloads Toronto Bike Share ridership data from Open Data Toronto, loads it into a Postgres database running in Docker, and cleans it using SQL. I'm building it to learn data engineering and as a portfolio project.

## What works so far

- Downloads the Bike Share ridership files for 2017 to 2026 from Open Data Toronto into `data/raw/` (`download.py`)
- Runs a Postgres 19 database in Docker with Docker Compose
- Loads all 74 CSV files into a `raw.rides` table, with every column kept as text (`load.py`, `sql/01_load_raw.sql`)
- The loader handles 5 different column layouts, and files saved in different text encodings (UTF-8 and Windows-1252)
- It records every file it loads, so it is safe to run again without loading anything twice

## How to run it

1. Clone the repo and open the folder.
2. Install the Python packages: `uv sync`
3. Copy `.env.example` to `.env` and fill in a database user, password, and database name.
4. Start Postgres: `docker compose up -d`
5. Download the data: `uv run src/toronto_cycling_pipeline/download.py`
6. Create the raw tables by running `sql/01_load_raw.sql` in any SQL client connected to `127.0.0.1:5432`.
7. Load the files: `uv run src/toronto_cycling_pipeline/load.py`

Known issue: `2020-10.csv` has 249 broken rows (the trip ID and the duration are stuck together). I repaired it in a separate copy, `data/fixed/2020-10.csv`, which `load.py` expects. That repair is not yet a script in this repo, so step 7 stops at that file on a fresh clone.

## What's next

- Clean the raw data into properly typed tables
- Add dbt for the transformations