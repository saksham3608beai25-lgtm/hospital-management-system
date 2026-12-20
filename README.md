# 🏥 Multi-Specialty Hospital Information & Operational Management System (HOMS)

**Course:** Database Management System (24CSE0209)  
**University:** Chitkara University  
**Project Type:** DBMS Group Project  
**Technology:** MySQL  

---

## 1. Project Abstract

The Multi-Specialty Hospital Information & Operational Management System (HOMS) is a database management project developed to simplify and organize hospital operations. Traditional hospital management often involves manual record-keeping, which can lead to data duplication, errors, delays, and difficulties in accessing patient information. HOMS addresses these challenges through a centralized MySQL database that efficiently manages hospital departments, doctors, patients, appointments, prescriptions, medications, and billing records. Its key features include appointment management, doctor and patient record maintenance, medication stock tracking, prescription management, automated billing calculations, and a senior citizen discount facility. The system also uses primary keys, foreign keys, constraints, stored procedures, functions, cursors, and triggers to maintain data integrity and automate important operations. Overall, HOMS aims to improve efficiency, accuracy, organization, and reliability in hospital administration.

---

## 2. Project Objectives

The main objectives of this project are:

- To develop a centralized database for hospital management.
- To maintain organized records of doctors, patients, and departments.
- To manage patient appointments and their statuses.
- To maintain prescription and medication information.
- To monitor medicine prices and available stock.
- To manage hospital billing and payment records.
- To implement database constraints to maintain data accuracy.
- To automate important operations using stored procedures, functions, and triggers.
- To maintain appointment status history through audit logs.
- To reduce manual record-keeping and data duplication.

---

## 3. Modules and Features

### A. Department Management
- Stores department details.
- Maintains department names and floor numbers.
- Supports multiple specializations for departments.

### B. Doctor Management
- Stores doctor information.
- Maintains doctor specialization and experience.
- Records consultation fees.
- Stores multiple qualifications for doctors.

### C. Patient Management
- Maintains patient personal information.
- Stores contact details, address, and blood group.
- Maintains emergency contact information.

### D. Appointment Management
- Books appointments between patients and doctors.
- Stores appointment date and time.
- Maintains Scheduled, Completed, and Cancelled statuses.
- Supports appointment status tracking.

### E. Medication Management
- Stores medication names and prices.
- Maintains available medicine stock.
- Stores medication ingredients.
- Supports stock monitoring and restocking.

### F. Prescription Management
- Connects prescriptions with appointments and medications.
- Stores prescribed quantities.
- Maintains dosage instructions and prescription dates.

### G. Billing and Payment Management
- Generates billing records for appointments.
- Maintains consultation charges.
- Tracks Pending and Paid payment statuses.
- Supports Cash, Card, and UPI payment methods.
- Includes a 10% senior citizen discount for patients aged 50 or above.

### H. Appointment Audit Management
- Records appointment status changes.
- Stores old and new appointment statuses.
- Maintains timestamps for status updates.

---

## 4. Database Design

The project uses a relational database named:

`Hospital_Management_24CSE0209`

It contains 11 main tables:

1. Department
2. Department_Specialization
3. Doctor
4. Doctor_Qualification
5. Patient
6. Appointment
7. Medication
8. Medication_Ingredient
9. Prescription
10. Bill
11. Appointment_Audit_Log

The database uses primary keys and foreign keys to establish relationships between tables and maintain referential integrity.

---

## 5. DBMS Concepts Implemented

The following DBMS concepts are included in the project:

- **ER Diagram:** Represents entities, attributes, and relationships.
- **Normalization:** Database structure designed to reduce redundancy and support 3NF.
- **Primary Key (PK):** Uniquely identifies records.
- **Foreign Key (FK):** Maintains relationships between tables.
- **CHECK Constraints:** Enforces valid data values.
- **UNIQUE Constraints:** Prevents duplicate entries.
- **Joins and Subqueries:** Used to retrieve related information.
- **Views:** Used for financial summaries and calculated billing information.
- **Stored Procedures:** Automates database operations.
- **Functions:** Calculates patient age and net bill amounts.
- **Triggers:** Supports appointment validation and audit logging.
- **Cursors:** Processes department revenue and low-stock reports.
- **Transactions:** Supports reliable operations using COMMIT and ROLLBACK.

---

## 6. Technologies Used

| Technology | Purpose |
|---|---|
| MySQL | Relational Database Management System |
| MySQL Workbench | Database development and execution |
| SQL | Database queries and operations |
| GitHub | Source code hosting and version control |
| PDF | Project documentation |

---

## 7. Project Files and Structure

The repository contains the following project files:

### Documentation
- `HOMS_Phase1_Case_Study.pdf`
- `HOMS_Phase2_ER_Model_and_Schema.pdf`
- `HOMS_Phase3.pdf`
- `HOMS_Phase4_Submission_Report.pdf`

### SQL Source Code
- `HOMS_Phase2_schema_with_data.sql`
- `HOMS_Phase3_Corrected_MySQL (1).sql`
- `HOMS_Phase4_Applied_Stored_Programs.sql`

These files contain the database schema, sample data, SQL implementation, and advanced stored programs for the project phases.

---

## 8. Instructions to Execute SQL Scripts

Follow these steps to execute the project:

1. Install MySQL Server on your computer.
2. Install and open MySQL Workbench.
3. Connect to your local MySQL server.
4. Download the SQL files from this GitHub repository.
5. Open the Phase 2 SQL script in MySQL Workbench.
6. Execute the schema and sample data script.
7. Open the Phase 3 SQL script and execute the relevant implementation.
8. Open the Phase 4 SQL script after the Phase 3 database objects are available.
9. Execute the stored procedures, functions, triggers, and cursor programs.
10. Verify the created tables using `SHOW TABLES;`.
11. Test the queries and database operations.
12. Check the output of views, procedures, and functions.

**Note:** Execute scripts in the correct dependency order. If a script recreates tables or database objects already created by an earlier script, use a fresh database or avoid executing duplicate definitions. Phase 4 requires the Phase 3 schema and financial view.

---

## 9. Expected Outcomes

After successful implementation, the system is expected to:

- Maintain organized hospital records.
- Improve patient and doctor information management.
- Support appointment scheduling and tracking.
- Maintain prescription and medication records.
- Support hospital billing and payment management.
- Reduce data redundancy through normalization.
- Maintain data integrity through constraints.
- Automate selected database operations.
- Provide useful reports through SQL queries and cursors.

---

## 10. Project Limitations

- The project focuses on database management rather than a complete graphical hospital application.
- It uses MySQL for data storage and processing.
- Database operations require a working MySQL environment.
- Some advanced operations depend on successful execution of the required stored programs and triggers.

---

## 11. Conclusion

The Multi-Specialty Hospital Information & Operational Management System demonstrates the practical application of relational database concepts in healthcare management. It integrates different hospital operations into a structured database and uses SQL features to maintain data integrity, reduce redundancy, and automate selected tasks. The project provides practical experience in database design, normalization, relationships, constraints, queries, views, stored procedures, functions, triggers, cursors, and transaction management.

---

## 12. Project Repository

**GitHub Repository:**  
https://github.com/saksham3608beai25-lgtm/hospital-management-system

This repository contains the project documentation and SQL source files for all submitted phases.
