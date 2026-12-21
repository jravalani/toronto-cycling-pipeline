-- Step 1: create the raw schema (a folder inside the database for untouched data)
CREATE SCHEMA raw;

-- Step 2: create the raw table, every column as text
-- the columns are in the order of the 2026 files; source_year says which year each row came from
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
    bike_model text,
    source_year text,
    source_file text
);

-- Step 3: a record of which files load.py has already loaded
CREATE TABLE raw.loaded_files (
    file_path text PRIMARY KEY,
    loaded_at timestamp DEFAULT now()
);

-- the data itself is loaded by load.py, which reads every csv in data/raw