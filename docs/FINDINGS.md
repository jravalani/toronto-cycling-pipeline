# Findings and decisions

What was wrong with the source data, what I decided for each problem, and a reusable checklist of the checks I ran. Profiled in December 2026 on 44,270,716 rides (74 files, 2017 to 2026).

## 1. Layers

| Layer | What it holds |
|---|---|
| `raw.rides` | every column as text, untouched, plus `source_file` and `source_year`. Fixes are scripts, so they can be repeated |
| `stg_rides` | proper types, one date rule per file, the word `NULL` turned into a real empty value |
| `int_rides_ids_fixed` | station id merge (7470 into 7398), from a seed |
| `dim_stations` | one row per station id (1,194), the most common start name, with name overrides from a seed |
| `rides_clean` | missing start ids filled from the name (865,414 rides), names set from the ids |
| marts | nine analysis tables (section 5) |

The files in `sql/02` to `sql/05` are the first SQL-only version of the clean layers. dbt replaces them, and the results were checked to be identical.

## 2. Dates

The same text means different dates in different files, so each file gets its own rule, chosen from `source_file`:

| Files | Format |
|---|---|
| 2017 Q1, Q2 | day first (`D/M/YYYY`, month with a leading zero from the 13th) |
| 2017 Q3 | month first, 4-digit year |
| 2017 Q4 | month first, 2-digit year, with seconds |
| 2018 to 2023 | month first, 4-digit year |
| 2024 to 2026 | ISO (`YYYY-MM-DD HH:MM:SS`) |

`7/1/2017` is 7 January in Q1 and 1 July in Q3. I proved the order by searching for a 13 in the first or second position, and checked that each file's first and last ride fall in its own period. Times are local clock times (24-hour, no time zone). 416 rides seem to end before they start, all in the hour when the clocks go back in November, so ride length comes from `trip_duration_seconds`.

## 3. Columns

| Column | Problem | Treatment |
|---|---|---|
| `trip_id` | 13 ids appear twice (2021): one complete row and one copy with the end station as the word `NULL` | deleted the 13 incomplete copies (script) |
| `end_time` | one row has `NULLNULL` (trip 2302635), which crashed the date cast | set to empty (script) |
| `start_station_id` | missing for 1,026,893 rides in 2017 (that layout has no ids) and 7 in 2025 | filled from the station name where it matches exactly |
| `end_station_id` | 13.7 million values end in `.0`, 7,934 are the word `NULL` | `NULLIF`, then `::numeric::integer` |
| `bike_id` | 276 values are the word `NULL` | `NULLIF` |
| `bike_model` | half the rows are empty (older layouts have no such column) | unchanged |
| `user_type` | four labels: `Casual`/`Member` (2017, 2024 to 2026) and `Casual Member`/`Annual Member` (2018 to 2023), never overlapping in a year | mapped to two |
| station names | the word `NULL` (2019 to 2023), stray spaces (2017, 2025) | `NULLIF(trim(name), 'NULL')` |
| `trip_duration` | 0 seconds and one ride of about 143 days | kept |
| 2020-10 file | 249 rows with the trip id and the duration stuck together | `repair.py` |
| 2022-11 file | a zip inside a zip | unzipped by hand |

## 4. Stations

- **The end station name in the source is often a copy of the start name**, even when the end id differs (about 91% of the 2025 rows, checked in the CSV files). The id is the reliable part, so names come from the id, and the station table is built from the start columns only.
- A dbt test found two names shared by two ids: `King St W / Brant St` (7322, 7685) and `York St / Lake Shore Blvd W` (7398, 7470). The official station feed (1,089 entries; the dataset page says 625 stations) names 7322 `East Liberty St / Western Battery Rd` and 7685 `King St W / Brant St`. Decisions:
  - 7322 and 7685 are named as in the feed. About 83,800 rides at 7322 from 2018 to 2023 were recorded as `King St W / Brant St` and now carry the East Liberty name.
  - 7470 is merged into 7398 (about 50 m apart on a map). Both were in use in 2019 to 2021, so this is a judgement.
- 161,486 rides have no start id: their name has no exact match, or is ambiguous (for example `Simcoe St / Wellington St W` has four candidate stations). I chose not to guess.
- 11,947 rides have an end id that is not in the station table, so their end name stays as in the source.
- Five start ids (7683, 7697, 7714, 7722, 7690; 11,378 rides) only appear in rides without a station name, so they cannot be in `dim_stations`. The test excludes them, with a comment.

## 5. Marts

| Mart | Question |
|---|---|
| `rides_per_month` | rides in each month |
| `monthly_growth` | each month against the previous one (`LAG`) |
| `running_total_per_year` | rides so far within each year |
| `busiest_station_per_year` | the busiest start station each year |
| `top_stations_per_year` | the top 3 start stations each year, with ties |
| `user_type_share_per_year` | annual and casual share each year |
| `stations_gone_quiet` | stations with rides earlier but none in a given year (anti-join) |
| `top_routes_overall` | the 10 most common routes |
| `top_routes_by_type` | the 10 most common routes for round trips and for trips between two stations |

31 dbt tests cover `rides_clean` (unique and non-empty `trip_id`, the two `user_type` labels, valid start ids), `dim_stations` (unique, non-empty id and name) and the key columns of the marts.

## 6. What the data shows

- The busiest start station was Union Station (2017), `York St / Queens Quay W` (2018, 2019, 2021, 2022), `Bay St / College St (East Side)` (2023, 2024) and the `Centre Island Ferry Dock` (2025, with 87,208 rides, and 2026). Many are on or near the waterfront. I did not check why.
- Round trips are 7 of the 10 most common routes, mostly at ferry docks and parks. The most common route between two stations is `Centre Island Ferry Dock` to `Ward's Island Ferry Dock` (35,003 rides).
- The annual share of riders is between about 60% and 82% in most years, but 37.7% in 2022 and 6.4% in 2023. That is what the source labels say. I could not verify it, so I treat those years as unreliable.
- The stations that had rides earlier but none in a given year grow from 4 (2018) to 101 (2026). The count is cumulative, and 2026 only has data to September.

## 7. Limitations

- No data after September 2026.
- 161,486 rides have no station id, and 11,947 keep a source end name that may be wrong.
- Station names follow the current official feed only where I checked them (7322, 7685). I did not compare all names.

## 8. Checklist of data checks

| Check | How |
|---|---|
| Missing values | `COUNT(*) - COUNT(col)`, or `WHERE col IS NULL` |
| The word `NULL` as text | `WHERE col = 'NULL'` or `LIKE 'NU%'`. `IS NULL` does not see it, and a cast to a number fails on it |
| Shape of values | replace each digit with `9` (`regexp_replace`), group and count |
| Only digits | remove the digits and look for what is left over |
| Range and size | `MIN` and `MAX` after the cast, against the type's limit |
| Uniqueness | `COUNT(*)` against `COUNT(DISTINCT col)` |
| Date order | search for a 13 in the first or second position; check each file's `MIN` and `MAX` date |
| Ids and names that should agree | group by the id and keep the groups with more than one name, then the other way around |
| A column copying another column | compare them on rows where they should differ |
| A suspect value | read the source file before blaming the loader |
| Assumptions | write them as dbt tests (`unique`, `not_null`, `accepted_values`, `relationships`) |
