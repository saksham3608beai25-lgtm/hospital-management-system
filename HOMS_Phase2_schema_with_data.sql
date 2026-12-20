-- =====================================================================
-- HOMS - Phase 2: relational schema + sample data + check queries
-- Course 24CSE0209 | Saksham Sharma | 2510993608 | Section G16
-- Run the whole file in MySQL Workbench / VS Code MySQL extension.
-- =====================================================================
DROP DATABASE IF EXISTS HOMS_24CSE0209;
CREATE DATABASE HOMS_24CSE0209;
USE HOMS_24CSE0209;

CREATE TABLE Department (
    Department_ID    INT AUTO_INCREMENT PRIMARY KEY,
    Department_Name  VARCHAR(100) NOT NULL UNIQUE,
    Floor_Number     TINYINT NOT NULL,
    CONSTRAINT chk_floor CHECK (Floor_Number BETWEEN 1 AND 10)
);

CREATE TABLE Department_Specialization (
    Department_ID       INT NOT NULL,
    Specialization_Name VARCHAR(100) NOT NULL,
    PRIMARY KEY (Department_ID, Specialization_Name),
    CONSTRAINT fk_ds_dept FOREIGN KEY (Department_ID)
        REFERENCES Department(Department_ID) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Doctor (
    Doctor_ID         INT AUTO_INCREMENT PRIMARY KEY,
    First_Name        VARCHAR(50)  NOT NULL,
    Last_Name         VARCHAR(50)  NOT NULL,
    Specialization    VARCHAR(100) NOT NULL,
    Consultation_Fee  DECIMAL(8,2) NOT NULL,
    Experience_Years  TINYINT NULL,
    Department_ID     INT NOT NULL,
    CONSTRAINT chk_fee CHECK (Consultation_Fee >= 300.00),
    CONSTRAINT chk_exp CHECK (Experience_Years IS NULL OR Experience_Years >= 0),
    CONSTRAINT fk_doc_dept FOREIGN KEY (Department_ID)
        REFERENCES Department(Department_ID) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Doctor_Qualification (
    Doctor_ID   INT NOT NULL,
    Degree_Name VARCHAR(100) NOT NULL,
    PRIMARY KEY (Doctor_ID, Degree_Name),
    CONSTRAINT fk_dq_doc FOREIGN KEY (Doctor_ID)
        REFERENCES Doctor(Doctor_ID) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Patient (
    Patient_ID               INT AUTO_INCREMENT PRIMARY KEY,
    First_Name               VARCHAR(50)  NOT NULL,
    Last_Name                VARCHAR(50)  NOT NULL,
    Gender                   VARCHAR(5)   NOT NULL,
    Date_Of_Birth            DATE NOT NULL,
    Phone_Number             VARCHAR(15)  NOT NULL UNIQUE,
    Street                   VARCHAR(150) NULL,
    City                     VARCHAR(60)  NULL,
    Pin_Code                 CHAR(6)      NULL,
    Email                    VARCHAR(100) NULL,
    Blood_Group              VARCHAR(3)   NULL,
    Emergency_Contact_Phone  VARCHAR(15)  NULL,
    CONSTRAINT chk_gender CHECK (Gender IN ('M','F','Other')),
    CONSTRAINT chk_blood  CHECK (Blood_Group IS NULL OR Blood_Group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-'))
);

CREATE TABLE Appointment (
    Appointment_ID     INT AUTO_INCREMENT PRIMARY KEY,
    Patient_ID         INT NOT NULL,
    Doctor_ID          INT NOT NULL,
    Appointment_Date   DATE NOT NULL,
    Appointment_Time   TIME NOT NULL,
    Status             VARCHAR(10) NOT NULL DEFAULT 'Scheduled',
    Visit_Reason       VARCHAR(255) NULL,
    Booking_Timestamp  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_appt_status CHECK (Status IN ('Scheduled','Completed','Cancelled')),
    CONSTRAINT fk_appt_pat FOREIGN KEY (Patient_ID)
        REFERENCES Patient(Patient_ID) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_appt_doc FOREIGN KEY (Doctor_ID)
        REFERENCES Doctor(Doctor_ID) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Medication (
    Medication_ID    INT AUTO_INCREMENT PRIMARY KEY,
    Medication_Name  VARCHAR(100) NOT NULL UNIQUE,
    Unit_Price       DECIMAL(8,2) NOT NULL,
    Stock_Quantity   INT NOT NULL DEFAULT 0,
    CONSTRAINT chk_price CHECK (Unit_Price > 0),
    CONSTRAINT chk_stock CHECK (Stock_Quantity >= 0)
);

CREATE TABLE Medication_Ingredient (
    Medication_ID   INT NOT NULL,
    Ingredient_Name VARCHAR(100) NOT NULL,
    PRIMARY KEY (Medication_ID, Ingredient_Name),
    CONSTRAINT fk_mi_med FOREIGN KEY (Medication_ID)
        REFERENCES Medication(Medication_ID) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE Prescription (
    Prescription_ID      INT AUTO_INCREMENT PRIMARY KEY,
    Appointment_ID       INT NOT NULL,
    Medication_ID        INT NOT NULL,
    Quantity_Prescribed  INT NOT NULL,
    Dosage_Instructions  VARCHAR(255) NOT NULL,
    Prescribed_Date      DATE NOT NULL,
    CONSTRAINT uq_pres_appt_med UNIQUE (Appointment_ID, Medication_ID),
    CONSTRAINT chk_qty CHECK (Quantity_Prescribed > 0),
    CONSTRAINT fk_pres_appt FOREIGN KEY (Appointment_ID)
        REFERENCES Appointment(Appointment_ID) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_pres_med FOREIGN KEY (Medication_ID)
        REFERENCES Medication(Medication_ID) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Bill (
    Bill_ID              INT AUTO_INCREMENT PRIMARY KEY,
    Appointment_ID       INT NOT NULL UNIQUE,
    Consultation_Charge  DECIMAL(8,2) NOT NULL,
    Bill_Date            DATE NOT NULL,
    Payment_Status       VARCHAR(10) NOT NULL DEFAULT 'Pending',
    Payment_Method       VARCHAR(10) NULL,
    CONSTRAINT chk_charge CHECK (Consultation_Charge >= 0),
    CONSTRAINT chk_paystatus CHECK (Payment_Status IN ('Pending','Paid')),
    CONSTRAINT chk_paymethod CHECK (Payment_Method IS NULL OR Payment_Method IN ('Cash','Card','UPI')),
    CONSTRAINT chk_paid_has_method CHECK (Payment_Status = 'Pending' OR Payment_Method IS NOT NULL),
    CONSTRAINT fk_bill_appt FOREIGN KEY (Appointment_ID)
        REFERENCES Appointment(Appointment_ID) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE Appointment_Audit_Log (
    Audit_Log_ID       INT AUTO_INCREMENT PRIMARY KEY,
    Appointment_ID     INT NOT NULL,
    Old_Status         VARCHAR(10) NOT NULL,
    New_Status         VARCHAR(10) NOT NULL,
    Changed_Timestamp  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_old CHECK (Old_Status IN ('Scheduled','Completed','Cancelled')),
    CONSTRAINT chk_new CHECK (New_Status IN ('Scheduled','Completed','Cancelled')),
    CONSTRAINT fk_audit_appt FOREIGN KEY (Appointment_ID)
        REFERENCES Appointment(Appointment_ID) ON DELETE CASCADE ON UPDATE CASCADE
);

-- =============== PART B: SAMPLE DATA ==================================
INSERT INTO Department (Department_Name, Floor_Number) VALUES
 ('Cardiology',2), ('Neurology',3), ('Orthopedics',1), ('Dermatology',4), ('Pediatrics',2);

INSERT INTO Department_Specialization VALUES
 (1,'Interventional Cardiology'), (1,'Cardiac Electrophysiology'),
 (2,'Neurology'), (2,'Stroke Medicine'),
 (3,'Joint Replacement'), (3,'Spine Surgery'),
 (4,'Clinical Dermatology'), (5,'General Pediatrics');

INSERT INTO Doctor (First_Name, Last_Name, Specialization, Consultation_Fee, Experience_Years, Department_ID) VALUES
 ('Aarav','Sharma','Interventional Cardiology',1200.00,15,1),
 ('Meera','Nair','Neurology',1500.00,12,2),
 ('Vikram','Gill','Joint Replacement',1000.00,9,3),
 ('Simran','Kaur','Clinical Dermatology',800.00,7,4),
 ('Rajesh','Gupta','General Pediatrics',900.00,10,5);

INSERT INTO Doctor_Qualification VALUES
 (1,'MBBS'),(1,'MD'),(1,'DM Cardiology'),(2,'MBBS'),(2,'DM Neurology'),
 (3,'MBBS'),(3,'MS Orthopedics'),(4,'MBBS'),(4,'MD Dermatology'),
 (5,'MBBS'),(5,'MD Pediatrics');

INSERT INTO Patient (First_Name, Last_Name, Gender, Date_Of_Birth, Phone_Number, Street, City, Pin_Code, Email, Blood_Group, Emergency_Contact_Phone) VALUES
 ('Rohan','Verma','M','1992-05-14','9876543210','Sector 17','Chandigarh','160017','rohan.verma@example.com','B+','9876500001'),
 ('Ananya','Gupta','F','1998-08-21','9876543211','Phase 5','Mohali','160055',NULL,'O+',NULL),
 ('Kabir','Singh','M','1974-03-09','9876543212','Sector 9','Panchkula','134109',NULL,'A+','9876500003'),
 ('Priya','Malhotra','F','1965-07-30','9876543213','Sector 22','Chandigarh','160022',NULL,'AB+',NULL),
 ('Devansh','Joshi','M','2007-01-18','9876543214','VIP Road','Zirakpur','140603',NULL,'O-',NULL),
 ('Sunita','Devi','F','1958-02-11','9876543215','Sector 35','Chandigarh','160035',NULL,'B-','9876500006');

INSERT INTO Medication (Medication_Name, Unit_Price, Stock_Quantity) VALUES
 ('Atorvastatin 10mg',15.00,500), ('Paracetamol 650mg',5.00,1000), ('Neurobion Forte',12.00,350),
 ('Amoxicillin 500mg',22.00,200), ('Derma Cream 30g',120.00,80);

INSERT INTO Medication_Ingredient VALUES
 (1,'Atorvastatin calcium'), (2,'Paracetamol'), (3,'Vitamin B1'), (3,'Vitamin B6'), (3,'Vitamin B12'),
 (4,'Amoxicillin trihydrate'), (5,'Clobetasol propionate');

INSERT INTO Appointment (Patient_ID, Doctor_ID, Appointment_Date, Appointment_Time, Status, Visit_Reason) VALUES
 (1,1,'2026-11-10','10:00:00','Completed','Chest pain follow-up'),
 (2,2,'2026-11-12','11:30:00','Completed','Recurring headache'),
 (3,1,'2026-11-15','09:30:00','Completed','Cholesterol review'),
 (4,3,'2026-11-18','14:00:00','Scheduled','Knee pain'),
 (5,4,'2026-11-20','16:00:00','Cancelled','Skin allergy'),
 (6,1,'2026-11-22','10:30:00','Completed','Routine heart check');

INSERT INTO Prescription (Appointment_ID, Medication_ID, Quantity_Prescribed, Dosage_Instructions, Prescribed_Date) VALUES
 (1,1,30,'1 tablet at night for 30 days','2026-11-10'),
 (1,2,10,'1 tablet when fever, maximum 3 per day','2026-11-10'),
 (2,3,30,'1 tablet daily after breakfast','2026-11-12'),
 (3,1,15,'1 tablet at night for 15 days','2026-11-15'),
 (6,1,30,'1 tablet at night for 30 days','2026-11-22');

INSERT INTO Bill (Appointment_ID, Consultation_Charge, Bill_Date, Payment_Status, Payment_Method) VALUES
 (1,1200.00,'2026-11-10','Paid','Cash'),
 (2,1500.00,'2026-11-12','Paid','UPI'),
 (3,1200.00,'2026-11-15','Pending',NULL),
 (6,1200.00,'2026-11-22','Pending',NULL);

-- =============== CHECK QUERIES ========================================
SHOW TABLES;

-- Appointments with patient, doctor and department (3 tables joined)
SELECT a.Appointment_ID, CONCAT(p.First_Name,' ',p.Last_Name) AS Patient,
       CONCAT('Dr. ',d.First_Name,' ',d.Last_Name) AS Doctor,
       dep.Department_Name, a.Appointment_Date, a.Status
FROM Appointment a
JOIN Patient p   ON p.Patient_ID = a.Patient_ID
JOIN Doctor d    ON d.Doctor_ID = a.Doctor_ID
JOIN Department dep ON dep.Department_ID = d.Department_ID
ORDER BY a.Appointment_ID;

-- Prescriptions with medicine names and line cost (computed, not stored)
SELECT pr.Prescription_ID, pr.Appointment_ID, m.Medication_Name,
       pr.Quantity_Prescribed, pr.Quantity_Prescribed * m.Unit_Price AS Line_Medication_Cost
FROM Prescription pr JOIN Medication m ON m.Medication_ID = pr.Medication_ID;
