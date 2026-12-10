-- Step 1: create the raw schema (a folder inside the database for untouched data)
CREATE SCHEMA raw;

-- Step 2: create the raw table, every column as text, same order as the csv
CREATE TABLE raw.rides (
    trip_id text,
    trip_duration text,
    start_station_id text,
    start_time text,
    start_station_name text,
    end_station_id text,
    end_time text,
    end_station_name text,
    bike_id text,
    user_type text,
    bike_model text
);

-- Step 3: load the csv. The path is inside the container (see the volume in docker-compose.yml)
COPY raw.rides
FROM '/data/raw/bikeshare-ridership-2026.csv'
WITH (FORMAT csv, HEADER true);