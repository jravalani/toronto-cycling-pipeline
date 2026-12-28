{{ config(materialized='table') }}

-- Cumulative rides within each year, month by month.
SELECT EXTRACT(YEAR FROM month)  AS year,
       EXTRACT(MONTH FROM month) AS month,
       rides,
       SUM(rides) OVER (
           PARTITION BY EXTRACT(YEAR FROM month)
           ORDER BY EXTRACT(MONTH FROM month)
       ) AS rides_so_far
FROM {{ ref('rides_per_month') }}
ORDER BY year, month