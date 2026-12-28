# Column findings for `raw.rides`

Profiled on 2026-12-21. Results come from queries run on the full table
(44,270,716 rows after the 13 duplicates below were removed, 74 files,
2017 to 2026). Raw stores every column as text. "Staging" is what
`sql/02_create_staging.sql` should do with the column.

Date formats are written up in `NOTES.md`. The checks themselves are in
`PROFILING.md`.

## Summary

| Column | Raw problem | Staging |
|---|---|---|
| `trip_id` | 13 ids appeared twice (fixed in raw) | `::integer` |
| `trip_duration` | none; some outliers | `::integer` |
| `start_time` | four date formats by file | four-rule `CASE` |
| `end_time` | same four formats; one bad row (fixed in raw) | four-rule `CASE` |
| `start_station_id` | missing for most of 2017 | `::integer` |
| `end_station_id` | `.0` endings; the word `NULL` | `NULLIF(...,'NULL')::numeric::integer` |
| `bike_id` | the word `NULL` | `NULLIF(...,'NULL')::integer` |
| `user_type` | four labels for two kinds of rider | `CASE` to two labels: `Annual Member`, `Casual Member` |
| `bike_model` | half the rows empty | unchanged |
| `start_station_name`, `end_station_name` | the word `NULL`; stray spaces (2017, 2025); **end name is often a copy of the start name in the source** | `NULLIF(trim(name), 'NULL')`; names for rides come from `staging.stations` by id |

## trip_id
- Only digits, none missing, largest 51,513,587 (fits `integer`).
- 44,270,729 rows but 44,270,716 distinct ids: 13 ids were used twice.
  All 13 are in the 2021 files (Feb, Mar, Apr, Jun), twice in the same file
  with the same `start_time`: one complete row, and one copy whose
  `end_station_id` and `end_station_name` hold the text `NULL`.
- Fix: deleted the 13 incomplete copies from `raw.rides`
  (`sql/remove_duplicate_trip_ids.sql`, result `DELETE 13`). Run it again if
  raw is ever reloaded.
- Staging: `trip_id::integer`.

## trip_duration
- Only digits. 16 rows are missing (real empty values).
- Range: 0 to 12,403,785 seconds.
- Outliers, not type problems: 0-second rides, and a longest ride of about
  143 days, which cannot be a real ride. Staging keeps them as they are. Decide
  what to do with them in the analysis step.
- Staging: `trip_duration::integer`.

## start_time
- Four formats depending on the file (see `NOTES.md`): day first for 2017 Q1
  and Q2, month first with a 2-digit year for 2017 Q4, ISO for 2024-2026,
  month first with a 4-digit year for everything else.
- All four rules ran on every row without error, and each file's first and
  last ride fell inside its own period.
- Staging: the four-rule `CASE` on `source_file`, with `::timestamp`.

## end_time
- Same four formats as `start_time`; the same four rules ran without error.
- Bad row: trip 2302635 (2017 Q4) had the text `NULLNULL`. It was the only
  value starting with `NU`. Fixed in raw by setting it to NULL
  (`sql/fix_bad_end_time.sql`).
- 14,979 rows in 2024-2026 have no `end_time` (real empty values). They stay
  empty.
- The latest `end_time` of a file can fall a day after its period (rides that
  cross midnight). That is normal.
- Staging: the same four-rule `CASE` as `start_time`.

## start_station_id
- Only digits (the cast to a number ran without error), no `NULL` words.
- 1,026,900 rows are missing: 1,026,893 in 2017 (the older layout has no
  station ids) and 7 in 2025. All are real empty values.
- Range 7000 to 8273.
- Staging: `start_station_id::integer`.
- Idea for later: 2017 rows have station names but no ids, so ids may be
  fillable from the names.

## end_station_id
- 13,761,893 values end in `.0` (like `7037.0`). Checked that no value has a
  real decimal part (0 rows).
- 7,934 rows hold the word `NULL`.
- Nothing else was found.
- With the words treated as empty, 1,062,963 rows are missing. Range 7000 to
  8273.
- Staging: `NULLIF(end_station_id, 'NULL')::numeric::integer`.

## bike_id
- The only non-digit value was the word `NULL`: 276 rows. No decimals.
- 3,415,600 rows are missing (real empties plus the 276 words). Range 14 to
  11,973 (fits `integer`).
- Not checked: which years the missing values come from. I suspect layouts
  without a `bike_id` column, but that is not confirmed.
- Staging: `NULLIF(bike_id, 'NULL')::integer`.

## user_type
- Four values: `Member` 16,870,455, `Casual Member` 11,632,487,
  `Annual Member` 9,550,072, `Casual` 6,217,702. None missing, no `NULL` word.
- They are two kinds of rider under two names each. Checked by year (raw
  table): 2017 uses `Casual` and `Member`; 2018 to 2023 use `Annual Member` and
  `Casual Member`; 2024 to 2026 use `Casual` and `Member`. Each year uses one
  pair and the pairs never overlap in a year, so merging them is supported by
  the data.
- The annual share by year (from the `user_type_share_per_year` mart) is 78.0%
  (2017), 81.8%, 76.2%, 64.3%, 59.9% (2021), **37.7% (2022), 6.4% (2023)**, then
  77.2% (2024), 72.6% and 68.3% (2026). The values for 2022 and 2023 come from
  the source labels and look inconsistent with the other years. I could not
  verify them, and treat those two years as unreliable.
- Decision: staging maps them to two values: `Member` and `Annual Member`
  become `Annual Member`; `Casual` and `Casual Member` become `Casual Member`.
  `ELSE user_type` keeps an unexpected label visible instead of turning it into
  an empty value.
- Raw keeps all four original labels. The mapping happens only in the staging
  query.

## bike_model
- Values: `ICONIC` 17,490,330, `EFIT` 2,841,435, `EFIT G5` 1,195,701,
  `ASTRO` 68,322.
- 22,674,928 rows (about half) are empty. They are real empty values, not the
  word `NULL`. Older layouts have no `bike_model` column, which would explain
  it (not checked by year).
- Staging: unchanged.

## start_station_name and end_station_name
- A missing station is written differently over time:
  - 2019-2023: the word `NULL` (for example 183,466 start names in 2022 and
    595,075 in 2023).
  - 2024-2026: real empty values (for example 8,424 end names in 2024 and
    12,951 in 2026).
  - 2017: one `NULL` word, the broken Q4 row.
- Distinct names per year grow from 293 (2017) to 1,105 (2025). The counts
  for 2020-2023 include the word `NULL` as one "name".
- 1,556 different exact names across all years, but 1,503 after `lower()` and
  `trim()`: 53 names differ only by capital letters or stray spaces.
- Per year, the exact and cleaned counts differ only in 2025 (1,105 against
  1,052 for start names, 1,106 against 1,053 for end names), so all 53 are
  there. Stray spaces explain them: 263,653 rows in 2025 have spaces at the
  start or end of the start name, and the same number for the end name.
  Capital letters were not separated out.
- 2017 also has stray spaces (5,963 start names, 6,170 end names), but those
  names have no unspaced twin, so the counts don't change.
- No blank names or names made of spaces only, in any year.
- The station ids run from 7000 to 8273 (at most 1,274 stations), so 1,503
  names is too many. Some names are the same station under another label.
- Start side: each id has at most 6 names, all variants of one station.
- **End side: the name is unreliable.** In the source CSVs the end station
  name is often a copy of the start station name even though the end id is
  different: 7,093,016 of 7,812,520 rows in 2025 (about 91%), 187,477 in 2024
  and 226,214 in 2026. It is in the source files, not in the loading. That is
  why one id (7000) showed 629 names when the start and end columns were
  combined.
- Still open, in the other direction: one name with several ids. Not checked.
- Staging: `NULLIF(trim(name), 'NULL')` on both name columns, with the same
  rule for each. `trim()` runs first, so a `NULL` word with spaces around it
  would still be caught.
- `staging.stations` (1,195 stations, `sql/03_create_stations.sql`) has one row
  per start station id, with its most common start name. Both the start and
  the end ids of a ride point to it. End names should be looked up from the end
  id, not taken from the source.
- 1,026,900 rides have no start id (almost all 2017). Of their 272 names, 230
  match `staging.stations` exactly. The other names cover about 161,000 rides.
  Decision: those rides keep an empty station id.
- The 230 matching names were filled in by `sql/04_fill_start_station_ids.sql`
  (`UPDATE 865414`). The count of rides still without a start id is 161,486,
  as expected.
- `sql/05_set_station_names_from_ids.sql` replaced the start and end names of
  every ride by the station table's name for its id (4,251,295 start names and
  10,502,682 end names). Afterwards no id that is in the station table has
  more than one name, on either side.
- 11,947 rides have an end id with no row in `staging.stations`. Their end
  names are left as they are.

- Station ids can change meaning over time. A dbt test found two names with
  two ids each (`King St W / Brant St`: 7322 and 7685; `York St / Lake Shore
  Blvd W`: 7398 and 7470). Decisions, from the current official feed and a map
  check: 7470 is merged into 7398; 7322 is named
  `East Liberty St / Western Battery Rd` and 7685 `King St W / Brant St`
  (limitation: about 83,800 rides at 7322 from 2018-2023 were recorded as
  `King St W / Brant St`). Details are in `NOTES.md`. In dbt this is done
  with two seeds. `dim_stations` has 1,194 stations and its tests pass.

## Still open
- `end_time` earlier than `start_time`: 416 rides, all in the hour when the
  clocks go back in November. Kept as they are. Use `trip_duration_seconds`
  for ride length.
- Missing `bike_id` and empty `bike_model` by year: not run.
- Whether times are Toronto local time: not confirmed.
- Names with more than one id: found two with the dbt test and handled them
  (see above). Comparing all station names against the current feed was not
  done.
- The end ids that have no row in `staging.stations` (11,947 rides) were
  left as they are.
- Staging build checks are done: row count 44,270,716 (same as raw),
  `user_type` has two values, `trip_id` is unique.
