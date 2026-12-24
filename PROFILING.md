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

## Columns that should agree
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Id with more than one name | an id should mean one thing | `GROUP BY id HAVING COUNT(DISTINCT name) > 1` | start side: at most 6 names per id, all variants |
| Name with more than one id | the same thing under two keys | `GROUP BY name HAVING COUNT(DISTINCT id) > 1` | not run yet |
| A column that copies another column | a copy gives wrong values that look right | compare the two columns on rows where they should differ | the end station name was often a copy of the start name |
| Look at the source file before blaming the loader | decides which step needs fixing | read the raw CSV directly (`head`, `grep`, or a small script) | the copied end names are already in the CSVs |
| Combine two sources of the same kind carefully | two columns can have different quality | `UNION ALL` the two lists and group | the end side polluted the id 7000 names |
| An id that changes meaning over time | an id is not always a stable key | group the id by year and name, and look for a change | 7322 was `King St W / Brant St` until 2023 and `East Liberty St / Western Battery Rd` from 2024 |
| Write the assumption as a test | a test finds what you never thought to check | dbt `unique` on a column you assumed was unique | `unique` on `station_name` found two names with two ids |
| Compare with an official source | settles disputes the data can't | read the source's own list (here the Bike Share station feed) | the feed named 7685 and 7322 |
| Check after a bulk update that the rule holds | an update can miss rows | rerun the "id with more than one name" query, restricted to ids that are in the lookup table. It should return no rows | after `05`, no id in `staging.stations` has more than one name |

## Matching names to ids
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Exact match first | the cheap fix covers most rows | `WHERE name IN (SELECT name FROM lookup)` | 230 of 272 names matched |
| Count what is left in rides, not just names | shows how much it matters | `COUNT(*) ... WHERE name NOT IN (...)` | 161,000 rides, 0.36% of all |
| Check the biggest unmatched names by hand | a few names hold most of the rides | `ILIKE '%street%'` on the lookup, `AND` for both streets | few were real variants, several ambiguous |
| Don't guess when there are several candidates | a wrong id is worse than an empty one | | Simcoe / Wellington had 4 candidates |

## Date columns
| Check | Why | Pattern | Caught here |
|---|---|---|---|
| Day/month order | `03/04/2017` could be either | search for a 13 in the first or second position | day first in 2017 Q1-Q2 |
| Dates fall inside the file's period | a wrong order can pass without error | `MIN` and `MAX` of the parsed date per file | all matched |
| End not before start | catches swapped or misread dates | `WHERE end_time < start_time` | 416 rides, all in the hour when the clocks go back in November (a real effect of local times) |

## SQL reminders
- `COUNT(*)` counts rows. `COUNT(col)` skips NULLs. `COUNT(DISTINCT col)` counts different non-NULL values.
- `MIN` and `MAX` on text sort alphabetically, not by number or date.
- `WHERE` filters rows. `HAVING` filters groups.
- `to_timestamp()` returns a time zone value. Add `::timestamp` to keep the clock time.
- A test that finds nothing must read every row. A test that finds something stops early.
- `NULLIF(col, 'NULL')` turns the word `NULL` into a real empty value. Use it inside the cast when many rows have it. For one or two rows, a documented one-off fix is simpler.
- Ask first whether a problem is about the **type** (a cast would fail) or about the **meaning** (an outlier). Staging fixes the first and only records the second.
- SQL clauses run in this order: `FROM`, `WHERE`, `GROUP BY`, `HAVING`, `SELECT`, `ORDER BY`. That is why an alias from `SELECT` works in `ORDER BY` but not in `HAVING`.
- `ROW_NUMBER() OVER (PARTITION BY id ORDER BY count DESC)` numbers rows within each id, so `rn = 1` is the top row per group. Put it in a subquery, because `WHERE` can't filter on it directly.
- `UNION ALL` stacks two result sets and keeps duplicates, which you need for counting. `UNION` removes duplicates.
- `NULL <> ''` is neither true nor false, so rows with a real `NULL` never appear in `WHERE col <> ''`.
- `COALESCE(a, b)` returns `a` if it isn't empty, otherwise `b`. It only checks for empty, nothing else.
- A `JOIN` runs first and builds one wide table, then `SELECT` goes through it row by row. A `LEFT JOIN` keeps rows that have no match, with empty values in the joined columns.
- In dbt, a small CSV in `seeds/` loads as a table, so a decision (like a merge or a name correction) is stored as visible data. `ref()` points to another model or a seed.
