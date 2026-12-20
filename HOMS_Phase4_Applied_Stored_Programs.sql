-- ============================================================
-- HOMS PHASE 4: APPLIED STORED PROGRAMS IN MYSQL
-- Run AFTER the Phase 3 schema has been created.
-- Required existing tables:
-- Department, Doctor, Patient, Appointment, Medication,
-- Prescription, Bill, Appointment_Audit_Log
-- Also expects vw_Financial_Summary from Phase 3.
-- MySQL 8.0.16+ recommended.
-- ============================================================

USE Hospital_Management_24CSE0209;

-- Clean up only Phase 4 objects so this script can be rerun.
DROP PROCEDURE IF EXISTS sp_cursor_department_revenue;
DROP PROCEDURE IF EXISTS sp_cursor_low_stock_report;
DROP PROCEDURE IF EXISTS sp_mark_bill_paid;
DROP PROCEDURE IF EXISTS sp_restock_medication;
DROP FUNCTION IF EXISTS fn_patient_age;
DROP FUNCTION IF EXISTS fn_calculate_net_bill;
DROP TRIGGER IF EXISTS trg_phase4_validate_appointment;
DROP TRIGGER IF EXISTS trg_phase4_audit_status;

DELIMITER $$

-- ============================================================
-- A1. CURSOR PROGRAM 1: DEPARTMENT-WISE REVENUE REPORT
-- Cursor: fetches one department at a time and writes a report.
-- ============================================================
CREATE PROCEDURE sp_cursor_department_revenue()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_department VARCHAR(100);
    DECLARE v_revenue DECIMAL(12,2);

    DECLARE cur_department CURSOR FOR
        SELECT d.Department_Name,
               COALESCE(SUM(v.Net_Payable_Amount), 0.00) AS Revenue
        FROM Department d
        LEFT JOIN Doctor doc ON doc.Department_ID = d.Department_ID
        LEFT JOIN Appointment a ON a.Doctor_ID = doc.Doctor_ID
        LEFT JOIN vw_Financial_Summary v ON v.Appointment_ID = a.Appointment_ID
        GROUP BY d.Department_ID, d.Department_Name
        ORDER BY Revenue DESC, d.Department_Name;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF @phase4_cursor_open = 1 THEN
            CLOSE cur_department;
            SET @phase4_cursor_open = 0;
        END IF;
        RESIGNAL;
    END;

    DROP TEMPORARY TABLE IF EXISTS tmp_department_revenue;
    CREATE TEMPORARY TABLE tmp_department_revenue (
        Department_Name VARCHAR(100) NOT NULL,
        Total_Revenue DECIMAL(12,2) NOT NULL
    );

    OPEN cur_department;
    SET @phase4_cursor_open = 1;

    department_loop: LOOP
        FETCH cur_department INTO v_department, v_revenue;
        IF v_done = 1 THEN
            LEAVE department_loop;
        END IF;

        INSERT INTO tmp_department_revenue
            (Department_Name, Total_Revenue)
        VALUES (v_department, v_revenue);
    END LOOP;

    CLOSE cur_department;
    SET @phase4_cursor_open = 0;

    SELECT Department_Name, Total_Revenue
    FROM tmp_department_revenue
    ORDER BY Total_Revenue DESC, Department_Name;
END$$

-- ============================================================
-- A2. CURSOR PROGRAM 2: LOW-STOCK MEDICATION REPORT
-- Cursor: processes each medication below the reorder threshold.
-- ============================================================
CREATE PROCEDURE sp_cursor_low_stock_report(IN p_reorder_level INT)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_med_id INT;
    DECLARE v_med_name VARCHAR(100);
    DECLARE v_stock INT;

    DECLARE cur_low_stock CURSOR FOR
        SELECT Medication_ID, Medication_Name, Stock_Quantity
        FROM Medication
        WHERE Stock_Quantity < p_reorder_level
        ORDER BY Stock_Quantity, Medication_Name;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF @phase4_lowstock_open = 1 THEN
            CLOSE cur_low_stock;
            SET @phase4_lowstock_open = 0;
        END IF;
        RESIGNAL;
    END;

    IF p_reorder_level < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reorder level cannot be negative';
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_low_stock;
    CREATE TEMPORARY TABLE tmp_low_stock (
        Medication_ID INT NOT NULL,
        Medication_Name VARCHAR(100) NOT NULL,
        Available_Stock INT NOT NULL,
        Reorder_Level INT NOT NULL
    );

    OPEN cur_low_stock;
    SET @phase4_lowstock_open = 1;

    stock_loop: LOOP
        FETCH cur_low_stock INTO v_med_id, v_med_name, v_stock;
        IF v_done = 1 THEN
            LEAVE stock_loop;
        END IF;

        INSERT INTO tmp_low_stock
            (Medication_ID, Medication_Name, Available_Stock, Reorder_Level)
        VALUES (v_med_id, v_med_name, v_stock, p_reorder_level);
    END LOOP;

    CLOSE cur_low_stock;
    SET @phase4_lowstock_open = 0;

    SELECT Medication_ID, Medication_Name, Available_Stock, Reorder_Level
    FROM tmp_low_stock
    ORDER BY Available_Stock, Medication_Name;
END$$

-- ============================================================
-- B1. STORED PROCEDURE 1: MARK AN EXISTING BILL AS PAID
-- Uses IN parameters and an OUT message. Transaction + handler.
-- ============================================================
CREATE PROCEDURE sp_mark_bill_paid(
    IN p_appointment_id INT,
    IN p_payment_method VARCHAR(10),
    OUT p_result VARCHAR(255)
)
BEGIN
    DECLARE v_bill_id INT DEFAULT NULL;
    DECLARE v_status VARCHAR(10);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_result = 'Payment failed; transaction rolled back.';
        RESIGNAL;
    END;

    IF p_payment_method NOT IN ('Cash', 'Card', 'UPI') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Payment method must be Cash, Card, or UPI';
    END IF;

    START TRANSACTION;

    SELECT Bill_ID, Payment_Status
      INTO v_bill_id, v_status
    FROM Bill
    WHERE Appointment_ID = p_appointment_id
    FOR UPDATE;

    IF v_bill_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'No bill exists for this appointment';
    END IF;

    IF v_status = 'Paid' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Bill is already paid';
    END IF;

    UPDATE Bill
    SET Payment_Status = 'Paid',
        Payment_Method = p_payment_method
    WHERE Bill_ID = v_bill_id;

    COMMIT;
    SET p_result = CONCAT('Payment recorded successfully for appointment ',
                          p_appointment_id, ' using ', p_payment_method, '.');
END$$

-- ============================================================
-- B2. STORED PROCEDURE 2: RESTOCK MEDICATION
-- Adds stock safely and returns the new quantity through OUT.
-- ============================================================
CREATE PROCEDURE sp_restock_medication(
    IN p_medication_id INT,
    IN p_quantity_to_add INT,
    OUT p_new_stock INT
)
BEGIN
    DECLARE v_existing_stock INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_new_stock = NULL;
        RESIGNAL;
    END;

    IF p_quantity_to_add <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Restock quantity must be greater than zero';
    END IF;

    START TRANSACTION;

    SELECT Stock_Quantity
      INTO v_existing_stock
    FROM Medication
    WHERE Medication_ID = p_medication_id
    FOR UPDATE;

    IF v_existing_stock IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Medication ID does not exist';
    END IF;

    UPDATE Medication
    SET Stock_Quantity = Stock_Quantity + p_quantity_to_add
    WHERE Medication_ID = p_medication_id;

    SELECT Stock_Quantity INTO p_new_stock
    FROM Medication
    WHERE Medication_ID = p_medication_id;

    COMMIT;
END$$

-- ============================================================
-- C1. FUNCTION 1: CALCULATE PATIENT AGE FROM DATE OF BIRTH
-- ============================================================
CREATE FUNCTION fn_patient_age(p_dob DATE)
RETURNS INT
DETERMINISTIC
NO SQL
BEGIN
    IF p_dob IS NULL OR p_dob > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Date of birth is invalid';
    END IF;

    RETURN TIMESTAMPDIFF(YEAR, p_dob, CURDATE());
END$$

-- ============================================================
-- C2. FUNCTION 2: CALCULATE NET BILL WITH SENIOR DISCOUNT
-- 10% discount for patients aged 50 or above (Phase 1 rule).
-- ============================================================
CREATE FUNCTION fn_calculate_net_bill(
    p_age INT,
    p_gross_amount DECIMAL(10,2)
)
RETURNS DECIMAL(10,2)
DETERMINISTIC
NO SQL
BEGIN
    IF p_age IS NULL OR p_age < 0 OR p_age > 130 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Age must be between 0 and 130';
    END IF;

    IF p_gross_amount IS NULL OR p_gross_amount < 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Gross bill amount cannot be NULL or negative';
    END IF;

    IF p_age >= 50 THEN
        RETURN ROUND(p_gross_amount * 0.90, 2);
    END IF;

    RETURN ROUND(p_gross_amount, 2);
END$$

-- ============================================================
-- D1. TRIGGER 1: VALIDATE APPOINTMENT BEFORE INSERT
-- Prevents past appointments and duplicate active doctor slots.
-- ============================================================
CREATE TRIGGER trg_phase4_validate_appointment
BEFORE INSERT ON Appointment
FOR EACH ROW
BEGIN
    DECLARE v_conflict_count INT DEFAULT 0;

    IF NEW.Appointment_Date < CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Appointment date cannot be in the past';
    END IF;

    IF NEW.Status <> 'Cancelled' THEN
        SELECT COUNT(*) INTO v_conflict_count
        FROM Appointment
        WHERE Doctor_ID = NEW.Doctor_ID
          AND Appointment_Date = NEW.Appointment_Date
          AND Appointment_Time = NEW.Appointment_Time
          AND Status <> 'Cancelled';

        IF v_conflict_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Doctor already has an active appointment in this time slot';
        END IF;
    END IF;
END$$

-- ============================================================
-- D2. TRIGGER 2: AUDIT APPOINTMENT STATUS CHANGES
-- Replaces the Phase 3 audit trigger to avoid duplicate log rows.
-- ============================================================
DROP TRIGGER IF EXISTS trg_appointment_audit;

CREATE TRIGGER trg_phase4_audit_status
AFTER UPDATE ON Appointment
FOR EACH ROW
BEGIN
    IF OLD.Status <> NEW.Status THEN
        INSERT INTO Appointment_Audit_Log
            (Appointment_ID, Old_Status, New_Status, Changed_Timestamp)
        VALUES
            (NEW.Appointment_ID, OLD.Status, NEW.Status, CURRENT_TIMESTAMP);
    END IF;
END$$

DELIMITER ;

-- ============================================================
-- EXECUTION / DEMONSTRATION
-- ============================================================

-- Cursor 1: department-wise revenue
CALL sp_cursor_department_revenue();

-- Cursor 2: list medication with stock below 100
CALL sp_cursor_low_stock_report(100);

-- Procedure 1: mark an existing pending bill as paid.
-- Replace 1 with an Appointment_ID having a Pending bill.
SET @payment_message = '';
CALL sp_mark_bill_paid(1, 'UPI', @payment_message);
SELECT @payment_message AS Payment_Result;

-- Procedure 2: restock medication ID 1 by 50 units.
SET @updated_stock = NULL;
CALL sp_restock_medication(1, 50, @updated_stock);
SELECT @updated_stock AS New_Stock_Quantity;

-- Function 1: calculate age (example DOB).
SELECT fn_patient_age('1990-05-10') AS Patient_Age;

-- Function 2: age 65 receives 10% off a gross amount of 2000.
SELECT fn_calculate_net_bill(65, 2000.00) AS Net_Payable;

-- Trigger 1 demonstration: insert a valid future appointment.
-- Use valid Patient_ID and Doctor_ID values and a free future slot.
-- INSERT INTO Appointment
-- (Patient_ID, Doctor_ID, Appointment_Date, Appointment_Time, Status, Visit_Reason)
-- VALUES (1, 1, DATE_ADD(CURDATE(), INTERVAL 7 DAY), '10:30:00', 'Scheduled', 'Follow-up');

-- Trigger 2 demonstration: change a real appointment status, then inspect audit.
-- UPDATE Appointment SET Status = 'Cancelled' WHERE Appointment_ID = 1;
-- SELECT * FROM Appointment_Audit_Log
-- WHERE Appointment_ID = 1 ORDER BY Changed_Timestamp DESC;

-- Negative trigger demonstration: expected SQLSTATE 45000.
-- INSERT INTO Appointment
-- (Patient_ID, Doctor_ID, Appointment_Date, Appointment_Time, Status)
-- VALUES (1, 1, DATE_SUB(CURDATE(), INTERVAL 1 DAY), '09:00:00', 'Scheduled');
