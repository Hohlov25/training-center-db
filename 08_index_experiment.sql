USE training_center;
SHOW INDEX FROM assessment;
SHOW INDEX FROM grade;
SHOW INDEX FROM enrollment;

EXPLAIN SELECT assessment_id, assessment_date, title
FROM assessment
WHERE group_id=3
  AND assessment_date >= '2026-10-20'
  AND assessment_date < '2026-11-01'
ORDER BY assessment_date;

EXPLAIN ANALYZE SELECT assessment_id, assessment_date, title
FROM assessment
WHERE group_id=3
  AND assessment_date >= '2026-10-20'
  AND assessment_date < '2026-11-01'
ORDER BY assessment_date;

CREATE INDEX idx_ch3_assessment_group_date
ON assessment(group_id, assessment_date);
ANALYZE TABLE assessment;

EXPLAIN SELECT assessment_id, assessment_date, title
FROM assessment
WHERE group_id=3
  AND assessment_date >= '2026-10-20'
  AND assessment_date < '2026-11-01'
ORDER BY assessment_date;

EXPLAIN ANALYZE SELECT assessment_id, assessment_date, title
FROM assessment
WHERE group_id=3
  AND assessment_date >= '2026-10-20'
  AND assessment_date < '2026-11-01'
ORDER BY assessment_date;
