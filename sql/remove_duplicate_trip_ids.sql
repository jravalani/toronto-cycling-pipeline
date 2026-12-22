-- 13 trip_ids in the 2021 files (Feb, Mar, Apr, Jun) appear twice, in the same file:
-- one complete row, and one copy where end_station_id and end_station_name
-- hold the text 'NULL' (the word, not a real empty value).
-- Delete the incomplete copy of each pair. Expected result: DELETE 13.
DELETE FROM raw.rides
WHERE end_station_id = 'NULL'
  AND trip_id IN ('10756846', '10954749', '12281090', '11004236', '10991914',
                  '11233036', '10993058', '10909571', '11224466', '12272296',
                  '12273983', '11180718', '10947892');
