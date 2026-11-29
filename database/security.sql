-- Author: Anu Nyamdorj
-- Project: Vita Health, CS-UY 3083
-- Milestone 4: database-level security (users, roles and privileges)
--
-- Every part of the app connects to MySQL as its own user, and each user can
-- only touch the tables and columns that part of the app needs:
--
--   vita_auth     login and signup pages: the Account table, and just enough of
--                 Patient and Doctor to find who is signing in
--   vita_patient  patient pages: reads the patient's own data, edits profile,
--                 insurance and allergies, cancels appointments, pays bills.
--                 No access to Account, and cannot see doctors' license numbers
--   vita_doctor   doctor pages: reads patient charts and care packets, writes
--                 records and prescriptions. No access to Account or Payment
--   vita_chat     AI chat: EXECUTE on its five stored procedures only. Those
--                 grants are at the end of chat_procedures.sql
--
-- Developers get MySQL roles instead of the root account:
--
--   vita_dev_admin      full control of vita_health, including GRANT (hosting
--                       and security owners)
--   vita_dev_developer  read and write data, create and change procedures,
--                       functions and triggers, but cannot change tables or grant
--   vita_dev_readonly   SELECT only, for checking data while building pages
--
-- Run order: schema.sql, seed_data.sql, seed_accounts.sql, advanced.sql,
-- security.sql, chat_procedures.sql. Run this file as an admin account
-- (root locally, or the hosted server's admin user).
--
-- The passwords below are placeholders. Before using this on the hosted
-- server, replace every 'CHANGE_ME_...' value, and put the real ones only in
-- each person's .env file, never in the repo.

USE vita_health;

-- =====================================================================
-- Application users
-- =====================================================================
-- '%' lets the app connect from any machine, which we need because the
-- database is hosted and each of us runs the website locally.

CREATE USER IF NOT EXISTS 'vita_auth'@'%'    IDENTIFIED BY 'CHANGE_ME_auth';
CREATE USER IF NOT EXISTS 'vita_patient'@'%' IDENTIFIED BY 'CHANGE_ME_patient';
CREATE USER IF NOT EXISTS 'vita_doctor'@'%'  IDENTIFIED BY 'CHANGE_ME_doctor';
CREATE USER IF NOT EXISTS 'vita_chat'@'%'    IDENTIFIED BY 'CHANGE_ME_chat';

-- Start from nothing, so running this file again never leaves old privileges behind.
REVOKE ALL PRIVILEGES, GRANT OPTION FROM 'vita_auth'@'%', 'vita_patient'@'%', 'vita_doctor'@'%', 'vita_chat'@'%';


-- vita_auth: login, signup, logout ------------------------------------
-- Reads and writes accounts (password hash, failed logins, lockout).
GRANT SELECT, INSERT, UPDATE ON vita_health.Account TO 'vita_auth'@'%';
-- Patient signup creates the Patient row; login looks patients up by email.
GRANT SELECT (patient_id, first_name, last_name, email),
      INSERT (first_name, last_name, date_of_birth, gender, phone, email)
      ON vita_health.Patient TO 'vita_auth'@'%';
-- Doctors are added by the hospital, not by signup. A doctor activates their
-- account by matching their email and license number, so vita_auth can read
-- those columns but cannot add or change doctors.
GRANT SELECT (doctor_id, first_name, last_name, email, license_no)
      ON vita_health.Doctor TO 'vita_auth'@'%';


-- vita_patient: patient pages -----------------------------------------
-- Profile: read all of it, change contact details only.
GRANT SELECT ON vita_health.Patient TO 'vita_patient'@'%';
GRANT UPDATE (first_name, last_name, gender, phone) ON vita_health.Patient TO 'vita_patient'@'%';

-- Allergies: a patient keeps their own list up to date.
GRANT SELECT ON vita_health.Allergy TO 'vita_patient'@'%';
GRANT SELECT, INSERT, UPDATE, DELETE ON vita_health.PatientAllergy TO 'vita_patient'@'%';

-- Insurance: add, edit and remove their own policies.
GRANT SELECT ON vita_health.Plan_type TO 'vita_patient'@'%';
GRANT SELECT ON vita_health.Plan_coverage TO 'vita_patient'@'%';
GRANT SELECT, INSERT, UPDATE, DELETE ON vita_health.Insurance TO 'vita_patient'@'%';

-- Finding doctors and hospitals. license_no is left out on purpose.
GRANT SELECT (doctor_id, hospital_id, first_name, last_name, email, phone, specialty)
      ON vita_health.Doctor TO 'vita_patient'@'%';
GRANT SELECT ON vita_health.Hospital TO 'vita_patient'@'%';
GRANT SELECT ON vita_health.DoctorInsurancePlan TO 'vita_patient'@'%';

-- Appointments: see them, and cancel by changing the status only.
-- New bookings go through the chat's sp_book_appointment.
GRANT SELECT ON vita_health.Appointment TO 'vita_patient'@'%';
GRANT UPDATE (status) ON vita_health.Appointment TO 'vita_patient'@'%';
GRANT SELECT ON vita_health.CarePacket TO 'vita_patient'@'%';

-- Medical history and prescriptions: read only. Only doctors write these.
GRANT SELECT ON vita_health.Record TO 'vita_patient'@'%';
GRANT SELECT ON vita_health.Prescription TO 'vita_patient'@'%';
GRANT SELECT ON vita_health.Pharmacy TO 'vita_patient'@'%';

-- Payments: see bills and pay them (method, policy used, status).
GRANT SELECT ON vita_health.Payment TO 'vita_patient'@'%';
GRANT UPDATE (insurance_id, method, status, date) ON vita_health.Payment TO 'vita_patient'@'%';


-- vita_doctor: doctor pages -------------------------------------------
-- Patient charts: read only, including allergies, which matter for prescribing.
GRANT SELECT ON vita_health.Patient TO 'vita_doctor'@'%';
GRANT SELECT ON vita_health.PatientAllergy TO 'vita_doctor'@'%';
GRANT SELECT ON vita_health.Allergy TO 'vita_doctor'@'%';

-- Own profile and the plans they accept. license_no stays read-only: it is what proves
-- who a doctor is when they activate their account, so only the hospital (an admin) sets it.
GRANT SELECT ON vita_health.Doctor TO 'vita_doctor'@'%';
GRANT UPDATE (first_name, last_name, specialty, hospital_id, phone, email) ON vita_health.Doctor TO 'vita_doctor'@'%';
GRANT SELECT ON vita_health.Hospital TO 'vita_doctor'@'%';
GRANT SELECT ON vita_health.Plan_type TO 'vita_doctor'@'%';
GRANT SELECT, INSERT, UPDATE, DELETE ON vita_health.DoctorInsurancePlan TO 'vita_doctor'@'%';

-- Schedule and care packets: reschedule visits and mark them completed or cancelled.
GRANT SELECT ON vita_health.Appointment TO 'vita_doctor'@'%';
GRANT UPDATE (status, date, time) ON vita_health.Appointment TO 'vita_doctor'@'%';
GRANT SELECT ON vita_health.CarePacket TO 'vita_doctor'@'%';

-- Visit records and prescriptions. The triggers in advanced.sql still check
-- every insert and update (empty diagnosis, allergy conflicts).
GRANT SELECT, INSERT, UPDATE ON vita_health.Record TO 'vita_doctor'@'%';
GRANT SELECT, INSERT, UPDATE, DELETE ON vita_health.Prescription TO 'vita_doctor'@'%';
GRANT SELECT ON vita_health.Pharmacy TO 'vita_doctor'@'%';

-- Availability check from advanced.sql.
GRANT EXECUTE ON FUNCTION vita_health.fn_is_doctor_available TO 'vita_doctor'@'%';


-- =====================================================================
-- Developer roles
-- =====================================================================

CREATE ROLE IF NOT EXISTS 'vita_dev_admin';
CREATE ROLE IF NOT EXISTS 'vita_dev_developer';
CREATE ROLE IF NOT EXISTS 'vita_dev_readonly';

GRANT ALL PRIVILEGES ON vita_health.* TO 'vita_dev_admin' WITH GRANT OPTION;

GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE, SHOW VIEW,
      CREATE ROUTINE, ALTER ROUTINE, TRIGGER, CREATE TEMPORARY TABLES
      ON vita_health.* TO 'vita_dev_developer';

GRANT SELECT, SHOW VIEW ON vita_health.* TO 'vita_dev_readonly';

-- One account per team member. Roles are matched to what each person works on;
-- change them here if that changes.
CREATE USER IF NOT EXISTS 'derrick_dev'@'%' IDENTIFIED BY 'CHANGE_ME_derrick';
CREATE USER IF NOT EXISTS 'anu_dev'@'%'     IDENTIFIED BY 'CHANGE_ME_anu';
CREATE USER IF NOT EXISTS 'jacob_dev'@'%'   IDENTIFIED BY 'CHANGE_ME_jacob';
CREATE USER IF NOT EXISTS 'deyon_dev'@'%'   IDENTIFIED BY 'CHANGE_ME_deyon';

GRANT 'vita_dev_admin'     TO 'derrick_dev'@'%', 'anu_dev'@'%';  -- hosting, security
GRANT 'vita_dev_developer' TO 'jacob_dev'@'%';                   -- procedures, doctor pages
GRANT 'vita_dev_readonly'  TO 'deyon_dev'@'%';                   -- chat works through vita_chat

-- Turn each person's role on automatically when they log in (MySQL 8, our hosted server).
-- This is the last statement in the file. On a MariaDB server (some local phpMyAdmin
-- setups), it fails after everything above has already been applied; to set default
-- roles there, run the commented-out MariaDB lines instead.
SET DEFAULT ROLE ALL TO 'derrick_dev'@'%', 'anu_dev'@'%', 'jacob_dev'@'%', 'deyon_dev'@'%';
-- MariaDB only:
-- SET DEFAULT ROLE 'vita_dev_admin'     FOR 'derrick_dev'@'%';
-- SET DEFAULT ROLE 'vita_dev_admin'     FOR 'anu_dev'@'%';
-- SET DEFAULT ROLE 'vita_dev_developer' FOR 'jacob_dev'@'%';
-- SET DEFAULT ROLE 'vita_dev_readonly'  FOR 'deyon_dev'@'%';


-- =====================================================================
-- Check the result
-- =====================================================================
-- SHOW GRANTS FOR 'vita_patient'@'%';
-- SHOW GRANTS FOR 'jacob_dev'@'%' USING 'vita_dev_developer';
