-- HOMS Phase 3 - corrected MySQL implementation aligned with Phase 2
CREATE DATABASE IF NOT EXISTS Hospital_Management_24CSE0209;
USE Hospital_Management_24CSE0209;

CREATE TABLE Department (
  Department_ID INT AUTO_INCREMENT PRIMARY KEY,
  Department_Name VARCHAR(100) NOT NULL UNIQUE,
  Floor_Number TINYINT NOT NULL,
  CHECK (Floor_Number BETWEEN 1 AND 10)
);

CREATE TABLE Department_Specialization (
  Department_ID INT NOT NULL,
  Specialization_Name VARCHAR(100) NOT NULL,
  PRIMARY KEY (Department_ID, Specialization_Name),
  FOREIGN KEY (Department_ID) REFERENCES Department(Department_ID)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Doctor (
  Doctor_ID INT AUTO_INCREMENT PRIMARY KEY,
  First_Name VARCHAR(50) NOT NULL,
  Last_Name VARCHAR(50) NOT NULL,
  Specialization VARCHAR(100) NOT NULL,
  Consultation_Fee DECIMAL(8,2) NOT NULL,
  Experience_Years TINYINT NULL,
  Department_ID INT NOT NULL,
  CHECK (Consultation_Fee >= 300.00),
  CHECK (Experience_Years IS NULL OR Experience_Years >= 0),
  FOREIGN KEY (Department_ID) REFERENCES Department(Department_ID)
    ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Doctor_Qualification (
  Doctor_ID INT NOT NULL,
  Degree_Name VARCHAR(100) NOT NULL,
  PRIMARY KEY (Doctor_ID, Degree_Name),
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(Doctor_ID)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Patient (
  Patient_ID INT AUTO_INCREMENT PRIMARY KEY,
  First_Name VARCHAR(50) NOT NULL,
  Last_Name VARCHAR(50) NOT NULL,
  Gender VARCHAR(5) NOT NULL,
  Date_Of_Birth DATE NOT NULL,
  Phone_Number VARCHAR(15) NOT NULL UNIQUE,
  Street VARCHAR(150),
  City VARCHAR(60),
  Pin_Code CHAR(6),
  Email VARCHAR(100),
  Blood_Group VARCHAR(3),
  Emergency_Contact_Phone VARCHAR(15),
  CHECK (Gender IN ('M','F','Other')),
  CHECK (Blood_Group IS NULL OR Blood_Group IN
    ('A+','A-','B+','B-','AB+','AB-','O+','O-'))
);

CREATE TABLE Appointment (
  Appointment_ID INT AUTO_INCREMENT PRIMARY KEY,
  Patient_ID INT NOT NULL,
  Doctor_ID INT NOT NULL,
  Appointment_Date DATE NOT NULL,
  Appointment_Time TIME NOT NULL,
  Status VARCHAR(10) NOT NULL DEFAULT 'Scheduled',
  Visit_Reason VARCHAR(255),
  Booking_Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (Status IN ('Scheduled','Completed','Cancelled')),
  FOREIGN KEY (Patient_ID) REFERENCES Patient(Patient_ID)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(Doctor_ID)
    ON DELETE RESTRICT ON UPDATE CASCADE,
  INDEX idx_doctor_slot (Doctor_ID, Appointment_Date, Appointment_Time, Status),
  INDEX idx_patient_appointments (Patient_ID, Appointment_Date)
);

CREATE TABLE Medication (
  Medication_ID INT AUTO_INCREMENT PRIMARY KEY,
  Medication_Name VARCHAR(100) NOT NULL UNIQUE,
  Unit_Price DECIMAL(8,2) NOT NULL,
  Stock_Quantity INT NOT NULL DEFAULT 0,
  CHECK (Unit_Price > 0),
  CHECK (Stock_Quantity >= 0)
);

CREATE TABLE Medication_Ingredient (
  Medication_ID INT NOT NULL,
  Ingredient_Name VARCHAR(100) NOT NULL,
  PRIMARY KEY (Medication_ID, Ingredient_Name),
  FOREIGN KEY (Medication_ID) REFERENCES Medication(Medication_ID)
    ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Prescription (
  Prescription_ID INT AUTO_INCREMENT PRIMARY KEY,
  Appointment_ID INT NOT NULL,
  Medication_ID INT NOT NULL,
  Quantity_Prescribed INT NOT NULL,
  Dosage_Instructions VARCHAR(255) NOT NULL,
  Prescribed_Date DATE NOT NULL,
  CHECK (Quantity_Prescribed > 0),
  UNIQUE (Appointment_ID, Medication_ID),
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID)
    ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (Medication_ID) REFERENCES Medication(Medication_ID)
    ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Bill (
  Bill_ID INT AUTO_INCREMENT PRIMARY KEY,
  Appointment_ID INT NOT NULL UNIQUE,
  Consultation_Charge DECIMAL(8,2) NOT NULL,
  Bill_Date DATE NOT NULL,
  Payment_Status VARCHAR(10) NOT NULL DEFAULT 'Pending',
  Payment_Method VARCHAR(10) NULL,
  CHECK (Consultation_Charge >= 0),
  CHECK (Payment_Status IN ('Pending','Paid')),
  CHECK (Payment_Method IS NULL OR Payment_Method IN ('Cash','Card','UPI')),
  CHECK (Payment_Status <> 'Paid' OR Payment_Method IS NOT NULL),
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID)
    ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Appointment_Audit_Log (
  Audit_Log_ID INT AUTO_INCREMENT PRIMARY KEY,
  Appointment_ID INT NOT NULL,
  Old_Status VARCHAR(10) NOT NULL,
  New_Status VARCHAR(10) NOT NULL,
  Changed_Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (Old_Status IN ('Scheduled','Completed','Cancelled')),
  CHECK (New_Status IN ('Scheduled','Completed','Cancelled')),
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID)
    ON DELETE CASCADE ON UPDATE CASCADE
);

DELIMITER //

CREATE TRIGGER trg_appointment_date
BEFORE INSERT ON Appointment
FOR EACH ROW
BEGIN
  IF NEW.Appointment_Date < CURDATE() THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Appointment date cannot be in the past';
  END IF;
END//

CREATE TRIGGER trg_appointment_audit
AFTER UPDATE ON Appointment
FOR EACH ROW
BEGIN
  IF OLD.Status <> NEW.Status THEN
    INSERT INTO Appointment_Audit_Log
      (Appointment_ID, Old_Status, New_Status)
    VALUES (NEW.Appointment_ID, OLD.Status, NEW.Status);
  END IF;
END//

CREATE TRIGGER trg_no_cancelled_bill
BEFORE INSERT ON Bill
FOR EACH ROW
BEGIN
  DECLARE v_status VARCHAR(10);
  SELECT Status INTO v_status
  FROM Appointment
  WHERE Appointment_ID = NEW.Appointment_ID;
  IF v_status = 'Cancelled' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'A cancelled appointment cannot be billed';
  END IF;
END//

CREATE PROCEDURE sp_ExecuteAtomicCheckout(IN p_appointment_id INT)
BEGIN
  DECLARE v_status VARCHAR(10);
  DECLARE v_fee DECIMAL(8,2);
  DECLARE v_age INT;
  DECLARE v_medicine_total DECIMAL(10,2) DEFAULT 0.00;
  DECLARE v_gross DECIMAL(10,2);
  DECLARE v_net DECIMAL(10,2);
  DECLARE v_done INT DEFAULT 0;
  DECLARE v_med_id INT;
  DECLARE v_qty INT;
  DECLARE cur_stock CURSOR FOR
    SELECT Medication_ID, Quantity_Prescribed
    FROM Prescription
    WHERE Appointment_ID = p_appointment_id
    FOR UPDATE;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  SELECT a.Status, d.Consultation_Fee,
         TIMESTAMPDIFF(YEAR, p.Date_Of_Birth, CURDATE())
    INTO v_status, v_fee, v_age
  FROM Appointment a
  JOIN Doctor d ON d.Doctor_ID = a.Doctor_ID
  JOIN Patient p ON p.Patient_ID = a.Patient_ID
  WHERE a.Appointment_ID = p_appointment_id
  FOR UPDATE;

  IF v_status = 'Cancelled' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Cancelled appointment cannot be checked out';
  END IF;

  IF EXISTS (SELECT 1 FROM Bill WHERE Appointment_ID = p_appointment_id) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Bill already exists for this appointment';
  END IF;

  SELECT COALESCE(SUM(pr.Quantity_Prescribed * m.Unit_Price), 0.00)
    INTO v_medicine_total
  FROM Prescription pr
  JOIN Medication m ON m.Medication_ID = pr.Medication_ID
  WHERE pr.Appointment_ID = p_appointment_id;

  IF EXISTS (
    SELECT 1
    FROM Prescription pr
    JOIN Medication m ON m.Medication_ID = pr.Medication_ID
    WHERE pr.Appointment_ID = p_appointment_id
      AND m.Stock_Quantity < pr.Quantity_Prescribed
  ) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Insufficient medication stock';
  END IF;

  UPDATE Medication m
  JOIN Prescription pr ON pr.Medication_ID = m.Medication_ID
  SET m.Stock_Quantity = m.Stock_Quantity - pr.Quantity_Prescribed
  WHERE pr.Appointment_ID = p_appointment_id;

  SET v_gross = v_fee + v_medicine_total;
  SET v_net = IF(v_age >= 50, ROUND(v_gross * 0.90, 2), v_gross);

  UPDATE Appointment
  SET Status = 'Completed'
  WHERE Appointment_ID = p_appointment_id;

  INSERT INTO Bill
    (Appointment_ID, Consultation_Charge, Bill_Date, Payment_Status)
  VALUES
    (p_appointment_id, v_fee, CURDATE(), 'Pending');

  COMMIT;

  SELECT p_appointment_id AS Appointment_ID,
         v_fee AS Consultation_Charge,
         v_medicine_total AS Medication_Charges,
         v_gross AS Gross_Amount,
         IF(v_age >= 50, ROUND(v_gross * 0.10, 2), 0.00) AS Senior_Discount_Amount,
         v_net AS Net_Payable_Amount;
END//

DELIMITER ;

-- Financial summary: derived totals are calculated, not stored in Bill.
CREATE OR REPLACE VIEW vw_Financial_Summary AS
SELECT b.Bill_ID, a.Appointment_ID,
       CONCAT(p.First_Name, ' ', p.Last_Name) AS Patient_Name,
       TIMESTAMPDIFF(YEAR, p.Date_Of_Birth, CURDATE()) AS Current_Age,
       CONCAT(d.First_Name, ' ', d.Last_Name) AS Doctor_Name,
       d.Consultation_Fee AS Consultation_Charge,
       COALESCE(SUM(pr.Quantity_Prescribed * m.Unit_Price), 0.00) AS Medication_Charges,
       d.Consultation_Fee +
         COALESCE(SUM(pr.Quantity_Prescribed * m.Unit_Price), 0.00) AS Gross_Amount,
       CASE WHEN TIMESTAMPDIFF(YEAR, p.Date_Of_Birth, CURDATE()) >= 50
         THEN ROUND((d.Consultation_Fee +
           COALESCE(SUM(pr.Quantity_Prescribed * m.Unit_Price), 0.00)) * 0.10, 2)
         ELSE 0.00 END AS Senior_Discount_Amount,
       ROUND((d.Consultation_Fee +
         COALESCE(SUM(pr.Quantity_Prescribed * m.Unit_Price), 0.00)) *
         CASE WHEN TIMESTAMPDIFF(YEAR, p.Date_Of_Birth, CURDATE()) >= 50
           THEN 0.90 ELSE 1.00 END, 2) AS Net_Payable_Amount,
       b.Payment_Status, b.Payment_Method, b.Bill_Date
FROM Bill b
JOIN Appointment a ON a.Appointment_ID = b.Appointment_ID
JOIN Patient p ON p.Patient_ID = a.Patient_ID
JOIN Doctor d ON d.Doctor_ID = a.Doctor_ID
LEFT JOIN Prescription pr ON pr.Appointment_ID = a.Appointment_ID
LEFT JOIN Medication m ON m.Medication_ID = pr.Medication_ID
GROUP BY b.Bill_ID, a.Appointment_ID, p.First_Name, p.Last_Name,
         p.Date_Of_Birth, d.First_Name, d.Last_Name, d.Consultation_Fee,
         b.Payment_Status, b.Payment_Method, b.Bill_Date;

-- Example analytical queries
SELECT Department_Name, COUNT(*) AS Doctor_Count
FROM Department d
LEFT JOIN Doctor doc ON doc.Department_ID = d.Department_ID
GROUP BY d.Department_ID, d.Department_Name;

SELECT Doctor_ID, Appointment_Date, Appointment_Time, COUNT(*) AS Slot_Count
FROM Appointment
WHERE Status <> 'Cancelled'
GROUP BY Doctor_ID, Appointment_Date, Appointment_Time
HAVING COUNT(*) > 1;

SELECT * FROM vw_Financial_Summary WHERE Payment_Status = 'Pending';

SELECT m.Medication_Name, m.Stock_Quantity
FROM Medication m
WHERE m.Stock_Quantity < 20
ORDER BY m.Stock_Quantity;

-- Add seed data only after creating all tables. Use explicit column lists.
INSERT INTO Department (Department_Name, Floor_Number) VALUES
('Cardiology',2),('Neurology',3),('Orthopedics',1),('Dermatology',4),('Pediatrics',2);

INSERT INTO Doctor
(First_Name,Last_Name,Specialization,Consultation_Fee,Experience_Years,Department_ID)
VALUES
('Aarav','Sharma','Interventional Cardiologist',1200.00,10,1),
('Meera','Nair','Neurologist',1500.00,8,2),
('Vikram','Gill','Orthopedic Surgeon',1000.00,12,3),
('Simran','Kaur','Dermatologist',800.00,6,4),
('Rajesh','Gupta','Pediatrician',900.00,15,5);

INSERT INTO Patient
(First_Name,Last_Name,Gender,Date_Of_Birth,Phone_Number,City)
VALUES
('Rohan','Verma','M','1992-04-10','9876543210','Chandigarh'),
('Ananya','Gupta','F','1998-02-14','9876543211','Mohali'),
('Kabir','Singh','M','1974-05-20','9876543212','Panchkula'),
('Priya','Malhotra','F','1965-08-11','9876543213','Chandigarh');

INSERT INTO Medication (Medication_Name,Unit_Price,Stock_Quantity) VALUES
('Atorvastatin 10mg',15.00,500),
('Paracetamol 650mg',5.00,1000),
('Neurobion Forte',12.00,350),
('Amoxicillin 500mg',22.00,200),
('Derma Cream 30g',120.00,80);
