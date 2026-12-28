{{ config(materialized='table') }}

WITH typed_rides AS (
    SELECT start_station_name,
           end_station_name,
           CASE WHEN start_station_id = end_station_id THEN 'round trip' ELSE 'between stations' END AS route_type
    FROM {{ ref('rides_clean') }}
    WHERE start_station_id IS NOT NULL
      AND end_station_id IS NOT NULL
),
routes AS (
    SELECT route_type,
           start_station_name,
           end_station_name,
           COUNT(*) AS rides,
           ROW_NUMBER() OVER (PARTITION BY route_type ORDER BY COUNT(*) DESC) AS rank
    FROM typed_rides
    GROUP BY route_type, start_station_name, end_station_name
)
SELECT route_type, rank, start_station_name, end_station_name, rides
FROM routes
WHERE rank <= 10
ORDER BY route_type, rank