-- Run these SELECT statements to reproduce the workbook worksheets.
SELECT * FROM kpis;
SELECT * FROM monthly ORDER BY month;
SELECT * FROM regions ORDER BY late DESC,early DESC;
SELECT * FROM time_bands ORDER BY CASE window_band WHEN 'Before 12:00' THEN 0 ELSE 1 END,window_band;
SELECT * FROM workload ORDER BY workload_band;
SELECT * FROM workload_by_month ORDER BY month,workload_band;
SELECT * FROM acceptance_timing ORDER BY acceptance_band;
SELECT * FROM severity ORDER BY status;
SELECT * FROM execution_distribution;
SELECT * FROM priorities ORDER BY CASE review_action WHEN 'Review late pickups' THEN 1 WHEN 'Review early pickups' THEN 2 WHEN 'Monitor' THEN 3 ELSE 4 END, recurring_late_months DESC, recurring_early_months DESC,late DESC,early DESC,region_id,window_band;
SELECT * FROM segment_month ORDER BY region_id,window_band,pickup_month;
SELECT * FROM sensitivity ORDER BY min_orders,min_months,early_gap;
SELECT * FROM daily ORDER BY pickup_day;
SELECT check_name,exceptions,CASE WHEN exceptions=0 THEN 'Pass' ELSE 'Investigate' END AS result FROM validation;
