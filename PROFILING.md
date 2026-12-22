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
| Missing values | empty values break assumptions | `COUNT(*) - COUNT(col)` or `WHERE col IS NULL` | 14,979 empty `end_time` in 2024-2026 |
| The word `NULL` as text | `IS NULL` doesn't see it and casts fail | `WHERE col = 'NULL'`, `WHERE col LIKE 'NU%'` | `NULLNULL` in `end_time`; `NULL` in `end_station_id` |
| Shape of the values | finds formats at a glance | replace each digit with `9`: `regexp_replace(col, '[0-9]', '9', 'g')`, group and count | three date conventions in 2017 |
| Profile per source file, not just per year | one file can differ from its neighbours | `GROUP BY source_file` | the Q1, Q2, Q3 and Q4 files of 2017 |

## Number columns
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Only digits | a cast fails on letters or stray text | `WHERE regexp_replace(col, '[0-9]', '', 'g') <> ''` (empty result = clean) | `trip_id` was clean |
| Range and size | the value must fit the target type | `MAX(col::bigint)` and compare with the type's limit | `trip_id` max 51.5 million, fits `integer` |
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
