{{ config(materialized='table') }}

-- Busiest start station for each year.
-- 2017 rides are grouped by name, including rides whose id was filled in from the name.
WITH cte AS (
    SELECT EXTRACT(YEAR FROM start_time) AS year,
           start_station_name,
           COUNT(*) AS rides,
           ROW_NUMBER() OVER (
               PARTITION BY EXTRACT(YEAR FROM start_time)
               ORDER BY COUNT(*) DESC
           ) AS rank
    FROM {{ ref('rides_clean') }}
    WHERE EXTRACT(YEAR FROM start_time) BETWEEN 2017 AND 2026
      AND start_station_name IS NOT NULL
    GROUP BY 1, 2
)
SELECT year,
       start_station_name,
       rides
FROM cte
WHERE cte.rank = 1
ORDER BY year