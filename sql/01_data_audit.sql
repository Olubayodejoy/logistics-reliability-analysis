-- Logistics Reliability & Operational Bottleneck Analysis
-- SQLite SQL; import pickup_jl.csv as raw_pickups with all fields TEXT.
-- In SQLite CLI: .mode csv followed by .import pickup_jl.csv raw_pickups
-- Run in a fresh database; do not alter the original CSV.

-- 1. Inspect structure and granularity.
PRAGMA table_info(raw_pickups);
SELECT * FROM raw_pickups LIMIT 5;
SELECT COUNT(*) AS records, COUNT(DISTINCT order_id) AS unique_orders,
       COUNT(DISTINCT courier_id) AS couriers, COUNT(DISTINCT region_id) AS regions,
       COUNT(DISTINCT city) AS cities, COUNT(DISTINCT ds) AS observed_days,
       MIN(CAST(ds AS INTEGER)) AS first_mmdd, MAX(CAST(ds AS INTEGER)) AS last_mmdd
FROM raw_pickups;

-- 2. Check exact duplicates and repeated keys separately.
SELECT (SELECT COUNT(*) FROM raw_pickups) - COUNT(*) AS exact_duplicate_rows
FROM (SELECT DISTINCT * FROM raw_pickups);
SELECT order_id, COUNT(*) AS occurrences FROM raw_pickups
GROUP BY order_id HAVING COUNT(*) > 1;

-- 3. Profile missing values (empty string and common null placeholders).
WITH fields AS (
 SELECT 'order_id' AS field, order_id AS v FROM raw_pickups UNION ALL
 SELECT 'region_id',region_id FROM raw_pickups UNION ALL
 SELECT 'city',city FROM raw_pickups UNION ALL
 SELECT 'courier_id',courier_id FROM raw_pickups UNION ALL
 SELECT 'accept_time',accept_time FROM raw_pickups UNION ALL
 SELECT 'time_window_start',time_window_start FROM raw_pickups UNION ALL
 SELECT 'time_window_end',time_window_end FROM raw_pickups UNION ALL
 SELECT 'aoi_id',aoi_id FROM raw_pickups UNION ALL
 SELECT 'aoi_type',aoi_type FROM raw_pickups UNION ALL
 SELECT 'pickup_time',pickup_time FROM raw_pickups UNION ALL
 SELECT 'pickup_gps_time',pickup_gps_time FROM raw_pickups UNION ALL
 SELECT 'accept_gps_time',accept_gps_time FROM raw_pickups UNION ALL
 SELECT 'ds',ds FROM raw_pickups UNION ALL
 SELECT 'x',x FROM raw_pickups UNION ALL
 SELECT 'y',y FROM raw_pickups UNION ALL
 SELECT 'pickup_gps_x',pickup_gps_x FROM raw_pickups UNION ALL
 SELECT 'pickup_gps_y',pickup_gps_y FROM raw_pickups UNION ALL
 SELECT 'accept_gps_x',accept_gps_x FROM raw_pickups UNION ALL
 SELECT 'accept_gps_y',accept_gps_y FROM raw_pickups
)
SELECT field, COUNT(*) AS records,
 SUM(CASE WHEN v IS NULL OR lower(trim(v)) IN ('','nan','null') THEN 1 ELSE 0 END) AS missing,
 ROUND(100.0*SUM(CASE WHEN v IS NULL OR lower(trim(v)) IN ('','nan','null') THEN 1 ELSE 0 END)/COUNT(*),2) AS missing_pct
FROM fields GROUP BY field ORDER BY field;

-- 4. Validate date parsing and chronological order. 2000 is a computational
-- anchor only; the source omits year. Never present it as the observation year.
SELECT SUM(datetime('2000-'||accept_time) IS NULL) AS malformed_accept,
 SUM(datetime('2000-'||time_window_start) IS NULL) AS malformed_window_start,
 SUM(datetime('2000-'||time_window_end) IS NULL) AS malformed_window_end,
 SUM(datetime('2000-'||pickup_time) IS NULL) AS malformed_pickup,
 SUM(pickup_time < accept_time) AS negative_execution_duration,
 SUM(time_window_end < time_window_start) AS reversed_window,
 SUM(CAST(replace(substr(pickup_time,1,5),'-','') AS INTEGER) <> CAST(ds AS INTEGER)) AS pickup_day_mismatch
FROM raw_pickups;
SELECT MIN(accept_time),MAX(accept_time),MIN(time_window_start),MAX(time_window_start),
 MIN(time_window_end),MAX(time_window_end),MIN(pickup_time),MAX(pickup_time)
FROM raw_pickups;

-- 5. Inspect time coverage and coordinate ranges; x/y are not longitude/latitude.
SELECT ds,COUNT(*) AS records FROM raw_pickups GROUP BY ds ORDER BY CAST(ds AS INTEGER);
SELECT region_id,COUNT(*) AS records FROM raw_pickups GROUP BY region_id ORDER BY records DESC;
SELECT MIN(CAST(x AS REAL)),MAX(CAST(x AS REAL)),MIN(CAST(y AS REAL)),MAX(CAST(y AS REAL)) FROM raw_pickups;

-- 6. Preliminary sanity check (not final business analysis).
-- Both exact boundaries are considered within window.
SELECT COUNT(*) AS records,SUM(pickup_time < time_window_start) AS early,
 SUM(pickup_time BETWEEN time_window_start AND time_window_end) AS within_window,
 SUM(pickup_time > time_window_end) AS late FROM raw_pickups;
