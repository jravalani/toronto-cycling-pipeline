-- One row per station id, built from the START columns only.
-- In the source files the end station name is often a copy of the start name,
-- so it can't be used to name stations. For each id, the name used by the most
-- rides wins (ties go to the alphabetically first name).
-- Result: 1,195 stations.
DROP TABLE IF EXISTS staging.stations;

CREATE TABLE staging.stations AS
SELECT start_station_id AS station_id,
       start_station_name AS station_name
FROM (
    SELECT start_station_id,
           start_station_name,
           COUNT(*) AS rides,
           ROW_NUMBER() OVER (
            PARTITION BY start_station_id
            ORDER BY COUNT(*) DESC, start_station_name
           ) AS rn
    FROM staging.rides
    WHERE start_station_id IS NOT NULL AND start_station_name IS NOT NULL
    GROUP BY 1, 2
) AS ranked
WHERE rn = 1;
