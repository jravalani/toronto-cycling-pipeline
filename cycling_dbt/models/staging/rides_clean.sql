{{ config(materialized='table') }}

WITH ids_filled AS (
    -- layer 1: fill in missing start ids from the start name (old 04)
    SELECT r.trip_id,
           r.trip_duration_seconds,
           COALESCE(r.start_station_id, s.station_id) AS start_station_id,
           r.start_time,
           r.start_station_name,
           r.end_station_id,
           r.end_time,
           r.end_station_name,
           r.bike_id,
           r.user_type,
           r.bike_model
    FROM {{ ref('int_rides_ids_fixed') }} AS r
    LEFT JOIN {{ ref('dim_stations') }} AS s
           ON r.start_station_name = s.station_name
)
-- layer 2: set the names from the ids (old 05)
SELECT f.trip_id,
       f.trip_duration_seconds,
       f.start_station_id,
       f.start_time,
       COALESCE(ss.station_name, f.start_station_name) AS start_station_name,
       f.end_station_id,
       f.end_time,
       COALESCE(es.station_name, f.end_station_name) AS end_station_name,
       f.bike_id,
       f.user_type,
       f.bike_model
FROM ids_filled AS f
LEFT JOIN {{ ref('dim_stations') }} AS ss ON f.start_station_id = ss.station_id
LEFT JOIN {{ ref('dim_stations') }} AS es ON f.end_station_id = es.station_id