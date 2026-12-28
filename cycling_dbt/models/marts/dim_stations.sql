{{ config(materialized='table') }}
SELECT start_station_id AS station_id,
       COALESCE(overrides.station_name, ranked.start_station_name) AS station_name
FROM (
    SELECT start_station_id,
           start_station_name,
           COUNT(*) AS rides,
           ROW_NUMBER() OVER (
            PARTITION BY start_station_id
            ORDER BY COUNT(*) DESC, start_station_name
           ) AS rn
    FROM {{ ref('int_rides_ids_fixed')}}
    WHERE start_station_id IS NOT NULL AND start_station_name IS NOT NULL
    GROUP BY 1, 2
) AS ranked
LEFT JOIN {{ ref('station_name_overrides') }} AS overrides
    ON ranked.start_station_id = overrides.station_id
WHERE rn = 1