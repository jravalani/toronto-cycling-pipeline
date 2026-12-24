# Toronto Cycling Pipeline

A data pipeline project that downloads Toronto Bike Share ridership data from Open Data Toronto, loads it into a Postgres database running in Docker, and cleans it using SQL. I'm building it to learn data engineering and as a portfolio project.

The data covers January 2017 to September 2026: 74 files, 44,270,716 rides.

## What works so far

- Downloads the Bike Share ridership files for 2017 to 2026 from Open Data Toronto into `data/raw/` (`download.py`)
- Runs a Postgres 19 database in Docker with Docker Compose
- **Raw layer:** loads all 74 CSV files into `raw.rides`, with every column kept as text (`load.py`, `sql/01_load_raw_data.sql`)
  - handles 5 different column layouts and two text encodings (UTF-8 and Windows-1252)
  - records every file it loads (`raw.loaded_files`), so it is safe to run again
  - keeps the file each row came from in a `source_file` column
- **Fixes to the raw data**, as scripts so they can be repeated: `repair.py` (2020-10 file), `sql/remove_duplicate_trip_ids.sql` (13 duplicated ids) and `sql/fix_bad_end_time.sql` (one bad row)
- **Staging layer:** `staging.rides` (`sql/02_create_staging.sql`), the same 44,270,716 rows with proper types
  - the dates come in four different formats depending on the file, and the same text can mean different dates (for example `7/1/2017`), so each file's rule is chosen from its `source_file`
  - the text `NULL` is turned into a real empty value, and `user_type` is reduced from four labels to two
- **Stations:** `staging.stations` (`sql/03_create_stations.sql`), one row per station id, 1,195 stations, built from the start columns only
- **Missing start station ids:** the 2017 files have no ids, so `sql/04_fill_start_station_ids.sql` fills them from the station name where it matches exactly (865,414 rides)
- **Station names:** `sql/05_set_station_names_from_ids.sql` gives every ride the name that `staging.stations` has for its id (4,251,295 start names and 10,502,682 end names changed), so each id has one name
- **dbt project** (`cycling_dbt`), which is replacing the SQL files one by one. It builds into a separate `analytics` schema:
  - `stg_rides` replaces `02` (checked: the same 44,270,716 rows and the same values)
  - `int_rides_ids_fixed` applies the station id merge from the seed `station_id_merges`
  - `dim_stations` replaces `03`, with the station names from the seed `station_name_overrides`: 1,194 stations, with four tests (unique and not empty, for the id and for the name)
  - `04` and `05` are still SQL scripts. They are the next to move into dbt.

## What I found in the data

Details are in `NOTES.md` (date formats and station findings), `COLUMN_FINDINGS.md` (every column) and `PROFILING.md` (a reusable checklist of the checks).

- The same year can use several date conventions: in 2017 alone, Q1 and Q2 are day first, Q3 is month first, and Q4 uses a two-digit year.
- In the source CSVs the end station name is often a copy of the start station name, even when the end station id is different (about 91% of the rows in 2025). So end names can't be trusted, and names come from the id.
- 416 rides appear to end before they start. They are all in the hour when the clocks go back in November.
- Missing values are written as the word `NULL` in some files and as real empty values in others.
- A station id is not always a stable key. A dbt test found two station names shared by two ids. Using the current official Bike Share feed and a map check, I merged 7470 into 7398 and named 7322 and 7685 as the feed does (see `NOTES.md`).

## How to run it

1. Clone the repo and open the folder.
2. Install the Python packages: `uv sync`
3. Copy `.env.example` to `.env` and fill in a database user, password, and database name. Do this **before** the first `docker compose up`: Postgres only reads these values the first time it starts.
4. Create the data folders: `mkdir -p data/raw data/fixed`. If Docker creates them, they belong to `root` and the download can't write to them.
5. Start Postgres: `docker compose up -d`. It uses port 5432, so stop any other Postgres running locally first.
6. Download the data: `uv run src/toronto_cycling_pipeline/download.py`
7. The 2022 download contains one zip inside a zip: unzip `data/raw/bikeshare-ridership-2022/Bike share ridership 2022-11.zip` by hand.
8. Repair the 2020-10 file: `uv run src/toronto_cycling_pipeline/repair.py` (it writes `data/fixed/2020-10.csv`, which `load.py` uses)
9. Create the raw tables by running `sql/01_load_raw_data.sql` in a SQL client connected to `127.0.0.1:5432`.
10. Load the files: `uv run src/toronto_cycling_pipeline/load.py`
11. Run the two fix scripts in `sql/`: `remove_duplicate_trip_ids.sql` and `fix_bad_end_time.sql`.
12. Build staging: run `sql/02_create_staging.sql` (about a minute).
13. Build the station table: run `sql/03_create_stations.sql`.
14. Fill in the missing start station ids: run `sql/04_fill_start_station_ids.sql` (it should say `UPDATE 865414`).
15. Set the station names from the ids: run `sql/05_set_station_names_from_ids.sql` (two statements, `UPDATE 4251295` and `UPDATE 10502682`).

### dbt

The dbt version of the staging and station steps runs on top of the raw table (after step 11):

1. Create a dbt connection profile named `cycling_dbt` in `~/.dbt/profiles.yml`: type `postgres`, host `127.0.0.1`, port `5432`, your database user, password and name from `.env`, and schema `analytics`. Keep this file outside the repo, because it holds the password.
2. Check the connection: `uv run dbt debug --project-dir cycling_dbt`
3. Load the two seeds: `uv run dbt seed --project-dir cycling_dbt`
4. Build the models: `uv run dbt run --select stg_rides int_rides_ids_fixed dim_stations --project-dir cycling_dbt`
5. Run the tests: `uv run dbt test --select dim_stations --project-dir cycling_dbt`

The dbt `dim_stations` also applies the station decisions (7470 merged into 7398, and the names of 7322 and 7685). The SQL file `03` does not.

## Known limitations

- About 161,000 rides (0.36%) have a start station name that doesn't match any station in the table, and no station id. They stay without an id.
- The end station names of 11,947 rides come straight from the source and may be wrong: their end id has no row in `staging.stations`, so `05` could not replace the name. For all other rides the name comes from the station table.
- A few rides have extreme durations (0 seconds, and one of about 143 days). They are kept as they are.
- There is no data after 30 September 2026.
- About 83,800 rides from 2018 to 2023, recorded at station 7322 as `King St W / Brant St`, carry the name `East Liberty St / Western Battery Rd` in the dbt station table, because station names follow the current official feed.
- Station 7470 is merged into 7398, although the two were both in use in 2019-2021 (about 50 m apart). It is a judgement.

## What's next

- Move `04` and `05` into dbt: a model that fills in the missing start ids from the names and sets every ride's station names
- More dbt tests, then marts, starting with rides per month
- Compare all station names against the current official feed
