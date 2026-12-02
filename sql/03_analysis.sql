-- SQL result views. Each output has its own worksheet in the single Excel workbook.
DROP VIEW IF EXISTS kpis;
CREATE VIEW kpis AS SELECT COUNT(*) AS orders,COUNT(DISTINCT courier_id) AS couriers,
 COUNT(DISTINCT region_id) AS regions,COUNT(DISTINCT pickup_day) AS days,
 SUM(status='Early') AS early,SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate,
 ROUND(AVG(execution_min),2) AS avg_execution_min,
 ROUND(AVG(CASE WHEN status='Early' THEN early_min END),2) AS avg_early_min,
 ROUND(AVG(CASE WHEN status='Late' THEN late_min END),2) AS avg_late_min FROM pickups;

DROP VIEW IF EXISTS monthly;
CREATE VIEW monthly AS SELECT pickup_month AS month,COUNT(*) AS orders,COUNT(DISTINCT pickup_day) AS days,
 SUM(status='Early') AS early,SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate,
 ROUND(AVG(execution_min),2) AS avg_execution_min FROM pickups GROUP BY pickup_month;

DROP VIEW IF EXISTS regions;
CREATE VIEW regions AS SELECT region_id,COUNT(*) AS orders,COUNT(DISTINCT courier_id) AS couriers,
 SUM(status='Early') AS early,SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate,
 ROUND(AVG(CASE WHEN status='Late' THEN late_min END),2) AS avg_late_min FROM pickups GROUP BY region_id;

DROP VIEW IF EXISTS time_bands;
CREATE VIEW time_bands AS SELECT window_band,COUNT(*) AS orders,
 SUM(status='Early') AS early,SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate,
 ROUND(AVG(execution_min),2) AS avg_execution_min FROM pickups GROUP BY window_band;

DROP VIEW IF EXISTS workload;
CREATE VIEW workload AS SELECT workload_band,COUNT(*) AS orders,
 COUNT(DISTINCT courier_id||':'||pickup_day) AS courier_days,
 ROUND(AVG(completed_pickups),2) AS order_weighted_day_load,
 SUM(status='Early') AS early,SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate,
 ROUND(AVG(execution_min),2) AS avg_execution_min FROM enriched_pickups GROUP BY workload_band;

DROP VIEW IF EXISTS workload_by_month;
CREATE VIEW workload_by_month AS SELECT pickup_month AS month,workload_band,COUNT(*) AS orders,
 SUM(status='Early') AS early,SUM(status='Late') AS late,AVG(status='Early') AS early_rate,
 AVG(status='Late') AS late_rate FROM enriched_pickups GROUP BY pickup_month,workload_band;

DROP VIEW IF EXISTS acceptance_timing;
CREATE VIEW acceptance_timing AS SELECT acceptance_band,COUNT(*) AS orders,SUM(status='Early') AS early,
 SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate,
 ROUND(AVG(execution_min),2) AS avg_execution_min FROM pickups GROUP BY acceptance_band;

DROP VIEW IF EXISTS severity;
CREATE VIEW severity AS WITH deviations AS (
 SELECT status,CASE WHEN status='Early' THEN early_min ELSE late_min END AS minutes
 FROM pickups WHERE status IN ('Early','Late')
), ranked AS (
 SELECT *,ROW_NUMBER() OVER(PARTITION BY status ORDER BY minutes) AS rn,
 COUNT(*) OVER(PARTITION BY status) AS n FROM deviations)
SELECT status,COUNT(*) AS orders,ROUND(AVG(minutes),2) AS avg_min,
 ROUND(AVG(CASE WHEN rn IN ((n+1)/2,(n+2)/2) THEN minutes END),2) AS median_min,
 MIN(CASE WHEN rn>=0.9*n THEN minutes END) AS p90_min,
 MAX(minutes) AS max_min,SUM(minutes>=30) AS at_least_30min,SUM(minutes>=60) AS at_least_60min
FROM ranked GROUP BY status;

-- Compare each region/window-band's month against the same city/window-band/month.
-- Small cells are kept for visibility but cannot qualify as persistent evidence.
DROP VIEW IF EXISTS segment_month;
CREATE VIEW segment_month AS WITH city AS (
 SELECT pickup_month,window_band,AVG(status='Early') AS city_early_rate,AVG(status='Late') AS city_late_rate
 FROM pickups GROUP BY pickup_month,window_band
), segments AS (
 SELECT region_id,pickup_month,window_band,COUNT(*) AS orders,SUM(status='Early') AS early,
 SUM(status='Late') AS late,AVG(status='Early') AS early_rate,AVG(status='Late') AS late_rate,
 SUM(early_min) AS total_early_min,SUM(late_min) AS total_late_min
 FROM pickups GROUP BY region_id,pickup_month,window_band
)
SELECT s.*,c.city_early_rate,c.city_late_rate FROM segments s JOIN city c USING(pickup_month,window_band);

-- Transparent screening criteria, not a predictive model or an SLA:
-- at least 200 orders in a segment-month; early rate > same-period benchmark by 5 pp;
-- late rate > benchmark, at least 3 late orders in that month;
-- recurring = at least 3 eligible months above benchmark; counts break ties.
DROP VIEW IF EXISTS priorities;
CREATE VIEW priorities AS WITH rollup AS (
 SELECT region_id,window_band,SUM(orders) AS orders,SUM(early) AS early,SUM(late) AS late,
 SUM(early)*1.0/SUM(orders) AS early_rate,SUM(late)*1.0/SUM(orders) AS late_rate,
 ROUND(SUM(total_early_min)/60,2) AS early_hours,ROUND(SUM(total_late_min)/60,2) AS late_hours,
 SUM(orders>=200) AS eligible_months,
 SUM(orders>=200 AND early_rate>city_early_rate+0.05) AS recurring_early_months,
 SUM(orders>=200 AND late>=3 AND late_rate>city_late_rate) AS recurring_late_months
 FROM segment_month GROUP BY region_id,window_band
)
SELECT *,CASE WHEN recurring_late_months>=3 THEN 'Review late pickups'
 WHEN recurring_early_months>=3 THEN 'Review early pickups' WHEN eligible_months<3 THEN 'Limited evidence'
 ELSE 'Monitor' END AS review_action FROM rollup;

DROP VIEW IF EXISTS sensitivity;
CREATE VIEW sensitivity AS WITH settings(min_orders,min_months,early_gap) AS (
 VALUES (100,3,0.05),(200,3,0.05),(500,3,0.05),(200,2,0.05),(200,4,0.05),(200,3,0.10)
), flags AS (
 SELECT min_orders,min_months,early_gap,region_id,window_band,
 SUM(orders>=min_orders AND early_rate>city_early_rate+early_gap) AS early_months,
 SUM(orders>=min_orders AND late>=3 AND late_rate>city_late_rate) AS late_months
 FROM segment_month CROSS JOIN settings GROUP BY min_orders,min_months,early_gap,region_id,window_band
)
SELECT min_orders,min_months,early_gap,COUNT(*) AS segment_count,
 SUM(early_months>=min_months) AS recurrent_early_segments,
 SUM(late_months>=min_months) AS recurrent_late_segments FROM flags GROUP BY min_orders,min_months,early_gap;

DROP VIEW IF EXISTS execution_distribution;
CREATE VIEW execution_distribution AS WITH ranked AS (
 SELECT execution_min,ROW_NUMBER() OVER(ORDER BY execution_min) AS rn,COUNT(*) OVER() AS n FROM pickups
)
SELECT COUNT(*) AS orders,MIN(execution_min) AS min_min,ROUND(AVG(execution_min),2) AS mean_min,
 AVG(CASE WHEN rn IN ((n+1)/2,(n+2)/2) THEN execution_min END) AS median_min,
 MIN(CASE WHEN rn>=0.9*n THEN execution_min END) AS p90_min,MAX(execution_min) AS max_min
FROM ranked;

DROP VIEW IF EXISTS daily;
CREATE VIEW daily AS SELECT pickup_day,COUNT(*) AS orders,COUNT(DISTINCT courier_id) AS couriers,
 SUM(status='Early') AS early,SUM(status='Within window') AS within_window,SUM(status='Late') AS late,
 AVG(status='Early') AS early_rate,AVG(status='Within window') AS within_rate,AVG(status='Late') AS late_rate
FROM pickups GROUP BY pickup_day;
