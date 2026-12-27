{{ config(materialized='table') }}

-- The top 3 start stations in each year.
-- RANK is used so that tied stations share a rank, so a year can have more than 3 rows.
WITH cte AS (
    SELECT EXTRACT(YEAR FROM start_time) AS year,
           start_station_name,
           COUNT(*) AS rides,
           RANK() OVER (
               PARTITION BY EXTRACT(YEAR FROM start_time)
               ORDER BY COUNT(*) DESC
           ) AS rank
    FROM {{ ref('rides_clean') }}
    WHERE EXTRACT(YEAR FROM start_time) BETWEEN 2017 AND 2026
      AND start_station_name IS NOT NULL
    GROUP BY 1, 2
)
SELECT year,
       rank,
       start_station_name,
       rides
FROM cte
WHERE cte.rank <= 3
ORDER BY year, rank