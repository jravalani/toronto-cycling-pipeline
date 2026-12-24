{{ config(materialized='table') }}
SELECT r.trip_id,
       r.trip_duration_seconds,
       COALESCE(sm.new_station_id, r.start_station_id) AS start_station_id,
       r.start_time,
       r.start_station_name,
       COALESCE(em.new_station_id, r.end_station_id) AS end_station_id,
       r.end_time,
       r.end_station_name,
       r.bike_id,
       r.user_type,
       r.bike_model
FROM {{ ref('stg_rides') }} AS r
LEFT JOIN {{ ref('station_id_merges') }} AS sm ON r.start_station_id = sm.old_station_id
LEFT JOIN {{ ref('station_id_merges') }} AS em ON r.end_station_id = em.old_station_id