-- Step 1: create the staging schema (first cleaned layer, built from raw)
CREATE SCHEMA staging;

-- Step 2: build staging.rides from raw.rides with proper types
-- raw.rides is only read, never changed
-- end_station_id is stored in the file as text like '7037.0', so it goes
-- text -> numeric -> integer (checked first: no value had a real decimal part)
CREATE TABLE staging.rides AS
SELECT
    trip_id::integer AS trip_id,
    trip_duration::integer AS trip_duration_seconds,
    start_station_id::integer AS start_station_id,
    start_time::timestamp AS start_time,
    start_station_name,
    end_station_id::numeric::integer AS end_station_id,
    end_time::timestamp AS end_time,
    end_station_name,
    bike_id::integer AS bike_id,
    user_type,
    bike_model
FROM raw.rides;