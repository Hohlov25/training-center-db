USE training_center;
SET NAMES utf8mb4;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW ch3_results AS
SELECT e.enrollment_id, e.student_id, e.group_id,
       COUNT(a.assessment_id) AS planned_count,
       COUNT(g.assessment_id) AS graded_count,
       AVG(100.0 * g.score / a.max_score) AS current_percent,
       100.0 * COUNT(g.assessment_id) /
         NULLIF(COUNT(a.assessment_id), 0) AS coverage_percent,
       SUM(CASE WHEN a.is_final = 1 THEN 1 ELSE 0 END)
         AS final_count,
       SUM(CASE WHEN a.is_final = 1 AND
         (g.score IS NULL OR 100.0*g.score/a.max_score < c.passing_percent)
         THEN 1 ELSE 0 END) AS final_not_passed,
       SUM(CASE WHEN a.is_final=1 AND g.score IS NOT NULL
         AND 100.0*g.score/a.max_score<c.passing_percent
         THEN 1 ELSE 0 END) AS failed_recorded_final_count
FROM enrollment e
JOIN study_group sg ON sg.group_id = e.group_id
JOIN course c ON c.course_id = sg.course_id
LEFT JOIN assessment a ON a.group_id = e.group_id
 AND a.assessment_date >= e.enrollment_date
LEFT JOIN grade g ON g.enrollment_id = e.enrollment_id
                AND g.assessment_id = a.assessment_id
GROUP BY e.enrollment_id, e.student_id, e.group_id;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW ch3_status AS
SELECT r.*, sg.group_code, sg.course_id, sg.format_id,
       sg.teacher_id, sg.start_date, sg.end_date,
       sg.status AS group_status, c.course_name, c.passing_percent,
       f.format_name, x.expulsion_type,
       CASE WHEN r.planned_count > 0
                  AND r.graded_count = r.planned_count
            THEN r.current_percent END AS complete_percent,
       CASE WHEN x.expulsion_id IS NULL
                  AND r.planned_count > 0
                  AND r.graded_count = r.planned_count
                  AND r.final_count > 0
                  AND r.final_not_passed = 0
                  AND r.current_percent >= c.passing_percent
            THEN 1 ELSE 0 END AS meets_requirements
FROM ch3_results r
JOIN study_group sg ON sg.group_id = r.group_id
JOIN course c ON c.course_id = sg.course_id
JOIN learning_format f ON f.format_id = sg.format_id
LEFT JOIN expulsion x ON x.enrollment_id = r.enrollment_id;
