-- trip 2302635 in the 2017 Q4 file has 'NULLNULL' as its end_time
-- set it to empty so the date conversion in staging doesn't fail
UPDATE raw.rides
SET end_time = NULL
WHERE trip_id = '2302635'
  AND end_time = 'NULLNULL';