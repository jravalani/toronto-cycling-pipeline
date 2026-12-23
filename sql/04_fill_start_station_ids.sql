-- Fill in missing start_station_id values from the station name.
-- The 2017 files have no station ids. If a ride's start name matches a name in
-- staging.stations exactly, the ride gets that station's id.
-- Rides whose name has no exact match keep an empty id (about 161,000 rides).
-- Run after 02_create_staging.sql and 03_create_stations.sql.
-- Result when it was run: UPDATE 865414
UPDATE staging.rides AS r
SET start_station_id = s.station_id
FROM staging.stations AS s
WHERE r.start_station_name = s.station_name
  AND r.start_station_id IS NULL;