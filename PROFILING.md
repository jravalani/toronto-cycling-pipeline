# Data profiling checklist

Run these on a column before casting it or trusting it. Examples use
`raw.rides` from the Toronto cycling pipeline.

## Row level
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Row count per group (year, file) | totals should look sensible and grow or hold steady | `SELECT source_year, COUNT(*) ... GROUP BY ...` | all years loaded; one file was missing (still zipped) |
| Count the files loaded | every source file should be accounted for | `SELECT COUNT(DISTINCT source_file) ...` | 73, then 74 |
| Keep the source file on every row | the same text can mean different things in different files | a `source_file` column | `7/1/2017` is 7 Jan or 1 Jul |

## Every column
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Missing values | empty values break assumptions | `COUNT(*) - COUNT(col)` or `WHERE col IS NULL` | 14,979 empty `end_time` in 2024-2026; 1,026,900 empty `start_station_id` |
| Where the missing values are | a big gap may be one layout that lacks the column, not a data problem | `WHERE col IS NULL GROUP BY source_year` | the missing `start_station_id`s are 2017 (older layout has no ids), plus 7 in 2025 |
| The word `NULL` as text | `IS NULL` doesn't see it and casts fail | `WHERE col = 'NULL'`, `WHERE col LIKE 'NU%'` | `NULLNULL` in `end_time`; 7,934 `NULL` words in `end_station_id` |
| What is left after removing the digits | one short list of oddities instead of thousands of distinct values | `SELECT regexp_replace(col, '[0-9]', '', 'g') AS leftover, COUNT(*) ... WHERE ... <> '' GROUP BY leftover` | `.` (the `.0` endings) and `NULL` in `end_station_id` |
| Shape of the values | finds formats at a glance | replace each digit with `9`: `regexp_replace(col, '[0-9]', '9', 'g')`, group and count | three date conventions in 2017 |
| Profile per source file, not just per year | one file can differ from its neighbours | `GROUP BY source_file` | the Q1, Q2, Q3 and Q4 files of 2017 |

## Number columns
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Only digits | a cast fails on letters or stray text | `WHERE regexp_replace(col, '[0-9]', '', 'g') <> ''` (empty result = clean) | `trip_id`, `trip_duration` and `start_station_id` were clean |
| Numbers written with `.0` | the text `7037.0` can't be cast straight to `integer` | cast `::numeric::integer`, after checking no value has a real decimal part: `WHERE col LIKE '%.%' AND col NOT LIKE '%.0'` (expect 0) | `end_station_id`: 13.7 million values end in `.0`, no real decimals |
| Range and size | the value must fit the target type | `MAX(col::bigint)` and compare with the type's limit | `trip_id` max 51.5 million, fits `integer`; station ids 7000-8273 |
| Outliers | a value can fit the type and still be implausible | `MIN` and `MAX`, then ask whether they make sense | `trip_duration`: 0 seconds, and 12.4 million seconds (about 143 days). Staging keeps them as they are; decide in the analysis step |
| Uniqueness (for IDs) | an id should identify one row | `COUNT(*)` against `COUNT(DISTINCT col)` | 13 repeated `trip_id`s in 2021 |

## Date columns
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Day/month order | `03/04/2017` could be either | search for a 13 in the first or second position | day first in 2017 Q1-Q2 |
| Dates fall inside the file's period | a wrong order can pass without error | `MIN` and `MAX` of the parsed date per file | all matched |
| End not before start | catches swapped or misread dates | `WHERE end_time < start_time` | (still to run) |

## SQL reminders
- `COUNT(*)` counts rows. `COUNT(col)` skips NULLs. `COUNT(DISTINCT col)` counts different non-NULL values.
- `MIN` and `MAX` on text sort alphabetically, not by number or date.
- `WHERE` filters rows. `HAVING` filters groups.
- `to_timestamp()` returns a time zone value. Add `::timestamp` to keep the clock time.
- A test that finds nothing must read every row. A test that finds something stops early.
- `NULLIF(col, 'NULL')` turns the word `NULL` into a real empty value. Use it inside the cast when many rows have it. For one or two rows, a documented one-off fix is simpler.
- Ask first whether a problem is about the **type** (a cast would fail) or about the **meaning** (an outlier). Staging fixes the first and only records the second.
