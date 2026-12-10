# Toronto Cycling Pipeline

A data pipeline project that downloads Toronto Bike Share ridership data from Open Data Toronto, loads it into a Postgres database running in Docker, and cleans it using SQL. I'm building it to learn data engineering and as a portfolio project.

## What works so far

- Downloads the 2026 Bike Share ridership CSV from Open Data Toronto into `data/raw/` (`download.py`)
- Runs a Postgres 19 database in Docker with Docker Compose
- Loads the raw CSV (about 6.8 million trips) into a `raw.rides` table, with every column kept as text (`sql/01_load_raw.sql`)

## How to run it

1. Clone the repo and open the folder.
2. Install the Python packages: `uv sync`
3. Copy `.env.example` to `.env` and fill in a database user, password, and database name.
4. Start Postgres: `docker compose up -d`
5. Download the data: `uv run src/toronto_cycling_pipeline/download.py`
6. Load it into Postgres by running `sql/01_load_raw.sql` in any SQL client connected to `127.0.0.1:5432`.

## What's next

- Clean the raw data into properly typed tables
- Add dbt for the transformations