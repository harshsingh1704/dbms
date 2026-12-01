-- =====================================================================
--  HOSTEL MANAGEMENT SYSTEM  |  Group 14  |  DBMS Project (MySQL 8.0+)
--  How to run in MySQL Workbench:
--    1. Open a new SQL tab, paste this whole script.
--    2. Click the lightning icon (Execute All). Run once, top to bottom.
--    3. To reset the data after the CRUD demo, run Parts 1 to 5 again.
--  Tables: Hostel, Room, Student, Allocation, Fee
-- =====================================================================


-- =====================================================================
-- PART 1: DATABASE AND TABLES (DDL)
-- =====================================================================
DROP DATABASE IF EXISTS hostel_db;
CREATE DATABASE hostel_db;
USE hostel_db;

-- 1.1 HOSTEL: one row per hostel block
CREATE TABLE Hostel (
    hostel_id     INT AUTO_INCREMENT PRIMARY KEY,
    hostel_name   VARCHAR(50)  NOT NULL UNIQUE,
    hostel_type   ENUM('Boys','Girls') NOT NULL,
    warden_name   VARCHAR(60)  NOT NULL,
    warden_phone  CHAR(10)     NOT NULL,
    address       VARCHAR(120) NOT NULL,
    CONSTRAINT chk_warden_phone CHECK (warden_phone REGEXP '^[0-9]{10}$')
);

-- 1.2 ROOM: many rooms belong to one hostel (1:N)
CREATE TABLE Room (
    room_id         INT AUTO_INCREMENT PRIMARY KEY,
    hostel_id       INT           NOT NULL,
    room_number     VARCHAR(10)   NOT NULL,
    floor_no        INT           NOT NULL DEFAULT 1,
    room_type       ENUM('Single','Double','Triple') NOT NULL,
    capacity        INT           NOT NULL,
    rent_per_month  DECIMAL(8,2)  NOT NULL,
    CONSTRAINT uq_room_per_hostel UNIQUE (hostel_id, room_number),
    CONSTRAINT chk_capacity CHECK (capacity BETWEEN 1 AND 3),
    CONSTRAINT chk_rent CHECK (rent_per_month > 0),
    CONSTRAINT chk_type_capacity CHECK (
        (room_type = 'Single' AND capacity = 1) OR
        (room_type = 'Double' AND capacity = 2) OR
        (room_type = 'Triple' AND capacity = 3)),
    CONSTRAINT fk_room_hostel FOREIGN KEY (hostel_id)
        REFERENCES Hostel(hostel_id) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 1.3 STUDENT: registered students
CREATE TABLE Student (
    student_id      INT AUTO_INCREMENT PRIMARY KEY,
    roll_no         VARCHAR(20)  NOT NULL UNIQUE,
    full_name       VARCHAR(60)  NOT NULL,
    gender          ENUM('Male','Female','Other') NOT NULL,
    dob             DATE         NOT NULL,
    phone           CHAR(10)     NOT NULL,
    email           VARCHAR(80)  NOT NULL UNIQUE,
    course          VARCHAR(40)  NOT NULL,
    study_year      TINYINT      NOT NULL,
    guardian_name   VARCHAR(60)  NOT NULL,
    guardian_phone  CHAR(10)     NOT NULL,
    reg_date        DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT chk_study_year CHECK (study_year BETWEEN 1 AND 4),
    CONSTRAINT chk_student_phone CHECK (phone REGEXP '^[0-9]{10}$'),
    CONSTRAINT chk_guardian_phone CHECK (guardian_phone REGEXP '^[0-9]{10}$')
);

-- 1.4 ALLOCATION: junction table that resolves Student M:N Room
CREATE TABLE Allocation (
    allocation_id    INT AUTO_INCREMENT PRIMARY KEY,
    student_id       INT  NOT NULL,
    room_id          INT  NOT NULL,
    allocation_date  DATE NOT NULL,
    vacate_date      DATE NULL,
    status           ENUM('Active','Vacated') NOT NULL DEFAULT 'Active',
    CONSTRAINT fk_alloc_student FOREIGN KEY (student_id)
        REFERENCES Student(student_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_alloc_room FOREIGN KEY (room_id)
        REFERENCES Room(room_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_vacate_date CHECK (vacate_date IS NULL OR vacate_date >= allocation_date),
    CONSTRAINT chk_alloc_status CHECK (
        (status = 'Active'  AND vacate_date IS NULL) OR
        (status = 'Vacated' AND vacate_date IS NOT NULL))
);

-- 1.5 FEE: fee records of each allocation (1 allocation : N fees)
CREATE TABLE Fee (
    fee_id         INT AUTO_INCREMENT PRIMARY KEY,
    allocation_id  INT           NOT NULL,
    amount_due     DECIMAL(10,2) NOT NULL,
    amount_paid    DECIMAL(10,2) NOT NULL DEFAULT 0,
    due_date       DATE          NOT NULL,
    payment_date   DATE          NULL,
    payment_mode   ENUM('Cash','UPI','Card','Bank Transfer') NULL,
    fee_status     ENUM('Paid','Partial','Pending') NOT NULL DEFAULT 'Pending',
    CONSTRAINT fk_fee_alloc FOREIGN KEY (allocation_id)
        REFERENCES Allocation(allocation_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_amount_due CHECK (amount_due > 0),
    CONSTRAINT chk_amount_paid CHECK (amount_paid >= 0 AND amount_paid <= amount_due),
    CONSTRAINT chk_fee_status CHECK (
        (fee_status = 'Paid'    AND amount_paid = amount_due) OR
        (fee_status = 'Partial' AND amount_paid > 0 AND amount_paid < amount_due) OR
        (fee_status = 'Pending' AND amount_paid = 0))
);


-- =====================================================================
-- PART 2: TRIGGER (enforces room capacity and one active room per student)
-- =====================================================================
DELIMITER $$
CREATE TRIGGER trg_allocation_check
BEFORE INSERT ON Allocation
FOR EACH ROW
BEGIN
    DECLARE v_capacity INT;
    DECLARE v_occupied INT;
    DECLARE v_active   INT;

    IF NEW.status = 'Active' THEN
        SELECT capacity INTO v_capacity FROM Room WHERE room_id = NEW.room_id;
        SELECT COUNT(*) INTO v_occupied
          FROM Allocation WHERE room_id = NEW.room_id AND status = 'Active';
        IF v_occupied >= v_capacity THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Allocation failed: room is full (capacity exceeded)';
        END IF;

        SELECT COUNT(*) INTO v_active
          FROM Allocation WHERE student_id = NEW.student_id AND status = 'Active';
        IF v_active > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Allocation failed: student already has an active room';
        END IF;
    END IF;
END$$
DELIMITER ;


-- =====================================================================
-- PART 3: SAMPLE DATA (matches the physical model exactly)
--   1 hostel, 12 rooms (4 Single, 4 Double, 4 Triple = 24 beds),
--   20 students (16 allocated, 4 waiting), 16 allocations, 16 fee records
-- =====================================================================
INSERT INTO Hostel (hostel_name, hostel_type, warden_name, warden_phone, address) VALUES
('Hostel A', 'Boys', 'Mr. Rakesh Negi', '9876501234', 'Uttaranchal University, Dehradun');

-- room_id 1..12 correspond to rooms 101..112
INSERT INTO Room (hostel_id, room_number, floor_no, room_type, capacity, rent_per_month) VALUES
(1, '101', 1, 'Single', 1, 5000),
(1, '102', 1, 'Single', 1, 5000),
(1, '103', 1, 'Double', 2, 3500),
(1, '104', 1, 'Double', 2, 3500),
(1, '105', 1, 'Triple', 3, 2500),
(1, '106', 1, 'Triple', 3, 2500),
(1, '107', 1, 'Single', 1, 5000),
(1, '108', 1, 'Single', 1, 5000),
(1, '109', 1, 'Double', 2, 3500),
(1, '110', 1, 'Double', 2, 3500),
(1, '111', 1, 'Triple', 3, 2500),
(1, '112', 1, 'Triple', 3, 2500);

-- student_id 1..20 correspond to flags S01..S20
INSERT INTO Student (roll_no, full_name, gender, dob, phone, email, course, study_year, guardian_name, guardian_phone, reg_date) VALUES
('UIT25CS001','Aarav Sharma','Male','2006-03-14','9810000001','aarav.sharma@example.com','B.Tech CSE',2,'Rajesh Sharma','9820000001','2026-07-15'),
('UIT25CS002','Rohan Verma','Male','2006-07-22','9810000002','rohan.verma@example.com','B.Tech CSE',2,'Sunil Verma','9820000002','2026-07-15'),
('UIT25CS003','Karan Singh','Male','2007-01-09','9810000003','karan.singh@example.com','B.Tech CSE',1,'Mahesh Singh','9820000003','2026-07-16'),
('UIT25CS004','Aman Gupta','Male','2006-11-30','9810000004','aman.gupta@example.com','B.Tech CSE',2,'Anil Gupta','9820000004','2026-07-16'),
('UIT25CS005','Vikram Rawat','Male','2005-05-18','9810000005','vikram.rawat@example.com','B.Tech CSE',3,'Dinesh Rawat','9820000005','2026-07-17'),
('UIT25CS006','Harsh Bisht','Male','2006-09-02','9810000006','harsh.bisht@example.com','B.Tech CSE',2,'Mohan Bisht','9820000006','2026-07-17'),
('UIT25CS007','Nikhil Joshi','Male','2007-02-25','9810000007','nikhil.joshi@example.com','B.Tech CSE',1,'Ramesh Joshi','9820000007','2026-07-18'),
('UIT25CS008','Rahul Negi','Male','2006-04-11','9810000008','rahul.negi@example.com','B.Tech CSE',2,'Prakash Negi','9820000008','2026-07-18'),
('UIT25EC001','Ankit Kumar','Male','2005-08-07','9810000009','ankit.kumar@example.com','B.Tech ECE',3,'Vinod Kumar','9820000009','2026-07-19'),
('UIT25EC002','Siddharth Pant','Male','2006-12-19','9810000010','siddharth.pant@example.com','B.Tech ECE',2,'Girish Pant','9820000010','2026-07-19'),
('UIT25EC003','Mohit Chauhan','Male','2006-06-05','9810000011','mohit.chauhan@example.com','B.Tech ECE',2,'Suresh Chauhan','9820000011','2026-07-20'),
('UIT25EC004','Deepak Rana','Male','2007-03-28','9810000012','deepak.rana@example.com','B.Tech ECE',1,'Kishan Rana','9820000012','2026-07-20'),
('UIT25ME001','Yash Agarwal','Male','2006-10-16','9810000013','yash.agarwal@example.com','B.Tech ME',2,'Ajay Agarwal','9820000013','2026-07-21'),
('UIT25ME002','Pranav Mehta','Male','2005-02-08','9810000014','pranav.mehta@example.com','B.Tech ME',3,'Naresh Mehta','9820000014','2026-07-21'),
('UIT25ME003','Saurabh Tiwari','Male','2006-01-23','9810000015','saurabh.tiwari@example.com','B.Tech ME',2,'Pankaj Tiwari','9820000015','2026-07-22'),
('UIT25ME004','Abhishek Yadav','Male','2007-05-13','9810000016','abhishek.yadav@example.com','B.Tech ME',1,'Ravi Yadav','9820000016','2026-07-22'),
('UIT25CS009','Tushar Bhatt','Male','2007-04-04','9810000017','tushar.bhatt@example.com','B.Tech CSE',1,'Hemant Bhatt','9820000017','2026-07-23'),
('UIT25EC005','Kunal Thakur','Male','2006-08-29','9810000018','kunal.thakur@example.com','B.Tech ECE',2,'Vijay Thakur','9820000018','2026-07-23'),
('UIT25ME005','Lakshya Dobhal','Male','2006-02-17','9810000019','lakshya.dobhal@example.com','B.Tech ME',2,'Satish Dobhal','9820000019','2026-07-24'),
('UIT25CS010','Piyush Kandari','Male','2007-06-21','9810000020','piyush.kandari@example.com','B.Tech CSE',1,'Bharat Kandari','9820000020','2026-07-24');

-- allocation_id 1..16 (S17 to S20 stay on the waiting bench, so no rows for them)
INSERT INTO Allocation (student_id, room_id, allocation_date) VALUES
(1, 1,  '2026-07-25'),   -- S01 -> 101
(2, 2,  '2026-07-25'),   -- S02 -> 102
(3, 3,  '2026-07-26'),   -- S03 -> 103
(4, 3,  '2026-07-26'),   -- S04 -> 103
(5, 4,  '2026-07-26'),   -- S05 -> 104
(6, 5,  '2026-07-27'),   -- S06 -> 105
(7, 5,  '2026-07-27'),   -- S07 -> 105
(8, 5,  '2026-07-27'),   -- S08 -> 105
(9, 6,  '2026-07-28'),   -- S09 -> 106
(10, 6, '2026-07-28'),   -- S10 -> 106
(11, 8, '2026-07-28'),   -- S11 -> 108
(12, 9, '2026-07-29'),   -- S12 -> 109
(13, 9, '2026-07-29'),   -- S13 -> 109
(14, 11,'2026-07-30'),   -- S14 -> 111
(15, 11,'2026-07-30'),   -- S15 -> 111
(16, 12,'2026-07-30');   -- S16 -> 112

-- One semester fee (6 months rent) per allocation
INSERT INTO Fee (allocation_id, amount_due, amount_paid, due_date, payment_date, payment_mode, fee_status) VALUES
(1,  30000, 30000, '2026-08-31', '2026-08-02', 'UPI',           'Paid'),
(2,  30000, 30000, '2026-08-31', '2026-08-03', 'Cash',          'Paid'),
(3,  21000, 21000, '2026-08-31', '2026-08-04', 'UPI',           'Paid'),
(4,  21000, 10000, '2026-08-31', '2026-08-06', 'Cash',          'Partial'),
(5,  21000, 0,     '2026-08-31', NULL,         NULL,            'Pending'),
(6,  15000, 15000, '2026-08-31', '2026-08-05', 'Card',          'Paid'),
(7,  15000, 0,     '2026-08-31', NULL,         NULL,            'Pending'),
(8,  15000, 15000, '2026-08-31', '2026-08-07', 'UPI',           'Paid'),
(9,  15000, 7500,  '2026-08-31', '2026-08-09', 'UPI',           'Partial'),
(10, 15000, 0,     '2026-08-31', NULL,         NULL,            'Pending'),
(11, 30000, 30000, '2026-08-31', '2026-08-02', 'Bank Transfer', 'Paid'),
(12, 21000, 21000, '2026-08-31', '2026-08-08', 'UPI',           'Paid'),
(13, 21000, 10500, '2026-08-31', '2026-08-10', 'Cash',          'Partial'),
(14, 15000, 15000, '2026-08-31', '2026-08-04', 'UPI',           'Paid'),
(15, 15000, 5000,  '2026-08-31', '2026-08-11', 'Cash',          'Partial'),
(16, 15000, 15000, '2026-08-31', '2026-08-06', 'Card',          'Paid');


-- =====================================================================
-- PART 4: VERIFY THE DATA (expected: 1, 12, 20, 16, 16)
-- =====================================================================
SELECT 'Hostel' AS table_name, COUNT(*) AS total_rows FROM Hostel
UNION ALL SELECT 'Room',       COUNT(*) FROM Room
UNION ALL SELECT 'Student',    COUNT(*) FROM Student
UNION ALL SELECT 'Allocation', COUNT(*) FROM Allocation
UNION ALL SELECT 'Fee',        COUNT(*) FROM Fee;


-- =====================================================================
-- PART 5: VIEW (vacancy is calculated, never stored)
-- =====================================================================
CREATE VIEW vw_room_occupancy AS
SELECT r.room_id, r.hostel_id, r.room_number, r.room_type, r.capacity, r.rent_per_month,
       COUNT(a.allocation_id)                  AS occupied_beds,
       r.capacity - COUNT(a.allocation_id)     AS vacant_beds,
       CASE WHEN COUNT(a.allocation_id) >= r.capacity THEN 'Full'
            WHEN COUNT(a.allocation_id) = 0           THEN 'Empty'
            ELSE 'Partial' END                 AS room_status
FROM Room r
LEFT JOIN Allocation a ON a.room_id = r.room_id AND a.status = 'Active'
GROUP BY r.room_id, r.hostel_id, r.room_number, r.room_type, r.capacity, r.rent_per_month;


-- =====================================================================
-- PART 6: JOIN QUERIES
-- =====================================================================
-- 6.1 INNER JOIN (3 tables): students with their room and hostel
SELECT s.student_id, s.full_name, r.room_number, r.room_type, h.hostel_name, a.allocation_date
FROM Allocation a
JOIN Student s ON a.student_id = s.student_id
JOIN Room r    ON a.room_id = r.room_id
JOIN Hostel h  ON r.hostel_id = h.hostel_id
WHERE a.status = 'Active'
ORDER BY r.room_number, s.student_id;

-- 6.2 LEFT JOIN: registered students who have no room (waiting list). Expected: 4 rows
SELECT s.student_id, s.roll_no, s.full_name, s.course
FROM Student s
LEFT JOIN Allocation a ON s.student_id = a.student_id AND a.status = 'Active'
WHERE a.allocation_id IS NULL;

-- 6.3 LEFT JOIN: rooms with no student at all. Expected: 107 and 110
SELECT r.room_number, r.room_type, r.capacity
FROM Room r
LEFT JOIN Allocation a ON r.room_id = a.room_id AND a.status = 'Active'
WHERE a.allocation_id IS NULL;

-- 6.4 Four-table JOIN: Student -> Allocation -> Room -> Fee
SELECT s.full_name, r.room_number, f.amount_due, f.amount_paid,
       (f.amount_due - f.amount_paid) AS balance, f.fee_status
FROM Student s
JOIN Allocation a ON s.student_id = a.student_id
JOIN Room r       ON a.room_id = r.room_id
JOIN Fee f        ON a.allocation_id = f.allocation_id
WHERE a.status = 'Active'
ORDER BY s.student_id;

-- 6.5 SELF JOIN: roommate pairs in the same room
SELECT r.room_number, s1.full_name AS student_1, s2.full_name AS student_2
FROM Allocation a1
JOIN Allocation a2 ON a1.room_id = a2.room_id AND a1.student_id < a2.student_id
JOIN Student s1 ON a1.student_id = s1.student_id
JOIN Student s2 ON a2.student_id = s2.student_id
JOIN Room r     ON a1.room_id = r.room_id
WHERE a1.status = 'Active' AND a2.status = 'Active'
ORDER BY r.room_number;


-- =====================================================================
-- PART 7: AGGREGATE FUNCTIONS
-- =====================================================================
-- 7.1 COUNT: total students (20), occupied beds (16), total beds (24), free beds (8)
SELECT (SELECT COUNT(*) FROM Student)                               AS total_students,
       (SELECT COUNT(*) FROM Allocation WHERE status = 'Active')    AS occupied_beds,
       (SELECT SUM(capacity) FROM Room)                             AS total_beds,
       (SELECT SUM(capacity) FROM Room)
         - (SELECT COUNT(*) FROM Allocation WHERE status = 'Active') AS free_beds;

-- 7.2 SUM, AVG, MAX, MIN on fees
SELECT SUM(amount_due)               AS total_due,
       SUM(amount_paid)              AS total_collected,
       SUM(amount_due - amount_paid) AS total_balance,
       ROUND(AVG(amount_due), 2)     AS avg_fee,
       MAX(amount_due)               AS max_fee,
       MIN(amount_due)               AS min_fee
FROM Fee;

-- 7.3 GROUP BY room type
SELECT room_type, COUNT(*) AS rooms, SUM(capacity) AS beds, AVG(rent_per_month) AS avg_rent
FROM Room
GROUP BY room_type;

-- 7.4 GROUP BY fee status
SELECT fee_status, COUNT(*) AS records, SUM(amount_due) AS total_due, SUM(amount_paid) AS total_paid
FROM Fee
GROUP BY fee_status;

-- 7.5 GROUP BY + HAVING: courses with more than 5 students
SELECT course, COUNT(*) AS students
FROM Student
GROUP BY course
HAVING COUNT(*) > 5;

-- 7.6 GROUP BY + HAVING: rooms that still have vacant beds. Expected: 6 rooms
SELECT r.room_number, r.capacity,
       COUNT(a.allocation_id) AS occupied,
       r.capacity - COUNT(a.allocation_id) AS vacant_beds
FROM Room r
LEFT JOIN Allocation a ON r.room_id = a.room_id AND a.status = 'Active'
GROUP BY r.room_id, r.room_number, r.capacity
HAVING vacant_beds > 0
ORDER BY r.room_number;


-- =====================================================================
-- PART 8: SUBQUERIES
-- =====================================================================
-- 8.1 IN: students whose fee is pending
SELECT student_id, full_name
FROM Student
WHERE student_id IN (SELECT a.student_id
                     FROM Allocation a
                     JOIN Fee f ON a.allocation_id = f.allocation_id
                     WHERE f.fee_status = 'Pending');

-- 8.2 NOT EXISTS: students with no active room
SELECT s.student_id, s.full_name
FROM Student s
WHERE NOT EXISTS (SELECT 1 FROM Allocation a
                  WHERE a.student_id = s.student_id AND a.status = 'Active');

-- 8.3 Scalar subquery: rooms with rent above the average rent
SELECT room_number, room_type, rent_per_month
FROM Room
WHERE rent_per_month > (SELECT AVG(rent_per_month) FROM Room);

-- 8.4 Subquery with MAX: student(s) with the highest unpaid balance
SELECT s.full_name, f.amount_due - f.amount_paid AS balance
FROM Fee f
JOIN Allocation a ON f.allocation_id = a.allocation_id
JOIN Student s    ON a.student_id = s.student_id
WHERE f.amount_due - f.amount_paid = (SELECT MAX(amount_due - amount_paid) FROM Fee);

-- 8.5 Correlated subquery: rooms that are completely full. Expected: 6 rooms
SELECT r.room_number, r.room_type
FROM Room r
WHERE r.capacity = (SELECT COUNT(*) FROM Allocation a
                    WHERE a.room_id = r.room_id AND a.status = 'Active');


-- =====================================================================
-- PART 9: PROJECT REPORTS
-- =====================================================================
-- 9.1 Hostel occupancy report. Expected: 12 rooms, 24 beds, 16 occupied, 8 vacant, 66.67%
SELECT h.hostel_name,
       COUNT(*)                 AS total_rooms,
       SUM(v.capacity)          AS total_beds,
       SUM(v.occupied_beds)     AS occupied_beds,
       SUM(v.vacant_beds)       AS vacant_beds,
       ROUND(SUM(v.occupied_beds) * 100 / SUM(v.capacity), 2) AS occupancy_percent
FROM vw_room_occupancy v
JOIN Hostel h ON v.hostel_id = h.hostel_id
GROUP BY h.hostel_id, h.hostel_name;

-- 9.2 Vacancy report (rooms with a free bed). Expected: 6 rooms, 8 free beds
SELECT room_number, room_type, capacity, occupied_beds, vacant_beds, room_status
FROM vw_room_occupancy
WHERE vacant_beds > 0
ORDER BY room_number;

-- 9.3 Room status summary (Full / Partial / Empty)
SELECT room_status, COUNT(*) AS rooms
FROM vw_room_occupancy
GROUP BY room_status;

-- 9.4 Fee defaulters (pending or partial), highest balance first
SELECT s.roll_no, s.full_name, r.room_number, f.amount_due, f.amount_paid,
       (f.amount_due - f.amount_paid) AS balance, f.fee_status
FROM Fee f
JOIN Allocation a ON f.allocation_id = a.allocation_id
JOIN Student s    ON a.student_id = s.student_id
JOIN Room r       ON a.room_id = r.room_id
WHERE f.fee_status <> 'Paid'
ORDER BY balance DESC;

-- 9.5 Room-wise student list
SELECT r.room_number, r.room_type,
       GROUP_CONCAT(s.full_name ORDER BY s.student_id SEPARATOR ', ') AS students
FROM Room r
JOIN Allocation a ON r.room_id = a.room_id AND a.status = 'Active'
JOIN Student s    ON a.student_id = s.student_id
GROUP BY r.room_id, r.room_number, r.room_type
ORDER BY r.room_number;


-- =====================================================================
-- PART 10: CRUD OPERATIONS (live demo; these CHANGE the data)
--   Run after Parts 1 to 9. To reset, run Parts 1 to 5 again.
-- =====================================================================
-- CREATE (INSERT): register a new student S21
INSERT INTO Student (roll_no, full_name, gender, dob, phone, email, course, study_year, guardian_name, guardian_phone)
VALUES ('UIT25CS011', 'Ishaan Rawat', 'Male', '2007-07-07', '9810000021', 'ishaan.rawat@example.com',
        'B.Tech CSE', 1, 'Mukesh Rawat', '9820000021');

-- CREATE: allocate waiting student S17 to room 104 (one bed free), then add the fee record
INSERT INTO Allocation (student_id, room_id, allocation_date) VALUES (17, 4, CURDATE());
SET @new_alloc = LAST_INSERT_ID();
INSERT INTO Fee (allocation_id, amount_due, amount_paid, due_date, fee_status)
VALUES (@new_alloc, 21000, 0, DATE_ADD(CURDATE(), INTERVAL 30 DAY), 'Pending');

-- READ (SELECT): room 104 is now full, so its LED would turn red
SELECT room_number, capacity, occupied_beds, vacant_beds, room_status
FROM vw_room_occupancy
WHERE room_number = '104';

-- UPDATE: student S10 pays the pending fee in full
UPDATE Fee
SET amount_paid = amount_due, fee_status = 'Paid', payment_date = CURDATE(), payment_mode = 'UPI'
WHERE allocation_id = (SELECT allocation_id FROM Allocation WHERE student_id = 10 AND status = 'Active');

-- UPDATE: change a student's phone number
UPDATE Student SET phone = '9899999999' WHERE student_id = 3;

-- UPDATE: S12 vacates room 109 (history is kept, the room becomes green)
UPDATE Allocation
SET status = 'Vacated', vacate_date = CURDATE()
WHERE student_id = 12 AND status = 'Active';

SELECT room_number, occupied_beds, vacant_beds, room_status
FROM vw_room_occupancy
WHERE room_number = '109';

-- DELETE: remove S21, who registered but never got a room
DELETE FROM Student WHERE student_id = 21;

-- READ: final check of the Fee table
SELECT * FROM Fee ORDER BY fee_id;


-- =====================================================================
-- PART 11: CONSTRAINT TESTS FOR THE VIVA
--   Each statement below FAILS on purpose. They are commented out so the
--   script runs cleanly. To demonstrate one, remove the leading "-- "
--   from that single statement and run only that line.
-- =====================================================================
-- (a) UNIQUE: duplicate roll number
-- INSERT INTO Student (roll_no, full_name, gender, dob, phone, email, course, study_year, guardian_name, guardian_phone)
-- VALUES ('UIT25CS001','Test User','Male','2006-01-01','9000000000','test1@example.com','B.Tech CSE',1,'Test Guardian','9000000001');

-- (b) Capacity trigger: room 101 is a Single room and is already full
-- INSERT INTO Allocation (student_id, room_id, allocation_date) VALUES (18, 1, CURDATE());

-- (c) FOREIGN KEY: room 99 does not exist
-- INSERT INTO Allocation (student_id, room_id, allocation_date) VALUES (18, 99, CURDATE());

-- (d) CHECK: capacity must be between 1 and 3
-- INSERT INTO Room (hostel_id, room_number, floor_no, room_type, capacity, rent_per_month)
-- VALUES (1, '113', 1, 'Single', 5, 4000);

-- (e) Trigger: a student cannot hold two active rooms (S01 already has room 101)
-- INSERT INTO Allocation (student_id, room_id, allocation_date) VALUES (1, 7, CURDATE());

-- (f) FOREIGN KEY RESTRICT: cannot delete a room that has allocations
-- DELETE FROM Room WHERE room_id = 1;

-- (g) CHECK: fee paid cannot exceed amount due
-- UPDATE Fee SET amount_paid = 99999 WHERE fee_id = 1;

-- ============================ END OF SCRIPT ============================
