{{ config(materialized='table') }}

-- The 10 most common routes (start station to end station), round trips included.
-- Rides without a start or end station id are left out.
SELECT start_station_name,
       end_station_name,
       COUNT(*) AS rides
FROM {{ ref('rides_clean') }}
WHERE start_station_id IS NOT NULL
  AND end_station_id IS NOT NULL
GROUP BY start_station_name, end_station_name
ORDER BY rides DESC
LIMIT 10