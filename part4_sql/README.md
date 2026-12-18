# FoodSafety Insights — Part 4: SQL & Commissioner Briefing

## Project overview
A small, beginner-friendly SQL project for fictional Riverton. The dataset is **synthetic and generated for this demonstration**; no real restaurant or public-health claim is represented.

## Folder contents
- `schema.sql` — four-table schema, keys, checks and indexes.
- `queries.sql` — all 20 SQL queries.
- `part4_sql_notebook.ipynb` — loads CSVs, builds SQLite, runs all queries and cross-checks with Pandas.
- `foodsafety.db` — convenience database; the notebook recreates it.
- `data/` — four cleaned CSV tables.
- `requirements.txt` — Python dependency list.

## Install and run
1. Open the notebook in Google Colab or Jupyter.
2. Make this folder the working directory, keeping `data/`, `schema.sql` and `queries.sql` beside the notebook.
3. Install with `pip install -r requirements.txt` if Pandas is not installed.
4. Run all notebook cells from top to bottom.

Uses Python `sqlite3` and Pandas. Verified with SQLite **3.46.1**. No internet, API or paid service is used.

## Dataset preparation
Generated locally with a fixed seed (42): 12 establishments, 26 inspection visits, 6 violation-code definitions and 88 violation citations. Each inspection score is exactly the sum of its violation points. Grade bands are A = 0–13, B = 14–27 and C = 28+.

| Table | Rows |
|---|---:|
| violation_codes | 6 |
| establishments | 12 |
| inspections | 26 |
| violations | 88 |

The notebook derives integer inspection year and month from ISO dates. All foreign keys are valid; `PRAGMA foreign_key_check` returned `[]`. Score-to-violation reconciliation mismatches: **0**.

## Schema decisions
- Primary keys: `violation_code`, `est_id`, `inspection_id`, `violation_id`.
- Foreign keys: inspections → establishments; violations → inspections and violation codes.
- `CHECK` constraints validate critical flags, non-negative points and scores, outlet count, year, month and grade.
- Indexes are created on all foreign-key columns.
- This sample includes only known violation codes. In a real project, unknown codes should be mapped to a documented `UNKNOWN` lookup row or quarantined before loading.

## SQL queries, explanations and text outputs
All outputs below were produced by executing the SQL in SQLite 3.46.1. Query text matches `queries.sql`.

### Q01 — Worst initial inspections

**Explanation:** INNER JOIN is correct because each inspection must be paired with its registered establishment.

```sql
SELECT i.inspection_id, e.name AS establishment, e.borough, i.score, i.grade
FROM inspections AS i
INNER JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
ORDER BY i.score DESC, e.name
LIMIT 5;
```

**Text output**
```text
inspection_id | establishment | borough | score | grade
-------------------------------------------------------
I009 | Spice Corner | East | 34 | C
I019 | Urban Tacos | Central | 32 | C
I004 | Green Bowl | North | 31 | C
I014 | Lakeview Diner | South | 30 | C
I025 | Noodle House | North | 30 | C
```

### Q02 — Available grade values by visit type

**Explanation:** DISTINCT lists each visit-type and grade combination once.

```sql
SELECT DISTINCT inspection_type, grade AS grade_code
FROM inspections
ORDER BY inspection_type, grade_code;
```

**Text output**
```text
inspection_type | grade_code
----------------------------
Initial | A
Initial | B
Initial | C
Reinspection | A
Reinspection | B
```

### Q03 — Initial visits by borough

**Explanation:** Groups initial visits by borough so workload and risk can be compared.

```sql
SELECT e.borough AS borough_name, COUNT(*) AS initial_visits
FROM inspections AS i
JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
GROUP BY e.borough
ORDER BY initial_visits DESC;
```

**Text output**
```text
borough_name | initial_visits
-----------------------------
North | 6
South | 4
Central | 4
West | 3
East | 3
```

### Q04 — Cuisine groups with at least two initial visits

**Explanation:** HAVING filters grouped cuisine results; the minimum count avoids highlighting a single visit.

```sql
SELECT e.cuisine, COUNT(*) AS visit_count,
       ROUND(AVG(i.score), 1) AS mean_score
FROM inspections AS i
JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
GROUP BY e.cuisine
HAVING COUNT(*) >= 2
ORDER BY mean_score DESC;
```

**Text output**
```text
cuisine | visit_count | mean_score
----------------------------------
Restaurant | 9 | 27.6
Food Truck | 2 | 20.5
Cafe | 3 | 18.3
Bakery | 6 | 10.3
```

### Q05 — Score-band breakdown by borough

**Explanation:** Conditional aggregation counts A, B and C score bands in one grouped query.

```sql
SELECT e.borough,
       SUM(CASE WHEN i.score BETWEEN 0 AND 13 THEN 1 ELSE 0 END) AS a_band,
       SUM(CASE WHEN i.score BETWEEN 14 AND 27 THEN 1 ELSE 0 END) AS b_band,
       SUM(CASE WHEN i.score >= 28 THEN 1 ELSE 0 END) AS c_band
FROM inspections AS i
JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
GROUP BY e.borough
ORDER BY e.borough;
```

**Text output**
```text
borough | a_band | b_band | c_band
----------------------------------
Central | 2 | 1 | 1
East | 1 | 1 | 1
North | 1 | 2 | 3
South | 0 | 3 | 1
West | 2 | 0 | 1
```

### Q06 — Initial inspection seasonality

**Explanation:** Month is stored as an integer, avoiding engine-specific date functions.

```sql
SELECT inspection_month AS month_number, COUNT(*) AS visits,
       ROUND(AVG(score), 1) AS mean_score
FROM inspections
WHERE inspection_type = 'Initial'
GROUP BY inspection_month
ORDER BY inspection_month;
```

**Text output**
```text
month_number | visits | mean_score
----------------------------------
1 | 4 | 25.5
2 | 1 | 18.0
3 | 3 | 16.3
4 | 2 | 20.0
5 | 1 | 32.0
6 | 1 | 22.0
7 | 2 | 17.0
8 | 2 | 21.0
9 | 2 | 10.0
10 | 1 | 30.0
11 | 1 | 17.0
```

### Q07 — Critical and non-critical citations by category

**Explanation:** Counts citation rows by category and separates critical from non-critical citations.

```sql
SELECT c.category,
       SUM(CASE WHEN c.is_critical = 1 THEN 1 ELSE 0 END) AS critical_citations,
       SUM(CASE WHEN c.is_critical = 0 THEN 1 ELSE 0 END) AS noncritical_citations,
       COUNT(*) AS total_citations
FROM violations AS v
JOIN violation_codes AS c ON c.violation_code = v.violation_code
GROUP BY c.category
ORDER BY total_citations DESC;
```

**Text output**
```text
category | critical_citations | noncritical_citations | total_citations
-----------------------------------------------------------------------
Pest | 68 | 0 | 68
Hygiene | 5 | 0 | 5
Temperature | 4 | 0 | 4
Storage | 0 | 4 | 4
Other | 0 | 4 | 4
Cleaning | 0 | 3 | 3
```

### Q08 — Detailed violation records (four-table INNER JOIN)

**Explanation:** INNER JOINs are appropriate because each output row needs a valid inspection, establishment, violation and code.

```sql
SELECT i.inspection_id, e.name AS establishment, c.description AS violation,
       c.category, c.is_critical, c.points
FROM inspections AS i
INNER JOIN establishments AS e ON e.est_id = i.est_id
INNER JOIN violations AS v ON v.inspection_id = i.inspection_id
INNER JOIN violation_codes AS c ON c.violation_code = v.violation_code
ORDER BY i.inspection_id
LIMIT 8;
```

**Text output**
```text
inspection_id | establishment | violation | category | is_critical | points
---------------------------------------------------------------------------
I001 | Sunrise Cafe | Pest evidence | Pest | 1 | 6
I001 | Sunrise Cafe | Pest evidence | Pest | 1 | 6
I001 | Sunrise Cafe | Handwashing facilities | Hygiene | 1 | 4
I002 | Sunrise Cafe | Pest evidence | Pest | 1 | 6
I002 | Sunrise Cafe | Cleaning schedule | Cleaning | 0 | 2
I003 | Sunrise Cafe | Pest evidence | Pest | 1 | 6
I003 | Sunrise Cafe | Food temperature control | Temperature | 1 | 5
I004 | Green Bowl | Pest evidence | Pest | 1 | 6
```

### Q09 — Establishments never inspected (LEFT anti-join)

**Explanation:** LEFT JOIN keeps every establishment; NULL on the inspection side identifies those never inspected.

```sql
SELECT e.est_id, e.name, e.borough
FROM establishments AS e
LEFT JOIN inspections AS i ON i.est_id = e.est_id
WHERE i.inspection_id IS NULL
ORDER BY e.est_id;
```

**Text output**
```text
est_id | name | borough
-----------------------
```

### Q10 — No initial inspection in 2025 (RIGHT JOIN equivalent)

**Explanation:** RIGHT JOIN preserves all establishments while the year/type conditions stay in ON. SQLite 3.39+ supports RIGHT JOIN; on older SQLite use the swapped LEFT JOIN form shown below.

```sql
SELECT e.est_id, e.name, e.borough
FROM inspections AS i
RIGHT JOIN establishments AS e
  ON i.est_id = e.est_id
 AND i.inspection_year = 2025
 AND i.inspection_type = 'Initial'
WHERE i.inspection_id IS NULL
ORDER BY e.est_id;
```

**Text output**
```text
est_id | name | borough
-----------------------
```

### Q11 — Join fan-out and its correction

**Explanation:** Joining inspections to many violation rows multiplies inspection rows. COUNT(DISTINCT inspection_id) fixes the inspection count.

```sql
SELECT e.borough,
       COUNT(*) AS joined_rows_inflated,
       COUNT(DISTINCT i.inspection_id) AS actual_inspections
FROM establishments AS e
JOIN inspections AS i ON i.est_id = e.est_id
JOIN violations AS v ON v.inspection_id = i.inspection_id
GROUP BY e.borough
ORDER BY e.borough;
```

**Text output**
```text
borough | joined_rows_inflated | actual_inspections
---------------------------------------------------
Central | 15 | 5
East | 13 | 4
North | 30 | 8
South | 18 | 5
West | 12 | 4
```

### Q12 — Repeat offenders by borough (two chained CTEs)

**Explanation:** CTEs break the repeat-offender rule into readable steps: count poor visits, then retain establishments with at least two.

```sql
WITH poor_visits AS (
    SELECT est_id, COUNT(*) AS poor_initial_visits
    FROM inspections
    WHERE inspection_type = 'Initial' AND score >= 28
    GROUP BY est_id
),
repeat_list AS (
    SELECT est_id, poor_initial_visits
    FROM poor_visits
    WHERE poor_initial_visits >= 2
)
SELECT e.borough, COUNT(*) AS repeat_offender_count
FROM repeat_list AS r
JOIN establishments AS e ON e.est_id = r.est_id
GROUP BY e.borough
ORDER BY repeat_offender_count DESC, e.borough;
```

**Text output**
```text
borough | repeat_offender_count
-------------------------------
North | 1
```

### Q13 — Named repeat-offender watch list

**Explanation:** This CTE creates a practical watch list using the same transparent two-poor-visit rule.

```sql
WITH poor_visits AS (
    SELECT est_id, COUNT(*) AS poor_initial_visits
    FROM inspections
    WHERE inspection_type = 'Initial' AND score >= 28
    GROUP BY est_id
)
SELECT e.est_id, e.name, e.borough, p.poor_initial_visits
FROM poor_visits AS p
JOIN establishments AS e ON e.est_id = p.est_id
WHERE p.poor_initial_visits >= 2
ORDER BY p.poor_initial_visits DESC, e.name;
```

**Text output**
```text
est_id | name | borough | poor_initial_visits
---------------------------------------------
E002 | Green Bowl | North | 2
```

### Q14 — Worst establishments within each borough (ROW_NUMBER)

**Explanation:** At least two visits are required so one unusual inspection does not determine the list. The window result is filtered in the outer query because window functions are evaluated after WHERE.

```sql
WITH establishment_scores AS (
    SELECT e.est_id, e.name, e.borough, COUNT(*) AS visit_count,
           AVG(i.score) AS mean_score
    FROM establishments AS e
    JOIN inspections AS i ON i.est_id = e.est_id
    WHERE i.inspection_type = 'Initial'
    GROUP BY e.est_id, e.name, e.borough
    HAVING COUNT(*) >= 2
),
ranked AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY borough ORDER BY mean_score DESC, est_id
    ) AS borough_row
    FROM establishment_scores
)
SELECT borough, est_id, name, visit_count, ROUND(mean_score,1) AS mean_score, borough_row
FROM ranked
WHERE borough_row <= 3
ORDER BY borough, borough_row;
```

**Text output**
```text
borough | est_id | name | visit_count | mean_score | borough_row
----------------------------------------------------------------
Central | E009 | Urban Tacos | 2 | 24.5 | 1
Central | E010 | Sweet Spot | 2 | 7.5 | 2
East | E003 | Riverton Bakery | 2 | 11.0 | 1
North | E002 | Green Bowl | 2 | 30.0 | 1
North | E011 | Noodle House | 2 | 28.5 | 2
North | E001 | Sunrise Cafe | 2 | 13.5 | 3
South | E006 | Lakeview Diner | 2 | 24.0 | 1
West | E007 | Daily Bread | 2 | 12.5 | 1
```

### Q15 — RANK and DENSE_RANK tie behaviour

**Explanation:** RANK leaves gaps after ties; DENSE_RANK does not. Both give equal scores equal rank.

```sql
SELECT est_id, name, mean_score,
       RANK() OVER (ORDER BY mean_score DESC) AS score_rank,
       DENSE_RANK() OVER (ORDER BY mean_score DESC) AS dense_score_rank
FROM (
    SELECT e.est_id, e.name, AVG(i.score) AS mean_score
    FROM establishments AS e
    JOIN inspections AS i ON i.est_id = e.est_id
    WHERE i.inspection_type = 'Initial'
    GROUP BY e.est_id, e.name
) AS scores
ORDER BY mean_score DESC, name
LIMIT 8;
```

**Text output**
```text
est_id | name | mean_score | score_rank | dense_score_rank
----------------------------------------------------------
E004 | Spice Corner | 34.0 | 1 | 1
E002 | Green Bowl | 30.0 | 2 | 2
E011 | Noodle House | 28.5 | 3 | 3
E008 | Fresh Fork | 28.0 | 4 | 4
E009 | Urban Tacos | 24.5 | 5 | 5
E006 | Lakeview Diner | 24.0 | 6 | 6
E005 | Quick Bites | 22.0 | 7 | 7
E012 | Mobile Meals | 19.0 | 8 | 8
```

### Q16 — NTILE quartiles of establishment mean scores

**Explanation:** NTILE(4) divides establishments into four similarly sized groups by mean initial score.

```sql
SELECT est_id, name, ROUND(mean_score,1) AS mean_score,
       NTILE(4) OVER (ORDER BY mean_score DESC) AS risk_quartile
FROM (
    SELECT e.est_id, e.name, AVG(i.score) AS mean_score
    FROM establishments AS e
    JOIN inspections AS i ON i.est_id = e.est_id
    WHERE i.inspection_type = 'Initial'
    GROUP BY e.est_id, e.name
) AS scores
ORDER BY risk_quartile, mean_score DESC;
```

**Text output**
```text
est_id | name | mean_score | risk_quartile
------------------------------------------
E004 | Spice Corner | 34.0 | 1
E002 | Green Bowl | 30.0 | 1
E011 | Noodle House | 28.5 | 1
E008 | Fresh Fork | 28.0 | 2
E009 | Urban Tacos | 24.5 | 2
E006 | Lakeview Diner | 24.0 | 2
E005 | Quick Bites | 22.0 | 3
E012 | Mobile Meals | 19.0 | 3
E001 | Sunrise Cafe | 13.5 | 3
E007 | Daily Bread | 12.5 | 4
E003 | Riverton Bakery | 11.0 | 4
E010 | Sweet Spot | 7.5 | 4
```

### Q17 — Running total of initial inspections by month

**Explanation:** The explicit ROWS frame makes the cumulative total include all earlier month rows and the current row.

```sql
WITH monthly AS (
    SELECT inspection_year, inspection_month, COUNT(*) AS visit_count
    FROM inspections
    WHERE inspection_type = 'Initial'
    GROUP BY inspection_year, inspection_month
)
SELECT inspection_year, inspection_month, visit_count,
       SUM(visit_count) OVER (
           ORDER BY inspection_year, inspection_month
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_visits
FROM monthly
ORDER BY inspection_year, inspection_month;
```

**Text output**
```text
inspection_year | inspection_month | visit_count | running_visits
-----------------------------------------------------------------
2025 | 1 | 4 | 4
2025 | 2 | 1 | 5
2025 | 3 | 3 | 8
2025 | 4 | 2 | 10
2025 | 5 | 1 | 11
2025 | 6 | 1 | 12
2025 | 7 | 2 | 14
2025 | 8 | 2 | 16
2025 | 9 | 2 | 18
2025 | 10 | 1 | 19
2025 | 11 | 1 | 20
```

### Q18 — Score change from previous inspection (LAG)

**Explanation:** LAG compares each visit with the previous visit for the same establishment, not another business.

```sql
SELECT est_id, inspection_id, inspection_date, inspection_type, score,
       LAG(score) OVER (
           PARTITION BY est_id ORDER BY inspection_date, inspection_id
       ) AS previous_score,
       score - LAG(score) OVER (
           PARTITION BY est_id ORDER BY inspection_date, inspection_id
       ) AS change_from_previous
FROM inspections
ORDER BY est_id, inspection_date;
```

**Text output**
```text
est_id | inspection_id | inspection_date | inspection_type | score | previous_score | change_from_previous
----------------------------------------------------------------------------------------------------------
E001 | I001 | 2025-01-12 | Initial | 16 |  | 
E001 | I002 | 2025-02-10 | Reinspection | 8 | 16 | -8
E001 | I003 | 2025-09-15 | Initial | 11 | 8 | 3
E002 | I004 | 2025-01-18 | Initial | 31 |  | 
E002 | I005 | 2025-02-20 | Reinspection | 12 | 31 | -19
E002 | I006 | 2025-08-11 | Initial | 29 | 12 | 17
E003 | I007 | 2025-03-03 | Initial | 7 |  | 
E003 | I008 | 2025-07-21 | Initial | 15 | 7 | 8
E004 | I009 | 2025-04-14 | Initial | 34 |  | 
E004 | I010 | 2025-05-16 | Reinspection | 10 | 34 | -24
E005 | I011 | 2025-06-01 | Initial | 22 |  | 
E005 | I012 | 2025-07-09 | Reinspection | 9 | 22 | -13
E006 | I013 | 2025-02-02 | Initial | 18 |  | 
E006 | I014 | 2025-10-19 | Initial | 30 | 18 | 12
E007 | I015 | 2025-03-17 | Initial | 12 |  | 
E007 | I016 | 2025-08-24 | Initial | 13 | 12 | 1
E008 | I017 | 2025-01-25 | Initial | 28 |  | 
E008 | I018 | 2025-02-26 | Reinspection | 11 | 28 | -17
E009 | I019 | 2025-05-05 | Initial | 32 |  | 
E009 | I020 | 2025-06-08 | Reinspection | 14 | 32 | -18
E009 | I021 | 2025-11-11 | Initial | 17 | 14 | 3
E010 | I022 | 2025-04-02 | Initial | 6 |  | 
E010 | I023 | 2025-09-29 | Initial | 9 | 6 | 3
E011 | I024 | 2025-01-09 | Initial | 27 |  | 
E011 | I025 | 2025-03-10 | Initial | 30 | 27 | 3
E012 | I026 | 2025-07-04 | Initial | 19 |  | 
```

### Q19 — Inspector priority list (transparent rule)

**Explanation:** Priority score = mean of the latest two initial scores (or the only available initial score) plus 10 points if the establishment has ever been closed. The closure bonus is a policy judgement, not a validated prediction.

```sql
WITH initial_ranked AS (
    SELECT est_id, score, inspection_date,
           ROW_NUMBER() OVER (
               PARTITION BY est_id ORDER BY inspection_date DESC, inspection_id DESC
           ) AS visit_order
    FROM inspections
    WHERE inspection_type = 'Initial'
),
recent_two AS (
    SELECT est_id,
           AVG(CASE WHEN visit_order <= 2 THEN score END) AS recent_two_mean
    FROM initial_ranked
    WHERE visit_order <= 2
    GROUP BY est_id
),
closure_history AS (
    SELECT est_id,
           MAX(CASE WHEN action = 'Closed by DOH' THEN 1 ELSE 0 END) AS has_closure
    FROM inspections
    GROUP BY est_id
),
priority AS (
    SELECT e.est_id, e.name, e.borough, r.recent_two_mean,
           COALESCE(c.has_closure,0) AS has_closure,
           r.recent_two_mean + CASE WHEN COALESCE(c.has_closure,0) = 1 THEN 10 ELSE 0 END AS priority_score
    FROM recent_two AS r
    JOIN establishments AS e ON e.est_id = r.est_id
    LEFT JOIN closure_history AS c ON c.est_id = e.est_id
)
SELECT ROW_NUMBER() OVER (ORDER BY priority_score DESC, est_id) AS priority_rank,
       est_id, name, borough, ROUND(recent_two_mean,1) AS recent_mean,
       has_closure, ROUND(priority_score,1) AS priority_score
FROM priority
ORDER BY priority_rank
LIMIT 20;
```

**Text output**
```text
priority_rank | est_id | name | borough | recent_mean | has_closure | priority_score
------------------------------------------------------------------------------------
1 | E004 | Spice Corner | East | 34.0 | 1 | 44.0
2 | E002 | Green Bowl | North | 30.0 | 1 | 40.0
3 | E009 | Urban Tacos | Central | 24.5 | 1 | 34.5
4 | E011 | Noodle House | North | 28.5 | 0 | 28.5
5 | E008 | Fresh Fork | West | 28.0 | 0 | 28.0
6 | E006 | Lakeview Diner | South | 24.0 | 0 | 24.0
7 | E005 | Quick Bites | South | 22.0 | 0 | 22.0
8 | E012 | Mobile Meals | South | 19.0 | 0 | 19.0
9 | E001 | Sunrise Cafe | North | 13.5 | 0 | 13.5
10 | E007 | Daily Bread | West | 12.5 | 0 | 12.5
11 | E003 | Riverton Bakery | East | 11.0 | 0 | 11.0
12 | E010 | Sweet Spot | Central | 7.5 | 0 | 7.5
```

### Q20 — Initial inspection summary for cross-check

**Explanation:** These three values are independently recalculated in Python/Pandas in the notebook for a cross-check.

```sql
SELECT COUNT(*) AS initial_visits,
       ROUND(AVG(score),2) AS mean_initial_score,
       SUM(CASE WHEN score >= 28 THEN 1 ELSE 0 END) AS c_level_visits
FROM inspections
WHERE inspection_type = 'Initial';
```

**Text output**
```text
initial_visits | mean_initial_score | c_level_visits
----------------------------------------------------
20 | 20.3 | 7
```

## Inspector priority rule
Priority score = average of the latest two initial inspection scores (or the only available initial score) plus 10 points when an establishment has any recorded closure. Higher scores are listed first. This is a transparent triage rule, not a validated prediction. The closure bonus is a policy judgement, and establishments with fewer visits have less stable averages.

## SQL and Pandas cross-check
| Measure | SQL | Pandas |
|---|---:|---:|
| Initial visits | 20 | 20 |
| Mean initial score | 20.30 | 20.30 |
| C-level initial visits (score 28+) | 7 | 7 |

The notebook calculates these values separately with Pandas and uses an `assert` to confirm agreement.

## SQLite and MySQL dialect notes
| Construct | SQLite | MySQL |
|---|---|---|
| Dates | ISO text plus integer year/month | Same storage approach works |
| Percentages | Use `100.0 * numerator / denominator` to avoid integer division | Same expression |
| RIGHT JOIN | Supported in SQLite 3.39+; current runtime 3.46.1 | Supported in MySQL 8 |
| Foreign keys | Enable with `PRAGMA foreign_keys = ON` per connection | Use InnoDB |
| CTEs/windows | SQLite 3.25+ | MySQL 8+ |

For SQLite older than 3.39, Q10's RIGHT JOIN can be replaced with:
```sql
SELECT e.est_id, e.name, e.borough
FROM establishments AS e
LEFT JOIN inspections AS i
  ON i.est_id = e.est_id
 AND i.inspection_year = 2025
 AND i.inspection_type = 'Initial'
WHERE i.inspection_id IS NULL
ORDER BY e.est_id;
```
Verified: all 20 queries ran in SQLite 3.46.1; foreign-key check is clean; score reconciliation has 0 mismatches; SQL/Pandas cross-check passed. MySQL execution was not performed, so MySQL compatibility is not independently verified.

## Commissioner briefing (synthetic example only)
1. **Overall picture:** 26 visits were recorded for 12 fictional establishments. The average initial score is 20.30; higher scores mean more violation points.
2. **Where risk concentrates:** Use Q05 and Q14 to locate boroughs and establishments with higher scores. Small sample sizes mean these are follow-up leads, not a public ranking.
3. **Seasonality:** Q06 gives monthly visit counts and mean scores. The dataset covers only one year, so it cannot establish a dependable seasonal pattern.
4. **Possible warning signals:** Repeated poor initial scores and a past closure are transparent reasons to review a record. The score is mechanically built from violation points, so this is not an independent prediction.
5. **Recommended action:** Start with Q19's priority list, then have an inspector review the actual violations and history before deciding on a visit.
6. **Follow-up:** Q18 shows changes between visits for each establishment. Some closures have later reinspection records, but this small sample is not enough to estimate a city-wide follow-up rate.
7. **What we are not saying:** We are not claiming a borough, cuisine or business type is inherently unsafe. The sample is too small and synthetic for that conclusion.
8. **Limitation:** Only 12 establishments and one year of inspections are included. This demonstrates SQL techniques, not real-world public-health conditions.

## AI assistance and academic integrity
AI assistance was used to generate the synthetic sample and help assemble the SQL, notebook and README. Review and rerun the work, and make sure you can explain every query and design choice. Disclose AI assistance according to your course rules.

**Scope:** This deliverable completes Part 4 only. Create the public GitHub repository and push the folder yourself. The required Git branch/merge history must be created in Git and cannot be generated by this zip.
