USE training_center;
CREATE ROLE IF NOT EXISTS 'tc_admin', 'tc_teacher', 'tc_manager';
CREATE USER IF NOT EXISTS 'tc_admin_user'@'localhost' ACCOUNT LOCK;
CREATE USER IF NOT EXISTS 'tc_teacher_1'@'localhost' ACCOUNT LOCK;
CREATE USER IF NOT EXISTS 'tc_teacher_2'@'localhost' ACCOUNT LOCK;
CREATE USER IF NOT EXISTS 'tc_manager_user'@'localhost' ACCOUNT LOCK;
CREATE SQL SECURITY DEFINER VIEW group_summary AS
SELECT sg.group_id,sg.group_code,sg.status,COUNT(e.enrollment_id) AS enrollment_count,
 SUM(CASE WHEN x.expulsion_type='документальное' THEN 1 ELSE 0 END) AS documented_count,
 SUM(CASE WHEN x.expulsion_type='без оформления' THEN 1 ELSE 0 END) AS attendance_stop_count
FROM study_group sg LEFT JOIN enrollment e ON e.group_id=sg.group_id
LEFT JOIN expulsion x ON x.enrollment_id=e.enrollment_id
GROUP BY sg.group_id,sg.group_code,sg.status;
GRANT SELECT ON training_center.group_summary TO 'tc_manager';
CREATE SQL SECURITY DEFINER VIEW manager_performance AS
SELECT group_code,course_name,format_name,COUNT(*) AS enrollment_count,
 ROUND(AVG(current_percent),2) AS mean_current_percent,
 ROUND(AVG(coverage_percent),2) AS mean_coverage_percent,
 SUM(meets_requirements) AS eligible_count
FROM ch3_status
GROUP BY group_id,group_code,course_id,course_name,format_id,format_name;
GRANT SELECT ON training_center.manager_performance TO 'tc_manager';
GRANT SELECT ON training_center.course TO 'tc_teacher';
GRANT SELECT ON training_center.learning_format TO 'tc_teacher';
GRANT SELECT ON training_center.student TO 'tc_admin';
GRANT SELECT ON training_center.teacher TO 'tc_admin';
GRANT SELECT ON training_center.course TO 'tc_admin';
GRANT SELECT ON training_center.learning_format TO 'tc_admin';
GRANT SELECT ON training_center.study_group TO 'tc_admin';
GRANT SELECT ON training_center.enrollment TO 'tc_admin';
GRANT SELECT ON training_center.assessment TO 'tc_admin';
GRANT SELECT ON training_center.grade TO 'tc_admin';
GRANT SELECT ON training_center.expulsion TO 'tc_admin';
GRANT INSERT, UPDATE ON training_center.student TO 'tc_admin';
GRANT INSERT, UPDATE ON training_center.teacher TO 'tc_admin';
GRANT INSERT, UPDATE ON training_center.course TO 'tc_admin';
GRANT INSERT, UPDATE ON training_center.learning_format TO 'tc_admin';
GRANT INSERT, UPDATE ON training_center.assessment TO 'tc_admin';
GRANT INSERT (group_code,course_id,teacher_id,format_id,start_date,end_date,status),
 UPDATE (group_code) ON training_center.study_group TO 'tc_admin';
GRANT INSERT (student_id,group_id,enrollment_date) ON training_center.enrollment TO 'tc_admin';
GRANT EXECUTE ON PROCEDURE training_center.register_expulsion TO 'tc_admin';
DELIMITER $$
CREATE PROCEDURE start_group(IN p_group INT)
SQL SECURITY DEFINER
BEGIN
 UPDATE study_group SET status='обучается'
 WHERE group_id=p_group AND status='планируется';
 IF ROW_COUNT()=0 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Нет группы в статусе планирования';
 END IF;
END$$
CREATE PROCEDURE close_group(IN p_group INT)
SQL SECURITY DEFINER
BEGIN
 DECLARE state_name VARCHAR(30);
 DECLARE last_day DATE;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION
 BEGIN
  ROLLBACK;
  DROP TEMPORARY TABLE IF EXISTS close_group_results;
  RESIGNAL;
 END;
 START TRANSACTION;
 SELECT status,end_date INTO state_name,last_day FROM study_group
 WHERE group_id=p_group FOR UPDATE;
 IF state_name IS NULL OR state_name<>'обучается' OR last_day>CURRENT_DATE THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Срок обучения группы не завершён';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM assessment WHERE group_id=p_group AND is_final=1) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Нет итогового мероприятия';
 END IF;
 CREATE TEMPORARY TABLE close_group_results
 (PRIMARY KEY (enrollment_id)) ENGINE=InnoDB AS
 SELECT enrollment_id,planned_count,graded_count,final_count,meets_requirements
 FROM ch3_status WHERE group_id=p_group AND expulsion_type IS NULL;
 IF EXISTS (SELECT 1 FROM close_group_results
   WHERE final_count=0 OR graded_count<>planned_count) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Итоговая ведомость не заполнена';
 END IF;
 UPDATE enrollment e JOIN close_group_results r USING(enrollment_id)
 SET e.status=IF(r.meets_requirements=1,'завершил успешно','завершил неуспешно');
 UPDATE study_group SET status='завершена' WHERE group_id=p_group;
 DROP TEMPORARY TABLE close_group_results;
 COMMIT;
END$$
DELIMITER ;
GRANT EXECUTE ON PROCEDURE training_center.start_group TO 'tc_admin';
GRANT EXECUTE ON PROCEDURE training_center.close_group TO 'tc_admin';

CREATE SQL SECURITY DEFINER VIEW teacher_1_journal AS
SELECT e.enrollment_id,e.student_id,sg.group_code,a.assessment_id,a.title,
 a.assessment_date,a.max_score,g.score,g.graded_at
FROM study_group sg JOIN enrollment e ON e.group_id=sg.group_id
JOIN assessment a ON a.group_id=sg.group_id
 AND a.assessment_date>=e.enrollment_date
LEFT JOIN grade g ON g.enrollment_id=e.enrollment_id AND g.assessment_id=a.assessment_id
WHERE sg.teacher_id=1;
GRANT SELECT ON training_center.teacher_1_journal TO 'tc_teacher_1'@'localhost';
DELIMITER $$
CREATE PROCEDURE teacher_1_save_grade(IN p_enrollment INT, IN p_assessment INT,
 IN p_score DECIMAL(7,2), IN p_date DATE)
SQL SECURITY DEFINER
BEGIN
 DECLARE owner_id INT DEFAULT NULL;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT sg.teacher_id INTO owner_id FROM enrollment e
 JOIN study_group sg ON sg.group_id=e.group_id
 WHERE e.enrollment_id=p_enrollment FOR UPDATE;
 IF owner_id IS NULL OR owner_id<>1 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Нет доступа к группе';
 END IF;
 INSERT INTO grade(enrollment_id,assessment_id,score,graded_at)
 VALUES(p_enrollment,p_assessment,p_score,p_date)
 ON DUPLICATE KEY UPDATE score=p_score,graded_at=p_date;
 COMMIT;
END$$
DELIMITER ;
GRANT EXECUTE ON PROCEDURE training_center.teacher_1_save_grade
 TO 'tc_teacher_1'@'localhost';
GRANT 'tc_teacher' TO 'tc_teacher_1'@'localhost';
SET DEFAULT ROLE 'tc_teacher' TO 'tc_teacher_1'@'localhost';

CREATE SQL SECURITY DEFINER VIEW teacher_2_journal AS
SELECT e.enrollment_id,e.student_id,sg.group_code,a.assessment_id,a.title,
 a.assessment_date,a.max_score,g.score,g.graded_at
FROM study_group sg JOIN enrollment e ON e.group_id=sg.group_id
JOIN assessment a ON a.group_id=sg.group_id
 AND a.assessment_date>=e.enrollment_date
LEFT JOIN grade g ON g.enrollment_id=e.enrollment_id AND g.assessment_id=a.assessment_id
WHERE sg.teacher_id=2;
GRANT SELECT ON training_center.teacher_2_journal TO 'tc_teacher_2'@'localhost';
DELIMITER $$
CREATE PROCEDURE teacher_2_save_grade(IN p_enrollment INT, IN p_assessment INT,
 IN p_score DECIMAL(7,2), IN p_date DATE)
SQL SECURITY DEFINER
BEGIN
 DECLARE owner_id INT DEFAULT NULL;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT sg.teacher_id INTO owner_id FROM enrollment e
 JOIN study_group sg ON sg.group_id=e.group_id
 WHERE e.enrollment_id=p_enrollment FOR UPDATE;
 IF owner_id IS NULL OR owner_id<>2 THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Нет доступа к группе';
 END IF;
 INSERT INTO grade(enrollment_id,assessment_id,score,graded_at)
 VALUES(p_enrollment,p_assessment,p_score,p_date)
 ON DUPLICATE KEY UPDATE score=p_score,graded_at=p_date;
 COMMIT;
END$$
DELIMITER ;
GRANT EXECUTE ON PROCEDURE training_center.teacher_2_save_grade
 TO 'tc_teacher_2'@'localhost';
GRANT 'tc_teacher' TO 'tc_teacher_2'@'localhost';
SET DEFAULT ROLE 'tc_teacher' TO 'tc_teacher_2'@'localhost';
GRANT 'tc_admin' TO 'tc_admin_user'@'localhost';
GRANT 'tc_manager' TO 'tc_manager_user'@'localhost';
SET DEFAULT ROLE 'tc_admin' TO 'tc_admin_user'@'localhost';
SET DEFAULT ROLE 'tc_manager' TO 'tc_manager_user'@'localhost';
