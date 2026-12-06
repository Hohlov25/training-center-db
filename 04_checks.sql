USE training_center;
SELECT g.* FROM grade g JOIN enrollment e USING(enrollment_id)
JOIN assessment a USING(assessment_id)
WHERE e.group_id<>a.group_id OR g.score>a.max_score OR g.score<0
 OR a.assessment_date<e.enrollment_date OR g.graded_at<a.assessment_date;
SELECT e.enrollment_id FROM enrollment e LEFT JOIN expulsion x USING(enrollment_id)
WHERE (x.expulsion_id IS NULL AND e.status IN ('отчислен','прекратил посещение'))
 OR (x.expulsion_type='документальное' AND e.status<>'отчислен')
 OR (x.expulsion_type='без оформления' AND e.status<>'прекратил посещение');
SELECT x.expulsion_id FROM expulsion x JOIN enrollment e USING(enrollment_id)
WHERE x.expulsion_date<e.enrollment_date OR EXISTS(
 SELECT 1 FROM grade g JOIN assessment a USING(assessment_id)
 WHERE g.enrollment_id=e.enrollment_id AND a.assessment_date>x.expulsion_date);
SELECT 'student' AS object_name,COUNT(*) AS actual_count,30 AS expected_count FROM student
UNION ALL
SELECT 'teacher' AS object_name,COUNT(*) AS actual_count,2 AS expected_count FROM teacher
UNION ALL
SELECT 'course' AS object_name,COUNT(*) AS actual_count,2 AS expected_count FROM course
UNION ALL
SELECT 'learning_format' AS object_name,COUNT(*) AS actual_count,3 AS expected_count FROM learning_format
UNION ALL
SELECT 'study_group' AS object_name,COUNT(*) AS actual_count,6 AS expected_count FROM study_group
UNION ALL
SELECT 'enrollment' AS object_name,COUNT(*) AS actual_count,30 AS expected_count FROM enrollment
UNION ALL
SELECT 'assessment' AS object_name,COUNT(*) AS actual_count,12 AS expected_count FROM assessment
UNION ALL
SELECT 'grade' AS object_name,COUNT(*) AS actual_count,57 AS expected_count FROM grade
UNION ALL
SELECT 'expulsion' AS object_name,COUNT(*) AS actual_count,2 AS expected_count FROM expulsion;
SHOW TABLES;
SELECT * FROM student ORDER BY student_id;
SELECT * FROM expulsion ORDER BY expulsion_id;
