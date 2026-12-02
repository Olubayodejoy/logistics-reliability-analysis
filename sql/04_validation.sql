DROP VIEW IF EXISTS validation;
CREATE VIEW validation AS
SELECT 'Raw versus prepared row difference' AS check_name,(SELECT COUNT(*) FROM raw_pickups)-(SELECT COUNT(*) FROM pickups) AS exceptions
UNION ALL SELECT 'Duplicate prepared order IDs',COUNT(*)-COUNT(DISTINCT order_id) FROM pickups
UNION ALL SELECT 'Missing core timestamp',COUNT(*) FROM pickups WHERE accepted_at IS NULL OR picked_at IS NULL OR window_start IS NULL OR window_end IS NULL
UNION ALL SELECT 'Negative duration or window',COUNT(*) FROM pickups WHERE execution_min<0 OR window_min<0
UNION ALL SELECT 'Status totals difference',orders-early-within_window-late FROM kpis
UNION ALL SELECT 'Monthly totals difference',(SELECT SUM(orders) FROM monthly)-(SELECT COUNT(*) FROM pickups)
UNION ALL SELECT 'Region totals difference',(SELECT SUM(orders) FROM regions)-(SELECT COUNT(*) FROM pickups)
UNION ALL SELECT 'Window band totals difference',(SELECT SUM(orders) FROM time_bands)-(SELECT COUNT(*) FROM pickups)
UNION ALL SELECT 'Workload join difference',(SELECT COUNT(*) FROM enriched_pickups)-(SELECT COUNT(*) FROM pickups)
UNION ALL SELECT 'Courier-day total difference',(SELECT SUM(completed_pickups) FROM courier_day)-(SELECT COUNT(*) FROM pickups)
UNION ALL SELECT 'Segment totals difference',(SELECT SUM(orders) FROM priorities)-(SELECT COUNT(*) FROM pickups)
UNION ALL SELECT 'Late status cross-check',(SELECT SUM(pickup_time>time_window_end) FROM raw_pickups)-(SELECT late FROM kpis)
UNION ALL SELECT 'Early status cross-check',(SELECT SUM(pickup_time<time_window_start) FROM raw_pickups)-(SELECT early FROM kpis)
UNION ALL SELECT 'Boundary classification errors',COUNT(*) FROM pickups WHERE (picked_at=window_start OR picked_at=window_end) AND status<>'Within window'
UNION ALL SELECT 'Inconsistent deviation minutes',COUNT(*) FROM pickups WHERE (status='Early' AND (early_min<=0 OR late_min<>0)) OR (status='Late' AND (late_min<=0 OR early_min<>0)) OR (status='Within window' AND (early_min<>0 OR late_min<>0));
SELECT check_name,exceptions,CASE WHEN exceptions=0 THEN 'Pass' ELSE 'Investigate' END AS result FROM validation;
