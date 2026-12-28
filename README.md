# Toronto Cycling Pipeline

A data pipeline project that downloads Toronto Bike Share ridership data from Open Data Toronto, loads it into a Postgres database running in Docker, cleans it with SQL and dbt, and builds a set of analysis tables (marts) from it. I'm building it to learn data engineering and as a portfolio project.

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
- **dbt project** (`cycling_dbt`), which replaces the SQL files `02` to `05`. It builds into a separate `analytics` schema:
  - `stg_rides` replaces `02` (checked: the same 44,270,716 rows and the same values)
  - `int_rides_ids_fixed` applies the station id merge from the seed `station_id_merges`
  - `dim_stations` replaces `03`, with the station names from the seed `station_name_overrides`: 1,194 stations, with four tests (unique and not empty, for the id and for the name)
  - `rides_clean` replaces `04` and `05`: it fills in the missing start ids from the names and sets every ride's station names from its ids (checked: 44,270,716 rows, 161,486 rides without a start id, and no id with more than one name)
- **Marts:** nine tables that answer questions, built from `rides_clean` (see below)
- **Tests:** 31 dbt tests, all passing (`dbt test`):
  - `rides_clean`: `trip_id` is unique and not empty, `user_type` has only the two labels, and every start station id exists in `dim_stations` (except five ids that only appear in rides without a station name, listed in the test file with the reason)
  - `dim_stations`: the id and the name are unique and not empty
  - the marts: the key columns are not empty, the month and year columns are unique where there is one row per month or year, and the route type has only its two values

## The marts

| Mart | The question it answers |
|---|---|
| `rides_per_month` | how many rides were there in each month? (117 months) |
| `monthly_growth` | how did each month compare with the month before? (`LAG`) |
| `running_total_per_year` | how many rides had there been by the end of each month of a year? |
| `busiest_station_per_year` | which start station was busiest each year? |
| `top_stations_per_year` | the top 3 start stations each year, with ties shown |
| `user_type_share_per_year` | the share of annual and casual riders in each year |
| `stations_gone_quiet` | which stations had rides in an earlier year but none in this year? (anti-join) |
| `top_routes_overall` | the 10 most common routes (start station to end station) |
| `top_routes_by_type` | the 10 most common routes of each type: round trips, and trips between two stations |

## What I found in the data

Details are in `NOTES.md` (date formats and station findings), `COLUMN_FINDINGS.md` (every column) and `PROFILING.md` (a reusable checklist of the checks).

- The same year can use several date conventions: in 2017 alone, Q1 and Q2 are day first, Q3 is month first, and Q4 uses a two-digit year.
- In the source CSVs the end station name is often a copy of the start station name, even when the end station id is different (about 91% of the rows in 2025). So end names can't be trusted, and names come from the id.
- 416 rides appear to end before they start. They are all in the hour when the clocks go back in November.
- Missing values are written as the word `NULL` in some files and as real empty values in others.
- A station id is not always a stable key. A dbt test found two station names shared by two ids. Using the current official Bike Share feed and a map check, I merged 7470 into 7398 and named 7322 and 7685 as the feed does (see `NOTES.md`).
- The busiest start station changes over time: Union Station in 2017, `York St / Queens Quay W` in 2018, 2019, 2021 and 2022, `Bay St / College St (East Side)` in 2023 and 2024, and the `Centre Island Ferry Dock` in 2025 (87,208 rides) and 2026. Many of the busiest stations are on or near the waterfront. I did not check why.
- Round trips (the same start and end station) make up 7 of the 10 most common routes, mostly at ferry docks and parks. The most common route between two different stations is `Centre Island Ferry Dock` to `Ward's Island Ferry Dock` (35,003 rides).
- The source uses two pairs of rider labels: `Casual` and `Member` (2017, 2024 to 2026), and `Casual Member` and `Annual Member` (2018 to 2023). They never overlap in a year, so I treat each pair as the same two groups. The annual share is between about 60% and 82% in most years, but only 37.7% in 2022 and 6.4% in 2023. That is what the source says, and I could not verify it, so I treat those two years as unreliable.
- The number of stations that had rides earlier but none in a given year grows from 4 (2018) to 101 (2026). The count is cumulative, and 2026 only has data up to September.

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

The dbt project replaces steps 12 to 15. Use **either** those SQL files **or** dbt, not both. dbt runs on top of the raw table, after step 11:

1. Create a dbt connection profile named `cycling_dbt` in `~/.dbt/profiles.yml`: type `postgres`, host `127.0.0.1`, port `5432`, your database user, password and name from `.env`, and schema `analytics`. Keep this file outside the repo, because it holds the password.
2. Check the connection: `uv run dbt debug --project-dir cycling_dbt`
3. Load the two seeds: `uv run dbt seed --project-dir cycling_dbt`
4. Build all the models and marts: `uv run dbt run --project-dir cycling_dbt` (dbt works out the order from the `ref()` calls)
5. Run the tests: `uv run dbt test --project-dir cycling_dbt`

The dbt `dim_stations` also applies the station decisions (7470 merged into 7398, and the names of 7322 and 7685). The SQL file `03` does not.

## Known limitations

- About 161,000 rides (0.36%) have a start station name that doesn't match any station in the table, and no station id. They stay without an id.
- The end station names of 11,947 rides come straight from the source and may be wrong: their end id has no row in `staging.stations`, so `05` could not replace the name. For all other rides the name comes from the station table.
- A few rides have extreme durations (0 seconds, and one of about 143 days). They are kept as they are.
- There is no data after 30 September 2026.
- About 83,800 rides from 2018 to 2023, recorded at station 7322 as `King St W / Brant St`, carry the name `East Liberty St / Western Battery Rd` in the dbt station table, because station names follow the current official feed.
- Station 7470 is merged into 7398, although the two were both in use in 2019-2021 (about 50 m apart). It is a judgement.
- The annual and casual shares for 2022 and 2023 look inconsistent with the other years. They come from the source labels, which I could not verify.
- `stations_gone_quiet` is cumulative (a station that stops in 2022 also appears in later years), and 2026 has data only up to September.
- Station names follow the current official feed where I checked them (7322, 7685). I did not compare all station names with it. The feed returned 1,089 entries, while the dataset page says 625 stations, so not every entry in the feed is an active station.

## What's next

- Orchestration with Airflow: download, load, fixes, then `dbt seed`, `dbt run` and `dbt test` in order
- Compare all station names against the current official feed
