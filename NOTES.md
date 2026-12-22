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

## To check
- Confirm that 1 July is written `7/1/2017` in the Q3 file.
- Confirm the year in the Q4 file has 2 digits, as the query results showed.
- After staging is built: check that no `end_time` is earlier than its
  `start_time`.
- Check the other staging columns (`trip_duration`, station ids, `bike_id`)
  against all years, including for the word `NULL` as text. Their casts were
  written when only the 2026 file was loaded.