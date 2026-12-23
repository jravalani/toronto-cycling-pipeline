-- Set the station names in staging.rides from the station id.
-- The id is the reliable part: in the source files the end station name is
-- often a copy of the start name, and one station can be spelled several ways.
-- Each ride gets the name that staging.stations has for its id.
-- Rides whose id is empty, or has no row in staging.stations (11,947 rides
-- for the end id), keep the name they have.
-- Run after 04_fill_start_station_ids.sql.
-- IS DISTINCT FROM skips rows whose name is already correct, so fewer rows
-- are rewritten.

-- Start names
UPDATE staging.rides AS r
SET start_station_name = s.station_name
FROM staging.stations AS s
WHERE r.start_station_id = s.station_id
  AND r.start_station_name IS DISTINCT FROM s.station_name;

-- End names
UPDATE staging.rides AS r
SET end_station_name = s.station_name
FROM staging.stations AS s
WHERE r.end_station_id = s.station_id
  AND r.end_station_name IS DISTINCT FROM s.station_name;
