-- FoodSafety Insights: SQLite-compatible relational schema
PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS violations;
DROP TABLE IF EXISTS inspections;
DROP TABLE IF EXISTS establishments;
DROP TABLE IF EXISTS violation_codes;

CREATE TABLE violation_codes (
    violation_code TEXT PRIMARY KEY,
    description TEXT NOT NULL,
    category TEXT NOT NULL,
    is_critical INTEGER NOT NULL CHECK (is_critical IN (0, 1)),
    points INTEGER NOT NULL CHECK (points >= 0)
);

CREATE TABLE establishments (
    est_id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    borough TEXT NOT NULL,
    cuisine TEXT NOT NULL,
    group_outlets INTEGER NOT NULL CHECK (group_outlets >= 1)
);

CREATE TABLE inspections (
    inspection_id TEXT PRIMARY KEY,
    est_id TEXT NOT NULL,
    inspection_date TEXT NOT NULL,
    inspection_year INTEGER NOT NULL CHECK (inspection_year BETWEEN 2022 AND 2025),
    inspection_month INTEGER NOT NULL CHECK (inspection_month BETWEEN 1 AND 12),
    inspection_type TEXT NOT NULL,
    action TEXT NOT NULL,
    score INTEGER NOT NULL CHECK (score >= 0),
    grade TEXT NOT NULL CHECK (grade IN ('A','B','C')),
    FOREIGN KEY (est_id) REFERENCES establishments(est_id)
);

CREATE TABLE violations (
    violation_id TEXT PRIMARY KEY,
    inspection_id TEXT NOT NULL,
    violation_code TEXT NOT NULL,
    FOREIGN KEY (inspection_id) REFERENCES inspections(inspection_id),
    FOREIGN KEY (violation_code) REFERENCES violation_codes(violation_code)
);

CREATE INDEX idx_inspections_est_id ON inspections(est_id);
CREATE INDEX idx_violations_inspection_id ON violations(inspection_id);
CREATE INDEX idx_violations_code ON violations(violation_code);
