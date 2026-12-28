{{ config(materialized='table') }}

-- Stations that "went quiet": they had rides in an earlier year but none in this year.
WITH station_years AS (
    SELECT EXTRACT(YEAR FROM start_time) AS year,
           start_station_id,
           COUNT(*) AS rides
    FROM {{ ref('rides_clean') }}
    WHERE start_station_id IS NOT NULL
    GROUP BY 1, 2
),
years AS (
    SELECT DISTINCT year
    FROM station_years
),
station_first_year AS (
    SELECT start_station_id,
           MIN(year) AS first_year
    FROM station_years
    GROUP BY start_station_id
)
SELECT sfy.start_station_id AS station_id,
       st.station_name,
       y.year AS quiet_year
FROM station_first_year AS sfy
CROSS JOIN years AS y
LEFT JOIN station_years AS sy
       ON sy.start_station_id = sfy.start_station_id
      AND sy.year = y.year
LEFT JOIN {{ ref('dim_stations') }} AS st
       ON st.station_id = sfy.start_station_id
WHERE y.year > sfy.first_year
  AND sy.start_station_id IS NULL
ORDER BY y.year, sfy.start_station_id