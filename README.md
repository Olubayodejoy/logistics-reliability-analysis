# Logistics Reliability & Operational Bottleneck Analysis

**Olubayode Joy | SQL (SQLite) | Logistics and Operations Analytics**

## Business problem

Where should a parcel logistics operations team investigate recurring pickup-window deviations, and how do reliability patterns vary by region, requested time window and observed courier workload?

This independent portfolio case study uses 261,801 completed pickups from Jilin, China. The analysis distinguishes early pickups from late ones and uses monthly matched benchmarks to prioritize review. It is a descriptive study of pickup operations, not a prediction model or evidence of causal relationships.

## Key findings

- 70.83% of recorded pickups occurred inside their scheduled window; 28.97% were early and 0.20% were late.
- Early pickup was the dominant deviation. Median earliness was 32 minutes; median lateness was 63 minutes, among affected orders only.
- Regions 74 and 131 recorded 229 of 514 late pickups (44.55%). Their morning segments exceeded the matching city-month late benchmark in all six months, with at least three late orders per month.
- The 15:00–17:59 requested start band had 38.30% early pickups (22,728 of 59,345).
- Higher observed completed workload was not consistently associated with higher late rates. The 1–5 band had 0.89% late pickups, versus 0.26% in the 31+ band. These are order-weighted comparisons, not evidence that workload changes cause timing outcomes.
- Base screening identified four region/time segments for late review and eleven for early review. Threshold sensitivity is reported separately.

## Dataset

- [LaDe-P, Cainiao AI](https://huggingface.co/datasets/Cainiao-AI/LaDe-P), Apache 2.0.
- [CSV mirror](https://huggingface.co/datasets/Anonymous-LaEx/Anonymous-LaDe/tree/main/pickup): `pickup_jl.csv` (Jilin). Coordinates in this mirror are transformed x/y values. The source does not provide an observation year.
- 19 fields, 665 couriers, 15 regions, 184 distinct pickup dates, May–October.
- SHA-256: `9aa232dcbd13a85650a0ea0c2a024f6c08c4c518dd8407ae51676da31ca44179`.

Download the source separately; the raw file is not redistributed in this repository. The source has previously been used in logistics research. The distinctive contribution here is the practical SQL-led review framework, with matched monthly benchmarks and sensitivity checks.

## Workflow

1. Define business questions and inspect source schema.
2. Import original values into a raw staging table, profile missingness, duplicates and timestamps.
3. Prepare typed timestamps and order-level operational measures, preserve all valid records.
4. Analyze service reliability, severity, volume, timing and workload.
5. Identify persistent region/window exceptions against matching city benchmarks and test alternative screens.
6. Reconcile row counts, status categories, joins and time boundaries; all 15 checks passed.
7. Present results and business recommendations in a single Excel workbook and two Word documents.

## Reproduce using SQLite

Install SQLite command-line tools (version 3.38 or newer, for `unixepoch`). Place the downloaded `pickup_jl.csv` and SQL scripts in the same directory. In a new database, use:

```text
sqlite3 logistics.db
.mode csv
.import pickup_jl.csv raw_pickups
.headers on
.mode column
.read 01_data_audit.sql
.read 02_prepare.sql
.read 03_analysis.sql
.read 04_validation.sql
.read 05_results.sql
```

The `.import` command creates the all-text raw table from the CSV header when the table does not already exist. Use a fresh database for a new import to prevent duplicate loading. The year 2000 in the prepared timestamps is a computational anchor only. SQL views produce the tables; the Excel workbook is a static export of those results, not a second analytical model.

## Repository contents

| File | Purpose |
|---|---|
| `01_data_audit.sql` | Raw schema and data quality profiling |
| `02_prepare.sql` | Typed pickup table, derived durations, workload aggregation |
| `03_analysis.sql` | SQL business analysis and sensitivity views |
| `04_validation.sql` | Reconciliation and integrity tests |
| `05_results.sql` | Queries for the consolidated workbook |
| `Logistics_Analysis_Results.xlsx` | SQL outputs in separate worksheet tabs |
| `Technical_Project_Documentation.docx` | Source, methodology, data dictionary, query logic and limitations |
| `Business_Analysis_Report.docx` | Findings, priorities and recommendations |

## Recommendations

Investigate recurring late exceptions in regions 74 and 131 first, then review early pickup scheduling in the afternoon and persistent regions. Validate consent, task assignment, actual demand, staffing and route data before implementing changes. Monitor counts, rates and deviation severity together. Avoid ranking individual couriers without operational context.

## Limitations

Only recorded completed pickups are available. No canceled tasks, inventory, supply costs, customer satisfaction, or staffing capacity are included. The date year is absent and GPS fields are incomplete. Early pickups may be accepted by customers; they are timing deviations, not necessarily service failures. The review thresholds are analytical screening rules, not contractual targets or forecasts.
