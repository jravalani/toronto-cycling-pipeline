-- Step 1: create the staging schema (first cleaned layer, built from raw)
CREATE SCHEMA IF NOT EXISTS staging;

-- Step 2: build staging.rides from raw.rides with proper types
-- raw.rides is only read, never changed
-- end_station_id is stored in the file as text like '7037.0', so it goes
-- text -> numeric -> integer (checked first: no value had a real decimal part)
CREATE TABLE staging.rides AS
SELECT
    trip_id::integer AS trip_id,
    trip_duration::integer AS trip_duration_seconds,
    start_station_id::integer AS start_station_id,
    CASE
        WHEN source_file LIKE '%2017 Q1%' OR source_file LIKE '%2017 Q2%'
            THEN to_timestamp(start_time, 'DD/MM/YYYY HH24:MI')::timestamp
        WHEN source_file LIKE '%2017 Q4%'
            THEN to_timestamp(start_time, 'MM/DD/YY HH24:MI:SS')::timestamp
        WHEN source_file LIKE '%2024%' OR source_file LIKE '%2025%' OR source_file LIKE '%2026%'
            THEN start_time::timestamp
        ELSE to_timestamp(start_time, 'MM/DD/YYYY HH24:MI')::timestamp
    END AS start_time,
    NULLIF(trim(start_station_name), 'NULL') AS start_station_name,
    NULLIF(end_station_id, 'NULL')::numeric::integer AS end_station_id,
    CASE
        WHEN source_file LIKE '%2017 Q1%' OR source_file LIKE '%2017 Q2%'
            THEN to_timestamp(end_time, 'DD/MM/YYYY HH24:MI')::timestamp
        WHEN source_file LIKE '%2017 Q4%'
            THEN to_timestamp(end_time, 'MM/DD/YY HH24:MI:SS')::timestamp
        WHEN source_file LIKE '%2024%' OR source_file LIKE '%2025%' OR source_file LIKE '%2026%'
            THEN end_time::timestamp
        ELSE to_timestamp(end_time, 'MM/DD/YYYY HH24:MI')::timestamp
    END AS end_time,
    NULLIF(trim(end_station_name), 'NULL') AS end_station_name,
    NULLIF(bike_id, 'NULL')::integer AS bike_id,
    CASE
        WHEN user_type = 'Member' OR user_type = 'Annual Member'
            THEN 'Annual Member'
        WHEN user_type = 'Casual' OR user_type = 'Casual Member'
            THEN 'Casual Member'
        ELSE user_type
        END AS user_type,
    bike_model
FROM raw.rides;