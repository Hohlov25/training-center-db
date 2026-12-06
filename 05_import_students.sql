USE training_center;
CREATE TABLE student_raw(full_name TEXT,email TEXT,phone TEXT) ENGINE=InnoDB;
DELIMITER $$
CREATE PROCEDURE import_students()
BEGIN
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 IF EXISTS(SELECT 1 FROM student) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='student должна быть пустой';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM student_raw) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Сначала импортируйте CSV в student_raw';
 END IF;
 IF EXISTS(SELECT 1 FROM student_raw WHERE NULLIF(TRIM(full_name),'') IS NULL
 OR CHAR_LENGTH(TRIM(full_name))>200 OR CHAR_LENGTH(TRIM(email))>254
 OR CHAR_LENGTH(TRIM(phone))>30) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Проверьте ФИО и длину полей';
 END IF;
 IF EXISTS(SELECT 1 FROM student_raw
 GROUP BY TRIM(full_name),NULLIF(LOWER(TRIM(email)),''),NULLIF(TRIM(phone),'')
 HAVING COUNT(*)>1) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Совпадающие строки требуют проверки';
 END IF;
 INSERT INTO student(full_name,email,phone)
 SELECT TRIM(full_name),NULLIF(LOWER(TRIM(email)),''),NULLIF(TRIM(phone),'') FROM student_raw;
 COMMIT;
END$$
DELIMITER ;
CALL import_students();
DROP PROCEDURE import_students;
SELECT * FROM student;
