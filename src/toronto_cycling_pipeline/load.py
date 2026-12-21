import os
import glob
import re
import pandas as pd
import psycopg
from dotenv import load_dotenv

# read the .env file so its settings can be used
load_dotenv()

# a phone book: header of a file -> the columns to fill in raw.rides
column_lists = {
    "Trip Id | Trip  Duration | Start Station Id | Start Time | Start Station Name | End Station Id | End Time | End Station Name | Bike Id | User Type":
        "trip_id, trip_duration, start_station_id, start_time, start_station_name, end_station_id, end_time, end_station_name, bike_id, user_type",

    "Trip_Id | Trip_Duration | Start_Station_Id | Start_Time | Start_Station_Name | End_Station_Id | End_Time | End_Station_Name | Bike_Id | User_Type | Bike_Model":
        "trip_id, trip_duration, start_station_id, start_time, start_station_name, end_station_id, end_time, end_station_name, bike_id, user_type, bike_model",

    "trip_id | trip_start_time | trip_stop_time | trip_duration_seconds | from_station_id | from_station_name | to_station_id | to_station_name | user_type":
        "trip_id, start_time, end_time, trip_duration, start_station_id, start_station_name, end_station_id, end_station_name, user_type",

    "trip_id | trip_start_time | trip_stop_time | trip_duration_seconds | from_station_name | to_station_name | user_type":
        "trip_id, start_time, end_time, trip_duration, start_station_name, end_station_name, user_type",

    "trip_id | trip_duration_seconds | from_station_id | trip_start_time | from_station_name | trip_stop_time | to_station_id | to_station_name | user_type":
        "trip_id, trip_duration, start_station_id, start_time, start_station_name, end_time, end_station_id, end_station_name, user_type",
}

# connect to the database, using the settings from .env
connection = psycopg.connect(
    host="127.0.0.1",
    port=5432,
    dbname=os.environ["POSTGRES_DB"],
    user=os.environ["POSTGRES_USER"],
    password=os.environ["POSTGRES_PASSWORD"],
)

# every csv under data/raw, including subfolders
paths = sorted(glob.glob("data/raw/**/*.csv", recursive=True))

for path in paths:
    # use the repaired copy in place of the broken original
    if path == "data/raw/2020-10.csv":
        path = "data/fixed/2020-10.csv"

    # skip the file if it is already recorded as loaded
    record = connection.execute(f"SELECT 1 FROM raw.loaded_files WHERE file_path = '{path}'").fetchone()
    if record:
        print(f"skipped {path}")
        continue

    # most files are UTF-8; if reading one as UTF-8 fails, it is Windows-1252
    try:
        open(path, encoding="utf-8").read()
        encoding = "UTF8"
    except UnicodeDecodeError:
        encoding = "WIN1252"

    # the header of this file as one line of text
    header = " | ".join(pd.read_csv(path, nrows=0).columns)

    # the note for this layout, the year, and the path as the container sees it
    columns = column_lists[header]
    year = re.search(r"20\d\d", path).group()
    container_path = f"/{path}"

    try:
        # stamp the year, then load the file
        connection.execute(f"ALTER TABLE raw.rides ALTER COLUMN source_year SET DEFAULT '{year}'")
        connection.execute(f"ALTER TABLE raw.rides ALTER COLUMN source_file SET DEFAULT '{path}'")
        connection.execute(f"COPY raw.rides ({columns}) FROM '{container_path}' WITH (FORMAT csv, HEADER true, ENCODING '{encoding}')")

        # record the file, saved together with its rows
        connection.execute(f"INSERT INTO raw.loaded_files (file_path) VALUES ('{path}')")
        connection.commit()
        print(f"loaded {path}")

    except Exception as error:
        # undo this file and carry on with the next one
        connection.rollback()
        print(f"FAILED {path} {error}")