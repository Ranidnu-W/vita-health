-- Author: Deyon Wijewardana
-- Project: Vita Health, CS-UY 3083
-- Milestone 3: database setup, table definitions (DDL)
--
-- Creates the 15 tables from the Milestone 1 schema.
-- Only the structure is here. Sample data goes in seed_data.sql,
-- and triggers/procedures/functions go in advanced.sql.
--
-- How to run: in phpMyAdmin, select the project database and import this file.
-- The files never name the database, so they work in any database you select
-- (vita_health locally, railway on the hosted server).
-- It is safe to re-import any time; it drops the old tables first.

-- Drop in REVERSE creation order, so no table is dropped while another still references it.
DROP TABLE IF EXISTS Account;          -- references Patient and Doctor, so it goes first
DROP TABLE IF EXISTS Prescription;
DROP TABLE IF EXISTS Payment;
DROP TABLE IF EXISTS Record;
DROP TABLE IF EXISTS CarePacket;
DROP TABLE IF EXISTS Appointment;
DROP TABLE IF EXISTS DoctorInsurancePlan;
DROP TABLE IF EXISTS Insurance;
DROP TABLE IF EXISTS Plan_coverage;
DROP TABLE IF EXISTS Doctor;
DROP TABLE IF EXISTS PatientAllergy;
DROP TABLE IF EXISTS Pharmacy;
DROP TABLE IF EXISTS Plan_type;
DROP TABLE IF EXISTS Hospital;
DROP TABLE IF EXISTS Allergy;
DROP TABLE IF EXISTS Patient;


-- =====================================================================
-- Step 1: tables with no foreign keys
-- =====================================================================

-- Patient(patient_id, first_name, last_name, date_of_birth, gender, phone, email)
CREATE TABLE Patient (
    patient_id INT AUTO_INCREMENT,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    date_of_birth DATE NOT NULL,
    gender VARCHAR(20),
    phone VARCHAR(20),
    email VARCHAR(100) NOT NULL,          -- patients sign in with their email
    CONSTRAINT patient_patient_id_pk PRIMARY KEY (patient_id),
    CONSTRAINT patient_email_uk UNIQUE (email)
);

-- Allergy(allergy_id, name, type)
CREATE TABLE Allergy (
    allergy_id INT AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(30),                     -- Food, Drug, Environmental
    CONSTRAINT allergy_allergy_id_pk PRIMARY KEY (allergy_id),
    CONSTRAINT allergy_name_uk UNIQUE (name)
);

-- Hospital(hospital_id, name, address, city, state, phone, capacity, type)
CREATE TABLE Hospital (
    hospital_id INT AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    address VARCHAR(255),
    city VARCHAR(50),
    state CHAR(2),                        -- two-letter code, e.g. 'NY'
    phone VARCHAR(20),
    capacity INT,                         -- number of beds
    type VARCHAR(30),                     -- General, Teaching, Specialty
    CONSTRAINT hospital_hospital_id_pk PRIMARY KEY (hospital_id)
);

-- Plan_type(plan_type_id, provider_name, phone)
CREATE TABLE Plan_type (
    plan_type_id INT AUTO_INCREMENT,
    provider_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    CONSTRAINT plan_type_plan_type_id_pk PRIMARY KEY (plan_type_id)
);

-- Pharmacy(pharmacy_id, name, address, city, state, license_no, hours, phone)
CREATE TABLE Pharmacy (
    pharmacy_id INT AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL,
    address VARCHAR(255),
    city VARCHAR(50),
    state CHAR(2),
    license_no VARCHAR(20) NOT NULL,
    hours VARCHAR(50),                    -- e.g. 'Mon-Fri 9AM-9PM'
    phone VARCHAR(20),
    CONSTRAINT pharmacy_pharmacy_id_pk PRIMARY KEY (pharmacy_id),
    CONSTRAINT pharmacy_license_no_uk UNIQUE (license_no)
);


-- =====================================================================
-- Step 2: tables that reference step 1 only
-- =====================================================================

-- PatientAllergy(@patient_id, @allergy_id, severity, reaction)
-- BR 4: a patient can have many allergies, and each patient-allergy pair is listed once.
CREATE TABLE PatientAllergy (
    patient_id INT,
    allergy_id INT,
    severity VARCHAR(20) NOT NULL,        -- Mild, Moderate, Severe
    reaction VARCHAR(255),
    -- composite primary key: the pair together is unique
    CONSTRAINT patientallergy_pk PRIMARY KEY (patient_id, allergy_id),
    CONSTRAINT patientallergy_patient_id_fk FOREIGN KEY (patient_id) REFERENCES Patient(patient_id),
    CONSTRAINT patientallergy_allergy_id_fk FOREIGN KEY (allergy_id) REFERENCES Allergy(allergy_id)
);

-- Doctor(doctor_id, @hospital_id, first_name, last_name, email, phone, specialty, license_no)
-- BR 2: every doctor works at exactly one hospital (hospital_id is NOT NULL).
CREATE TABLE Doctor (
    doctor_id INT AUTO_INCREMENT,
    hospital_id INT NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    specialty VARCHAR(50) NOT NULL,       -- used to match patients to doctors (BR 11)
    license_no VARCHAR(20) NOT NULL,
    CONSTRAINT doctor_doctor_id_pk PRIMARY KEY (doctor_id),
    CONSTRAINT doctor_email_uk UNIQUE (email),
    CONSTRAINT doctor_license_no_uk UNIQUE (license_no),
    CONSTRAINT doctor_hospital_id_fk FOREIGN KEY (hospital_id) REFERENCES Hospital(hospital_id)
);

-- Plan_coverage(coverage_id, @plan_type_id, coverage_type, description, coverage_percent)
-- BR 6: the 0-100 range on coverage_percent is left for the advanced commands (CHECK).
CREATE TABLE Plan_coverage (
    coverage_id INT AUTO_INCREMENT,
    plan_type_id INT NOT NULL,
    coverage_type VARCHAR(50) NOT NULL,   -- Primary Care, Specialist, Prescription
    description VARCHAR(255),
    coverage_percent DECIMAL(5,2) NOT NULL,
    CONSTRAINT plan_coverage_coverage_id_pk PRIMARY KEY (coverage_id),
    CONSTRAINT plan_coverage_plan_type_id_fk FOREIGN KEY (plan_type_id) REFERENCES Plan_type(plan_type_id)
);

-- Insurance(insurance_id, @patient_id, @plan_type_id, policy_no, start_date, end_date)
-- BR 5: each insurance policy belongs to one patient and one plan type.
CREATE TABLE Insurance (
    insurance_id INT AUTO_INCREMENT,
    patient_id INT NOT NULL,
    plan_type_id INT NOT NULL,
    policy_no VARCHAR(30) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE,                        -- NULL = no end date yet
    CONSTRAINT insurance_insurance_id_pk PRIMARY KEY (insurance_id),
    CONSTRAINT insurance_patient_id_fk FOREIGN KEY (patient_id) REFERENCES Patient(patient_id),
    CONSTRAINT insurance_plan_type_id_fk FOREIGN KEY (plan_type_id) REFERENCES Plan_type(plan_type_id)
);


-- =====================================================================
-- Step 3: tables that reference Doctor
-- =====================================================================

-- DoctorInsurancePlan(@doctor_id, @plan_type_id)
-- BR 11: which insurance plans each doctor accepts (in-network).
CREATE TABLE DoctorInsurancePlan (
    doctor_id INT,
    plan_type_id INT,
    CONSTRAINT doctorinsuranceplan_pk PRIMARY KEY (doctor_id, plan_type_id),
    CONSTRAINT doctorinsuranceplan_doctor_id_fk FOREIGN KEY (doctor_id) REFERENCES Doctor(doctor_id),
    CONSTRAINT doctorinsuranceplan_plan_type_id_fk FOREIGN KEY (plan_type_id) REFERENCES Plan_type(plan_type_id)
);

-- Appointment(appointment_id, @patient_id, @doctor_id, date, time, reason, status)
-- BR 1, 3: every appointment has one patient and one doctor.
-- BR 10: a doctor cannot be booked twice at the same date and time.
CREATE TABLE Appointment (
    appointment_id INT AUTO_INCREMENT,
    patient_id INT NOT NULL,
    doctor_id INT NOT NULL,
    date DATE NOT NULL,
    time TIME NOT NULL,
    reason VARCHAR(255),
    status VARCHAR(20) NOT NULL DEFAULT 'Scheduled',   -- Scheduled, Completed, Cancelled
    -- 1 for an active appointment, NULL once it is cancelled (set by the database, never inserted).
    -- A UNIQUE key allows any number of NULLs, so a cancelled appointment no longer blocks its slot.
    active_flag TINYINT GENERATED ALWAYS AS (IF(status = 'Cancelled', NULL, 1)) STORED,
    CONSTRAINT appointment_appointment_id_pk PRIMARY KEY (appointment_id),
    -- A doctor can have only one active (non-cancelled) appointment per date and time.
    CONSTRAINT appointment_doctor_date_time_uk UNIQUE (doctor_id, date, time, active_flag),
    CONSTRAINT appointment_patient_id_fk FOREIGN KEY (patient_id) REFERENCES Patient(patient_id),
    CONSTRAINT appointment_doctor_id_fk FOREIGN KEY (doctor_id) REFERENCES Doctor(doctor_id)
);


-- =====================================================================
-- Step 4: tables that reference Appointment
-- =====================================================================

-- CarePacket(packet_id, @appointment_id, symptoms, ai_summary, urgency_level, created_at)
-- BR 12: an appointment has zero or one care packet (UNIQUE on appointment_id).
CREATE TABLE CarePacket (
    packet_id INT AUTO_INCREMENT,
    appointment_id INT NOT NULL,
    symptoms TEXT NOT NULL,
    ai_summary TEXT,
    urgency_level VARCHAR(20) NOT NULL,   -- Routine, Priority
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT carepacket_packet_id_pk PRIMARY KEY (packet_id),
    CONSTRAINT carepacket_appointment_id_uk UNIQUE (appointment_id),
    CONSTRAINT carepacket_appointment_id_fk FOREIGN KEY (appointment_id) REFERENCES Appointment(appointment_id)
);

-- Record(record_id, @appointment_id, diagnosis, treatment, notes)
-- BR 7: one medical record per appointment.
CREATE TABLE Record (
    record_id INT AUTO_INCREMENT,
    appointment_id INT NOT NULL,
    diagnosis VARCHAR(255) NOT NULL,
    treatment VARCHAR(255),
    notes TEXT,
    CONSTRAINT record_record_id_pk PRIMARY KEY (record_id),
    CONSTRAINT record_appointment_id_uk UNIQUE (appointment_id),
    CONSTRAINT record_appointment_id_fk FOREIGN KEY (appointment_id) REFERENCES Appointment(appointment_id)
);

-- Payment(payment_id, @appointment_id, @insurance_id, amount, date, method, status)
-- BR 9: insurance_id is NULL for self-pay. The rule that the insurance must belong to the
-- appointment's patient needs a trigger, so it is left for advanced.sql.
CREATE TABLE Payment (
    payment_id INT AUTO_INCREMENT,
    appointment_id INT NOT NULL,
    insurance_id INT,
    amount DECIMAL(10,2) NOT NULL,
    date DATE NOT NULL,
    method VARCHAR(20) NOT NULL,          -- Card, Cash, HSA, Insurance
    status VARCHAR(20) NOT NULL DEFAULT 'Pending',     -- Pending, Paid, Failed
    CONSTRAINT payment_payment_id_pk PRIMARY KEY (payment_id),
    CONSTRAINT payment_appointment_id_fk FOREIGN KEY (appointment_id) REFERENCES Appointment(appointment_id),
    CONSTRAINT payment_insurance_id_fk FOREIGN KEY (insurance_id) REFERENCES Insurance(insurance_id)
);


-- =====================================================================
-- Step 5: tables that reference Record
-- =====================================================================

-- Prescription(prescription_id, @record_id, @pharmacy_id, medication_name, dosage, frequency)
-- BR 8: each prescription comes from one record and is filled at one pharmacy.
CREATE TABLE Prescription (
    prescription_id INT AUTO_INCREMENT,
    record_id INT NOT NULL,
    pharmacy_id INT NOT NULL,
    medication_name VARCHAR(100) NOT NULL,
    dosage VARCHAR(50) NOT NULL,          -- e.g. '500 mg'
    frequency VARCHAR(50) NOT NULL,       -- e.g. 'Twice daily'
    CONSTRAINT prescription_prescription_id_pk PRIMARY KEY (prescription_id),
    CONSTRAINT prescription_record_id_fk FOREIGN KEY (record_id) REFERENCES Record(record_id),
    CONSTRAINT prescription_pharmacy_id_fk FOREIGN KEY (pharmacy_id) REFERENCES Pharmacy(pharmacy_id)
);


-- =====================================================================

-- Account(account_id, role, @patient_id, @doctor_id, password_hash, failed_logins, locked_until, last_login, created_at)
-- Milestone 4 (application security): login credentials for patients and doctors.
-- The email used to sign in stays in Patient.email / Doctor.email, so it is not stored twice.
-- Each account belongs to exactly one patient or exactly one doctor, matching its role.
-- password_hash holds a salted scrypt hash made by the Flask app; plain passwords are never stored.
CREATE TABLE Account (
    account_id INT AUTO_INCREMENT,
    role VARCHAR(10) NOT NULL,            -- patient, doctor
    patient_id INT,
    doctor_id INT,
    password_hash VARCHAR(255) NOT NULL,
    failed_logins INT NOT NULL DEFAULT 0, -- reset to 0 after a successful login
    locked_until DATETIME,                -- set after too many failed logins
    last_login DATETIME,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT account_account_id_pk PRIMARY KEY (account_id),
    CONSTRAINT account_patient_id_uk UNIQUE (patient_id),
    CONSTRAINT account_doctor_id_uk UNIQUE (doctor_id),
    CONSTRAINT account_patient_id_fk FOREIGN KEY (patient_id) REFERENCES Patient(patient_id),
    CONSTRAINT account_doctor_id_fk FOREIGN KEY (doctor_id) REFERENCES Doctor(doctor_id),
    CONSTRAINT account_role_ck CHECK (
        (role = 'patient' AND patient_id IS NOT NULL AND doctor_id IS NULL) OR
        (role = 'doctor'  AND doctor_id  IS NOT NULL AND patient_id IS NULL)
    )
);
