{{ config(materialized='table') }}

-- Share of annual and casual riders in each year.
SELECT EXTRACT(YEAR FROM start_time) AS year,
       COUNT(*) AS total_rides,
       SUM(CASE WHEN user_type = 'Annual Member' THEN 1 ELSE 0 END) AS annual_member_rides,
       SUM(CASE WHEN user_type = 'Casual Member' THEN 1 ELSE 0 END) AS casual_member_rides,
       ROUND(100.0 * SUM(CASE WHEN user_type = 'Annual Member' THEN 1 ELSE 0 END) / COUNT(*), 1) AS annual_pct,
       ROUND(100.0 * SUM(CASE WHEN user_type = 'Casual Member' THEN 1 ELSE 0 END) / COUNT(*), 1) AS casual_pct
FROM {{ ref('rides_clean') }}
GROUP BY EXTRACT(YEAR FROM start_time)
ORDER BY year