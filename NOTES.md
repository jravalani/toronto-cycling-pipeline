# Date format notes for `raw.rides.start_time`

Profiled on 2026-12-20.

## Method
1. Replaced every digit with `9` using `regexp_replace`, then grouped by
   `source_year` to see the distinct date shapes.
2. Tested day/month order by searching for a 13 in the first or second
   position. A 13 can only be a day.
3. Read the 2017 CSV files to follow how the dates progress.

## Findings

| Period | Format | Example |
|---|---|---|
| 2017 Q1 and Q2, days 1–12 | `D/M/YYYY H:MM`, day first, no leading zeros | `1/4/2017` is 1 April |
| 2017 Q1 and Q2, days 13+ | `DD/MM/YYYY H:MM`, day first, month zero-padded | `13/04/2017` |
| 2017 Q3 | `M/D/YYYY H:MM`, month first | `7/13/2017` |
| 2017 Q4 | `MM/DD/YY HH:MM:SS`, month first, 2-digit year | `10/13/17` |
| 2018 | `M/D/YYYY H:MM`, month first | `1/13/2018` |
| 2019–2023 | `MM/DD/YYYY HH:MM`, month first | 2019 has a 13 in the second position; no row in 2019–2023 starts with `13/` |
| 2024–2026 | ISO `YYYY-MM-DD HH:MM:SS` | unambiguous |

Times appear to use the 24-hour clock (no AM/PM).

## The main problem
A value like `7/1/2017` could be 7 January (Q1) or 1 July (Q3). Both rows
have `source_year = '2017'`, so the text alone can't tell them apart.

## Solution: pick the date format per file
`raw.rides` now has a `source_file` column, filled in by `load.py`
(`SET DEFAULT` per file, same way as `source_year`). Staging reads each date
with the rule for its file:

| Files (matched on `source_file`) | Rule | Files |
|---|---|---|
| path contains `2017 Q1` or `2017 Q2` | day first, `DD/MM/YYYY HH24:MI` | 2 |
| path contains `2017 Q4` | month first, `MM/DD/YY HH24:MI:SS` | 1 |
| path contains `2024`, `2025` or `2026` | ISO, plain `::timestamp` | 14 |
| everything else | month first, `MM/DD/YYYY HH24:MI` | 57 |

The 74 files add up (2 + 1 + 14 + 57). `to_timestamp()` returns a timestamp
with time zone, so the result is cast with `::timestamp` to keep the clock
time as written (times look like Toronto local time, not confirmed).

## Validation
- `start_time`: ran the four rules over all rows with no errors, and each
  file's first and last ride fell inside its own period.
- `end_time`: same four rules, ran with no errors (after the fix below).
  Latest `end_time` of a file can land a day after its period (rides that
  cross midnight), which is normal.
- 14,979 rows in 2024-2026 have no `end_time` (real NULLs). They convert to
  NULL and need no action.

## Bad row in raw data
Trip 2302635, in the 2017 Q4 file, has the text `NULLNULL` as its `end_time`
(plus a duration of 0 and empty end station, bike id and bike model). It was
the only row where `end_time` started with `NU`, and it made the date
conversion fail. Decision: keep the row and set `end_time` to NULL, applied
as a one-row `UPDATE` on `raw.rides` (script: `sql/fix_bad_end_time.sql`).
If `raw.rides` is ever reloaded from the CSVs, run that script again.

## trip_id
- All values contain only digits, none are missing, and the largest is
  51,513,587, so `trip_id` fits in an `integer`.
- 13 ids were not unique: 44,270,729 rows but 44,270,716 distinct ids.
  All 13 are in the 2021 files (Feb, Mar, Apr, Jun). Each id appears twice
  in the same file, with the same `start_time`: one complete row, and one copy
  whose `end_station_id` and `end_station_name` hold the text `NULL`.
  Decision: delete the 13 incomplete copies from `raw.rides` (script:
  `sql/remove_duplicate_trip_ids.sql`, result `DELETE 13`). Run it again if
  `raw.rides` is ever reloaded.
- Lesson: the `NULL` in those cells is the **word** `NULL`, not a real empty
  value. `IS NULL` finds nothing there, and a cast to a number would fail.
  The same may be true in other columns.

## Staging validation (2026-12-22)
- `staging.rides` has 44,270,716 rows, the same as raw. Every `trip_id` is
  unique and `user_type` has two values. Earliest ride is 2017-01-01 and the
  latest is 2026-09-30 (the 2026 file ends in September).
- 416 rides have an `end_time` earlier than their `start_time`. All of them
  are on the first Sunday of November between 01:00 and 02:00, when the
  clocks go back and the local time repeats (5 Nov 2017, 4 Nov 2018,
  3 Nov 2019, 1 Nov 2020, and so on). The durations match the clock change.
  The times are local clock times with no time zone, and this fits Toronto.
  Decision: keep them as they are, and use `trip_duration_seconds` for ride
  length, never `end_time - start_time`.

## Station ids and names
- On the start side, each id has at most 6 different names, and they are
  variants of one station.
- **The end station name in the source files is unreliable.** The end name is
  often a copy of the start name, even when the end id is different:
  2025: 7,093,016 of 7,812,520 rows (about 91%); 2024: 187,477 rows;
  2026: 226,214 rows. Example from the March 2025 file: start id 7850 and name
  `Maud St / Adelaide St W - SMART`, end id 7035 with the same name, while id
  7035 on the start side is `Queen St W / Ossington Ave`. This is in the
  source CSVs, not in the loading. It is why id 7000 had 629 names when the
  start and end columns were combined.
- Decision: `staging.stations` has one row per station id, with the most
  common **start** name for that id (1,195 stations;
  `sql/03_create_stations.sql`). End names should come from the end id through
  this table.
- Not resolved: an id with two real stations, or one station with two ids.
  Checked on the start side only.

## Rides with no station id
- 1,026,900 rides have no `start_station_id`: 1,026,893 in 2017 (the older
  layout has no ids) and 7 in 2025. They have 272 different names. One of
  them is an empty name (7 rides with neither id nor name).
- 230 of those names match a name in `staging.stations` exactly. Their ids can
  be filled in from the name. Done in `sql/04_fill_start_station_ids.sql`:
  `UPDATE 865414`. Rebuilding `staging.rides` loses these ids, so run that
  script again after `02` and `03`.
- About 161,000 rides (0.36% of all rides) have names with no exact match.
  Checked by hand, the biggest ones: a few are spelling variants
  (`Beverly  St / Dundas St W` -> 7027, `Fort York  Blvd / Capreol Crt` -> 7000,
  `Lake Shore Blvd W / Ontario Dr(Ontario Place)` -> probably 7242). Others are
  ambiguous (`Simcoe St / Wellington St W` has 4 candidates, `Bay St / Bloor St W`
  has an East and a West side, `University Ave / King St W` has 2) or not in the
  table. Removing extra spaces did not make any of them match.
  Decision: skip them all. Their station id stays empty.

## Station names in staging.rides
- After the fill-in, 161,486 rides have no start id (1,026,900 minus 865,414),
  as expected.
- 11,947 rides have an end id that has no row in `staging.stations`.
  Decision: leave them as they are. Their end names come from the source and
  may be wrong. A ride returning to the same station is normal, so an end name
  equal to the start name is not wrong by itself. The wrong copies had the same
  name but a different id.
- `sql/05_set_station_names_from_ids.sql` gives every ride the name that
  `staging.stations` has for its id: 4,251,295 start names and 10,502,682 end
  names changed (`UPDATE 4251295`, `UPDATE 10502682`). Run it after `04`. It
  is lost if `staging.rides` is rebuilt, so run `03`, `04` and `05` again.
- Check after the update: no start id has more than one name, and no end id
  that is in `staging.stations` has more than one name. Both returned no rows.

## Station ids that change meaning (found with a dbt test)
- The dbt test "station name is unique" on `dim_stations` failed for two names,
  each with two ids: `King St W / Brant St` (7322 and 7685) and
  `York St / Lake Shore Blvd W` (7398 and 7470).
- The official Bike Share feed (`station_information`, GBFS format, checked
  on 24 Dec 2026) returned 1,089 entries. The dataset page says 625 stations,
  and documentation I read says about 650 active ones, so not every entry is an
  active station (I don't know what the others are). Its ids are numeric, run from
  7000 to 8311 and match the ids in the ride files (for example 7000 is
  `Fort York  Blvd / Capreol Ct`). It has a name, location and capacity for
  each station. It only shows the stations that exist now, not past ones. The
  Open Data Toronto page says historical station locations are not published
  (a public request is in the backlog).
- **7398 and 7470.** In the ride data, 7398 was `York St / Harbour St` in
  2019-2021, `York St / Lakeshore St W - South` in 2021-2023, and
  `York St / Lake Shore Blvd W` from 2024. Id 7470 was
  `York St / Lake Shore Blvd W` in 2019-2021 and is not used after that. It is
  not in the feed. Both ids were in use at the same time in 2019-2021.
  By a map check, `Harbour St` and `Lake Shore Blvd W` are different
  intersections about 50 m apart, and `Lakeshore St W` is the same
  intersection as `Lake Shore Blvd W`.
  Decision: 7470 is merged into 7398 (treated as the same station), because
  they are about 50 m apart. This is a judgement, not something the data proves.
- **7322 and 7685.** Id 7322 is `King St W / Brant St` from 2018 to 2023
  (about 83,800 rides) and `East Liberty St / Western Battery Rd` from 2024
  (about 61,200 rides). Id 7685 has no name in 2021-2023 (about 22,500 rides)
  and is `King St W / Brant St` from 2024. The feed says 7322 is
  `East Liberty St / Western Battery Rd` and 7685 is `King St W / Brant St`.
  It looks like the id 7322 was given to a different station in 2024 (my
  reading of the pattern; the data does not say so).
  Decision: use the names from the current feed. 7322 is
  `East Liberty St / Western Battery Rd` and 7685 is `King St W / Brant St`.
  Limitation: the 2018-2023 rides recorded at 7322 as `King St W / Brant St`
  now carry the East Liberty name.
- Where it lives in dbt: two seeds, `station_id_merges` (7470 -> 7398) and
  `station_name_overrides` (the two names), used by the models
  `int_rides_ids_fixed` and `dim_stations`. After this, `dim_stations` has
  1,194 stations and all four of its tests pass.
- Lesson: an id is not always a stable key. It can change meaning over time, and
  a name can be shared by two ids.

## To check
- Confirm that 1 July is written `7/1/2017` in the Q3 file.
- Confirm the year in the Q4 file has 2 digits, as the query results showed.
- Names with more than one id: the dbt test found two (see above). Other
  ids with more than one real station: only checked through that test.
- Compare all station names against the current feed (not done).
- The `user_type` label pairs are supported by the year breakdown (each year
  uses one pair), but the annual share looks inconsistent in 2022 (37.7%) and
  2023 (6.4%). The cause is not known.