-- FoodSafety Insights SQL queries
-- Run schema.sql first, then load data using the notebook.

-- Q01: Worst initial inspections
SELECT i.inspection_id, e.name AS establishment, e.borough, i.score, i.grade
FROM inspections AS i
INNER JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
ORDER BY i.score DESC, e.name
LIMIT 5;

-- Q02: Available grade values by visit type
SELECT DISTINCT inspection_type, grade AS grade_code
FROM inspections
ORDER BY inspection_type, grade_code;

-- Q03: Initial visits by borough
SELECT e.borough AS borough_name, COUNT(*) AS initial_visits
FROM inspections AS i
JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
GROUP BY e.borough
ORDER BY initial_visits DESC;

-- Q04: Cuisine groups with at least two initial visits
SELECT e.cuisine, COUNT(*) AS visit_count,
       ROUND(AVG(i.score), 1) AS mean_score
FROM inspections AS i
JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
GROUP BY e.cuisine
HAVING COUNT(*) >= 2
ORDER BY mean_score DESC;

-- Q05: Score-band breakdown by borough
SELECT e.borough,
       SUM(CASE WHEN i.score BETWEEN 0 AND 13 THEN 1 ELSE 0 END) AS a_band,
       SUM(CASE WHEN i.score BETWEEN 14 AND 27 THEN 1 ELSE 0 END) AS b_band,
       SUM(CASE WHEN i.score >= 28 THEN 1 ELSE 0 END) AS c_band
FROM inspections AS i
JOIN establishments AS e ON e.est_id = i.est_id
WHERE i.inspection_type = 'Initial'
GROUP BY e.borough
ORDER BY e.borough;

-- Q06: Initial inspection seasonality
SELECT inspection_month AS month_number, COUNT(*) AS visits,
       ROUND(AVG(score), 1) AS mean_score
FROM inspections
WHERE inspection_type = 'Initial'
GROUP BY inspection_month
ORDER BY inspection_month;

-- Q07: Critical and non-critical citations by category
SELECT c.category,
       SUM(CASE WHEN c.is_critical = 1 THEN 1 ELSE 0 END) AS critical_citations,
       SUM(CASE WHEN c.is_critical = 0 THEN 1 ELSE 0 END) AS noncritical_citations,
       COUNT(*) AS total_citations
FROM violations AS v
JOIN violation_codes AS c ON c.violation_code = v.violation_code
GROUP BY c.category
ORDER BY total_citations DESC;

-- Q08: Detailed violation records (four-table INNER JOIN)
SELECT i.inspection_id, e.name AS establishment, c.description AS violation,
       c.category, c.is_critical, c.points
FROM inspections AS i
INNER JOIN establishments AS e ON e.est_id = i.est_id
INNER JOIN violations AS v ON v.inspection_id = i.inspection_id
INNER JOIN violation_codes AS c ON c.violation_code = v.violation_code
ORDER BY i.inspection_id
LIMIT 8;

-- Q09: Establishments never inspected (LEFT anti-join)
SELECT e.est_id, e.name, e.borough
FROM establishments AS e
LEFT JOIN inspections AS i ON i.est_id = e.est_id
WHERE i.inspection_id IS NULL
ORDER BY e.est_id;

-- Q10: No initial inspection in 2025 (RIGHT JOIN equivalent)
SELECT e.est_id, e.name, e.borough
FROM inspections AS i
RIGHT JOIN establishments AS e
  ON i.est_id = e.est_id
 AND i.inspection_year = 2025
 AND i.inspection_type = 'Initial'
WHERE i.inspection_id IS NULL
ORDER BY e.est_id;

-- Q11: Join fan-out and its correction
SELECT e.borough,
       COUNT(*) AS joined_rows_inflated,
       COUNT(DISTINCT i.inspection_id) AS actual_inspections
FROM establishments AS e
JOIN inspections AS i ON i.est_id = e.est_id
JOIN violations AS v ON v.inspection_id = i.inspection_id
GROUP BY e.borough
ORDER BY e.borough;

-- Q12: Repeat offenders by borough (two chained CTEs)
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

-- Q13: Named repeat-offender watch list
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

-- Q14: Worst establishments within each borough (ROW_NUMBER)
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

-- Q15: RANK and DENSE_RANK tie behaviour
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

-- Q16: NTILE quartiles of establishment mean scores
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

-- Q17: Running total of initial inspections by month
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

-- Q18: Score change from previous inspection (LAG)
SELECT est_id, inspection_id, inspection_date, inspection_type, score,
       LAG(score) OVER (
           PARTITION BY est_id ORDER BY inspection_date, inspection_id
       ) AS previous_score,
       score - LAG(score) OVER (
           PARTITION BY est_id ORDER BY inspection_date, inspection_id
       ) AS change_from_previous
FROM inspections
ORDER BY est_id, inspection_date;

-- Q19: Inspector priority list (transparent rule)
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

-- Q20: Initial inspection summary for cross-check
SELECT COUNT(*) AS initial_visits,
       ROUND(AVG(score),2) AS mean_initial_score,
       SUM(CASE WHEN score >= 28 THEN 1 ELSE 0 END) AS c_level_visits
FROM inspections
WHERE inspection_type = 'Initial';

