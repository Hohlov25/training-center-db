USE training_center;
SET NAMES utf8mb4;

SELECT enrollment_id, group_code,
       ROUND(current_percent,2) AS current_percent,
       graded_count, planned_count,
       ROUND(coverage_percent,2) AS coverage_percent,
       ROUND(complete_percent,2) AS complete_percent,
       meets_requirements, expulsion_type
FROM ch3_status ORDER BY enrollment_id;

WITH ranked AS (
 SELECT group_id, current_percent,
   ROW_NUMBER() OVER (PARTITION BY group_id ORDER BY current_percent, enrollment_id) AS rn,
   COUNT(*) OVER (PARTITION BY group_id) AS n
 FROM ch3_status WHERE current_percent IS NOT NULL
), medians AS (
 SELECT group_id, AVG(current_percent) AS median_percent FROM ranked
 WHERE rn IN (FLOOR((n+1)/2),FLOOR((n+2)/2)) GROUP BY group_id
)
SELECT group_code, course_name, format_name,
       COUNT(*) AS enrollments,
       COUNT(current_percent) AS with_grades,
       SUM(graded_count = planned_count AND planned_count > 0) AS complete_count,
       ROUND(AVG(current_percent),2) AS mean_current,
       ROUND(AVG(complete_percent),2) AS mean_complete,
       ROUND(MAX(m.median_percent),2) AS median_percent,
       ROUND(STDDEV_POP(current_percent),2) AS stddev_percent,
       ROUND(100.0*SUM(graded_count)/NULLIF(SUM(planned_count),0),2) AS coverage,
       SUM(meets_requirements) AS eligible_count
FROM ch3_status v LEFT JOIN medians m ON m.group_id=v.group_id
GROUP BY group_code, course_name, format_name
ORDER BY group_code;

WITH ranked AS (
  SELECT course_id, current_percent,
         ROW_NUMBER() OVER
           (PARTITION BY course_id ORDER BY current_percent, enrollment_id) AS rn,
         COUNT(*) OVER (PARTITION BY course_id) AS n
  FROM ch3_status WHERE current_percent IS NOT NULL
), medians AS (
  SELECT course_id, AVG(current_percent) AS median_percent
  FROM ranked WHERE rn IN (FLOOR((n+1)/2), FLOOR((n+2)/2))
  GROUP BY course_id
)
SELECT v.course_name, COUNT(*) AS enrollments,
       COUNT(v.current_percent) AS with_grades,
       ROUND(AVG(v.current_percent),2) AS mean_percent,
       ROUND(MAX(m.median_percent),2) AS median_percent,
       ROUND(STDDEV_POP(v.current_percent),2) AS stddev_percent,
       SUM(v.meets_requirements) AS eligible_count
FROM ch3_status v LEFT JOIN medians m ON m.course_id=v.course_id
GROUP BY v.course_id, v.course_name ORDER BY v.course_id;

WITH ranked AS (
 SELECT course_id, teacher_id, start_date, end_date, format_id, current_percent,
   ROW_NUMBER() OVER (PARTITION BY course_id, teacher_id, start_date, end_date, format_id
     ORDER BY current_percent,enrollment_id) AS rn,
   COUNT(*) OVER (PARTITION BY course_id, teacher_id, start_date, end_date, format_id) AS n
 FROM ch3_status WHERE current_percent IS NOT NULL
), medians AS (
 SELECT course_id,teacher_id,start_date,end_date,format_id,
   AVG(current_percent) AS median_percent FROM ranked
 WHERE rn IN (FLOOR((n+1)/2),FLOOR((n+2)/2))
 GROUP BY course_id,teacher_id,start_date,end_date,format_id
)
SELECT course_name, v.teacher_id, v.start_date, v.end_date,
       format_name, COUNT(*) AS enrollments,
       COUNT(current_percent) AS with_grades,
       ROUND(AVG(current_percent),2) AS mean_percent,
       ROUND(STDDEV_POP(current_percent),2) AS stddev_percent,
       ROUND(MAX(m.median_percent),2) AS median_percent,
       SUM(meets_requirements) AS eligible_count
FROM ch3_status v LEFT JOIN medians m
 ON m.course_id=v.course_id AND m.teacher_id=v.teacher_id
 AND m.start_date=v.start_date AND m.end_date=v.end_date AND m.format_id=v.format_id
GROUP BY v.course_id, course_name, v.teacher_id, v.start_date, v.end_date, format_name
ORDER BY v.course_id, format_name;

SELECT e.enrollment_id, sg.group_code, a.title, a.assessment_date
FROM enrollment e JOIN study_group sg ON sg.group_id=e.group_id
JOIN assessment a ON a.group_id=e.group_id
LEFT JOIN grade g ON g.enrollment_id=e.enrollment_id
                 AND g.assessment_id=a.assessment_id
LEFT JOIN expulsion x ON x.enrollment_id=e.enrollment_id
WHERE a.assessment_date BETWEEN e.enrollment_date AND '2026-11-01'
  AND g.assessment_id IS NULL AND x.expulsion_id IS NULL
ORDER BY sg.group_code,e.enrollment_id;

SELECT enrollment_id, group_code,
       ROUND(current_percent,2) AS current_percent,
       graded_count, planned_count, final_not_passed
FROM ch3_status
WHERE expulsion_type IS NULL
  AND (current_percent < passing_percent
       OR failed_recorded_final_count > 0)
ORDER BY group_code,enrollment_id;

SELECT c.course_name, x.expulsion_type,
       x.reason_text, COUNT(*) AS cases
FROM expulsion x JOIN enrollment e ON e.enrollment_id=x.enrollment_id
JOIN study_group sg ON sg.group_id=e.group_id
JOIN course c ON c.course_id=sg.course_id
GROUP BY c.course_id,c.course_name,x.expulsion_type,x.reason_text;

SELECT v.course_name, COUNT(*) AS enrollments,
       ROUND(100.0*SUM(e.status='завершил успешно')/COUNT(*),2) AS success_percent,
       ROUND(100.0*SUM(CASE WHEN expulsion_type='документальное'
                            THEN 1 ELSE 0 END)/COUNT(*),2) AS documented_percent,
       ROUND(100.0*SUM(CASE WHEN expulsion_type='без оформления'
                            THEN 1 ELSE 0 END)/COUNT(*),2) AS attendance_stop_percent
FROM ch3_status v JOIN enrollment e USING(enrollment_id)
WHERE v.group_status='завершена'
GROUP BY v.course_id,v.course_name;

SELECT enrollment_id, group_code, course_name, format_name,
       teacher_id, start_date, end_date, group_status,
       current_percent, complete_percent, graded_count, planned_count,
       coverage_percent, meets_requirements, expulsion_type
FROM ch3_status ORDER BY enrollment_id;
