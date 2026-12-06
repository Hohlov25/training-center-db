CREATE DATABASE training_center CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE training_center;
SET NAMES utf8mb4;
CREATE TABLE student (
 student_id INT AUTO_INCREMENT PRIMARY KEY,
 full_name VARCHAR(200) NOT NULL CHECK (TRIM(full_name) <> ''),
 email VARCHAR(254), phone VARCHAR(30)
) ENGINE=InnoDB;
CREATE TABLE teacher (
 teacher_id INT AUTO_INCREMENT PRIMARY KEY,
 full_name VARCHAR(200) NOT NULL CHECK (TRIM(full_name) <> ''),
 specialization VARCHAR(200) NOT NULL
) ENGINE=InnoDB;
CREATE TABLE course (
 course_id INT AUTO_INCREMENT PRIMARY KEY,
 course_name VARCHAR(200) NOT NULL CHECK (TRIM(course_name) <> ''),
 program_type VARCHAR(200) NOT NULL CHECK (TRIM(program_type) <> ''),
 duration_hours INT NOT NULL CHECK (duration_hours > 0),
 passing_percent DECIMAL(5,2) NOT NULL CHECK (passing_percent BETWEEN 0 AND 100)
) ENGINE=InnoDB;
CREATE TABLE learning_format (
 format_id INT AUTO_INCREMENT PRIMARY KEY,
 format_name VARCHAR(200) NOT NULL UNIQUE
 CHECK (format_name IN ('очная','очно-заочная','дистанционная'))
) ENGINE=InnoDB;
CREATE TABLE study_group (
 group_id INT AUTO_INCREMENT PRIMARY KEY,
 group_code VARCHAR(30) NOT NULL UNIQUE CHECK (TRIM(group_code) <> ''),
 course_id INT NOT NULL,
 teacher_id INT NOT NULL,
 format_id INT NOT NULL,
 start_date date NOT NULL, end_date date NOT NULL,
 status VARCHAR(30) NOT NULL CHECK (status IN ('планируется','обучается','завершена')),
 CHECK (end_date >= start_date),
 FOREIGN KEY (course_id) REFERENCES course(course_id) ON DELETE RESTRICT,
 FOREIGN KEY (teacher_id) REFERENCES teacher(teacher_id) ON DELETE RESTRICT,
 FOREIGN KEY (format_id) REFERENCES learning_format(format_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE TABLE enrollment (
 enrollment_id INT AUTO_INCREMENT PRIMARY KEY,
 student_id INT NOT NULL,
 group_id INT NOT NULL,
 enrollment_date date NOT NULL,
 status VARCHAR(30) NOT NULL DEFAULT 'обучается'
 CHECK (status IN ('обучается','завершил успешно','завершил неуспешно','отчислен','прекратил посещение')),
 UNIQUE (student_id, group_id),
 FOREIGN KEY (student_id) REFERENCES student(student_id) ON DELETE RESTRICT,
 FOREIGN KEY (group_id) REFERENCES study_group(group_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE TABLE assessment (
 assessment_id INT AUTO_INCREMENT PRIMARY KEY,
 group_id INT NOT NULL,
 title VARCHAR(200) NOT NULL CHECK (TRIM(title) <> ''),
 assessment_type VARCHAR(200) NOT NULL CHECK (TRIM(assessment_type) <> ''),
 assessment_date date NOT NULL,
 max_score DECIMAL(7,2) NOT NULL CHECK (max_score > 0),
 is_final BOOLEAN NOT NULL DEFAULT false CHECK (is_final IN (0,1)),
 FOREIGN KEY (group_id) REFERENCES study_group(group_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE TABLE grade (
 enrollment_id INT NOT NULL,
 assessment_id INT NOT NULL,
 score DECIMAL(7,2) NOT NULL CHECK (score >= 0),
 graded_at date NOT NULL,
 PRIMARY KEY (enrollment_id, assessment_id),
 FOREIGN KEY (enrollment_id) REFERENCES enrollment(enrollment_id) ON DELETE RESTRICT,
 FOREIGN KEY (assessment_id) REFERENCES assessment(assessment_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE TABLE expulsion (
 expulsion_id INT AUTO_INCREMENT PRIMARY KEY,
 enrollment_id INT NOT NULL UNIQUE,
 expulsion_date date NOT NULL,
 expulsion_type VARCHAR(200) NOT NULL CHECK (expulsion_type IN ('документальное','без оформления')),
 reason_text TEXT NOT NULL CHECK (TRIM(reason_text) <> ''),
 order_number VARCHAR(200), order_date date,
 CHECK (
 (expulsion_type = 'документальное' AND order_number IS NOT NULL
  AND TRIM(order_number) <> '' AND order_date IS NOT NULL)
 OR (expulsion_type = 'без оформления' AND order_number IS NULL AND order_date IS NULL)),
 FOREIGN KEY (enrollment_id) REFERENCES enrollment(enrollment_id) ON DELETE RESTRICT
) ENGINE=InnoDB;


DELIMITER $$
CREATE TRIGGER group_insert BEFORE INSERT ON study_group FOR EACH ROW
BEGIN
 IF NEW.status='завершена' THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Новая группа не может быть завершённой';
 END IF;
END$$
CREATE PROCEDURE check_group_open(IN p_group INT)
BEGIN
 DECLARE state_name VARCHAR(30);
 SELECT status INTO state_name FROM study_group WHERE group_id=p_group FOR UPDATE;
 IF state_name IS NULL OR state_name='завершена' THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Группа закрыта или отсутствует';
 END IF;
END$$
CREATE TRIGGER assessment_insert BEFORE INSERT ON assessment FOR EACH ROW
BEGIN
 DECLARE first_day DATE;
 DECLARE last_day DATE;
 CALL check_group_open(NEW.group_id);
 SELECT start_date,end_date INTO first_day,last_day
 FROM study_group WHERE group_id=NEW.group_id;
 IF NEW.assessment_date NOT BETWEEN first_day AND last_day THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Мероприятие вне срока обучения группы';
 END IF;
END$$
CREATE PROCEDURE validate_grade(IN p_enrollment INT, IN p_assessment INT,
 IN p_score DECIMAL(7,2), IN p_graded DATE)
SQL SECURITY DEFINER
BEGIN
 DECLARE eg INT DEFAULT NULL;
 DECLARE ag INT DEFAULT NULL;
 DECLARE enrolled DATE;
 DECLARE assessed DATE;
 DECLARE maximum DECIMAL(7,2);
 DECLARE left_on DATE DEFAULT NULL;
 SELECT group_id,enrollment_date INTO eg,enrolled FROM enrollment
 WHERE enrollment_id=p_enrollment FOR UPDATE;
 CALL check_group_open(eg);
 SELECT group_id,assessment_date,max_score INTO ag,assessed,maximum FROM assessment
 WHERE assessment_id=p_assessment FOR SHARE;
 SELECT expulsion_date INTO left_on FROM expulsion
 WHERE enrollment_id=p_enrollment FOR SHARE;
 IF eg IS NULL OR ag IS NULL OR eg<>ag OR p_score IS NULL
 OR p_score<0 OR p_score>maximum OR p_graded IS NULL
 OR assessed<enrolled OR p_graded<assessed
 OR (left_on IS NOT NULL AND assessed>left_on) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Недопустимая оценка, группа или дата';
 END IF;
END$$
CREATE TRIGGER grade_insert BEFORE INSERT ON grade FOR EACH ROW
BEGIN
 CALL validate_grade(NEW.enrollment_id,NEW.assessment_id,NEW.score,NEW.graded_at);
END$$
CREATE TRIGGER grade_update BEFORE UPDATE ON grade FOR EACH ROW
BEGIN
 IF NEW.enrollment_id<>OLD.enrollment_id OR NEW.assessment_id<>OLD.assessment_id THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Изменение ключей оценки запрещено';
 END IF;
 CALL validate_grade(NEW.enrollment_id,NEW.assessment_id,NEW.score,NEW.graded_at);
END$$
CREATE TRIGGER assessment_update BEFORE UPDATE ON assessment FOR EACH ROW
BEGIN
 CALL check_group_open(OLD.group_id);
 IF NEW.group_id<>OLD.group_id OR NEW.max_score<>OLD.max_score
 OR NEW.assessment_date<>OLD.assessment_date OR NEW.is_final<>OLD.is_final THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Изменение условий мероприятия запрещено';
 END IF;
END$$
CREATE TRIGGER enrollment_insert BEFORE INSERT ON enrollment FOR EACH ROW
BEGIN
 DECLARE group_end DATE;
 CALL check_group_open(NEW.group_id);
 SELECT end_date INTO group_end FROM study_group
 WHERE group_id=NEW.group_id FOR SHARE;
 IF NEW.enrollment_date>group_end THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Дата зачисления позже окончания группы';
 END IF;
 IF NEW.status<>'обучается' THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Начальный статус должен быть обучается';
 END IF;
END$$
CREATE TRIGGER enrollment_update BEFORE UPDATE ON enrollment FOR EACH ROW
BEGIN
 DECLARE kind VARCHAR(200) DEFAULT NULL;
 IF NEW.student_id<>OLD.student_id OR NEW.group_id<>OLD.group_id
 OR NEW.enrollment_date<>OLD.enrollment_date THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Изменение идентичности зачисления запрещено';
 END IF;
 SELECT expulsion_type INTO kind FROM expulsion
 WHERE enrollment_id=OLD.enrollment_id FOR SHARE;
 IF (kind IS NULL AND NEW.status IN ('отчислен','прекратил посещение'))
 OR (kind='документальное' AND NEW.status<>'отчислен')
 OR (kind='без оформления' AND NEW.status<>'прекратил посещение') THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Статус не соответствует записи о выбытии';
 END IF;
END$$
CREATE TRIGGER expulsion_insert BEFORE INSERT ON expulsion FOR EACH ROW
BEGIN
 DECLARE enrolled DATE DEFAULT NULL;
 DECLARE current_group INT;
 DECLARE later_assessment INT DEFAULT NULL;
 SELECT enrollment_date,group_id INTO enrolled,current_group FROM enrollment
 WHERE enrollment_id=NEW.enrollment_id FOR UPDATE;
 CALL check_group_open(current_group);
 SELECT g.assessment_id INTO later_assessment FROM grade g
 JOIN assessment a ON a.assessment_id=g.assessment_id
 WHERE g.enrollment_id=NEW.enrollment_id AND a.assessment_date>NEW.expulsion_date
 LIMIT 1 FOR SHARE;
 IF enrolled IS NULL OR NEW.expulsion_date<enrolled OR later_assessment IS NOT NULL THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Дата выбытия противоречит зачислению или оценкам';
 END IF;
END$$
CREATE TRIGGER expulsion_update BEFORE UPDATE ON expulsion FOR EACH ROW
BEGIN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Исправление выбытия требует вмешательства владельца';
END$$
CREATE TRIGGER expulsion_delete BEFORE DELETE ON expulsion FOR EACH ROW
BEGIN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Удаление выбытия запрещено';
END$$
CREATE PROCEDURE register_expulsion(IN p_enrollment INT, IN p_date DATE,
 IN p_type VARCHAR(200), IN p_reason TEXT, IN p_number VARCHAR(200), IN p_order_date DATE)
SQL SECURITY DEFINER
BEGIN
 DECLARE found_id INT DEFAULT NULL;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 SELECT enrollment_id INTO found_id FROM enrollment
 WHERE enrollment_id=p_enrollment FOR UPDATE;
 IF found_id IS NULL THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Зачисление не найдено';
 END IF;
 INSERT INTO expulsion(enrollment_id,expulsion_date,expulsion_type,reason_text,order_number,order_date)
 VALUES(p_enrollment,p_date,p_type,p_reason,p_number,p_order_date);
 UPDATE enrollment SET status=CASE p_type WHEN 'документальное' THEN 'отчислен'
 ELSE 'прекратил посещение' END WHERE enrollment_id=p_enrollment;
 COMMIT;
END$$
DELIMITER ;
