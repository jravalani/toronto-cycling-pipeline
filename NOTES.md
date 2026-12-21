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

## To check
- Confirm that 1 July is written `7/1/2017` in the Q3 file.
- Confirm the year in the Q4 file has 2 digits, as the query results showed.
- `end_time` has not been profiled.

## Next step
Add a `source_file` column to `raw.rides`, fill it from `load.py`, and reload.
Then pick the date format per file in staging.