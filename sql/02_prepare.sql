-- SQLite 3.38+; run after importing raw_pickups and reviewing 01_data_audit.sql.
-- The source lacks year. 2000 is only a computational anchor, not observation year.
DROP VIEW IF EXISTS enriched_pickups;
DROP TABLE IF EXISTS courier_day;
DROP TABLE IF EXISTS pickups;
CREATE TABLE pickups AS
WITH typed AS (
 SELECT trim(order_id) AS order_id, CAST(region_id AS INTEGER) AS region_id,
 trim(city) AS city, CAST(courier_id AS INTEGER) AS courier_id,
 CAST(aoi_id AS INTEGER) AS aoi_id, CAST(aoi_type AS INTEGER) AS aoi_type,
 datetime('2000-'||accept_time) AS accepted_at,
 datetime('2000-'||time_window_start) AS window_start,
 datetime('2000-'||time_window_end) AS window_end,
 datetime('2000-'||pickup_time) AS picked_at,
 CASE WHEN trim(pickup_gps_time)<>'' THEN datetime('2000-'||pickup_gps_time) END AS pickup_gps_at,
 CASE WHEN trim(accept_gps_time)<>'' THEN datetime('2000-'||accept_gps_time) END AS accept_gps_at
 FROM raw_pickups
), durations AS (
 SELECT *, substr(picked_at,6,5) AS pickup_day, substr(picked_at,6,2) AS pickup_month,
 CAST(strftime('%H',window_start) AS INTEGER) AS window_hour,
 (unixepoch(picked_at)-unixepoch(accepted_at))/60.0 AS execution_min,
 (unixepoch(window_end)-unixepoch(window_start))/60.0 AS window_min,
 (unixepoch(window_start)-unixepoch(accepted_at))/60.0 AS acceptance_slack_min,
 MAX(0,(unixepoch(window_start)-unixepoch(picked_at))/60.0) AS early_min,
 MAX(0,(unixepoch(picked_at)-unixepoch(window_end))/60.0) AS late_min
 FROM typed
)
SELECT *, CASE WHEN picked_at<window_start THEN 'Early'
 WHEN picked_at>window_end THEN 'Late' ELSE 'Within window' END AS status,
 CASE WHEN window_hour<12 THEN 'Before 12:00' WHEN window_hour<15 THEN '12:00–14:59'
 WHEN window_hour<18 THEN '15:00–17:59' ELSE '18:00–23:59' END AS window_band,
 CASE WHEN accepted_at<window_start THEN 'Before window' WHEN accepted_at>window_end THEN 'After window' ELSE 'During window' END AS acceptance_band
FROM durations;
CREATE UNIQUE INDEX pickups_order_idx ON pickups(order_id);
CREATE INDEX pickups_courier_day_idx ON pickups(courier_id,pickup_day);
CREATE INDEX pickups_region_month_idx ON pickups(region_id,pickup_month);

-- Each courier-day is one aggregate of all recorded completed orders, not an estimate of demand.
CREATE TABLE courier_day AS
SELECT courier_id,pickup_day,COUNT(*) AS completed_pickups
FROM pickups GROUP BY courier_id,pickup_day;
CREATE UNIQUE INDEX courier_day_idx ON courier_day(courier_id,pickup_day);
CREATE VIEW enriched_pickups AS
SELECT p.*,d.completed_pickups,
 CASE WHEN d.completed_pickups<=5 THEN '01–05' WHEN d.completed_pickups<=15 THEN '06–15'
 WHEN d.completed_pickups<=30 THEN '16–30' ELSE '31+' END AS workload_band
FROM pickups p JOIN courier_day d USING(courier_id,pickup_day);
