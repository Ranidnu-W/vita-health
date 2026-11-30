-- The CHECK constraints below are added to the tables schema.sql has just created.
-- (DROP CONSTRAINT IF EXISTS was removed: MySQL 8 does not support it, and the
-- constraints never exist yet on a fresh import.)

-- checks percentage covered by a plan is within the 0 to 100 range
ALTER TABLE Plan_coverage
    ADD CONSTRAINT plan_coverage_percent_ck
    CHECK (coverage_percent BETWEEN 0 AND 100);

-- Appointment lifecycle: only known statuses
ALTER TABLE Appointment
    ADD CONSTRAINT appointment_status_ck
    CHECK (status IN ('Scheduled', 'Completed', 'Cancelled'));

-- A policy cannot end before it starts
ALTER TABLE Insurance
    ADD CONSTRAINT insurance_dates_ck
    CHECK (end_date IS NULL OR end_date >= start_date);

-- Payments: no negative amounts, known method and status values
ALTER TABLE Payment
    ADD CONSTRAINT payment_amount_ck
    CHECK (amount >= 0);

-- checks payment methods is within the allowed means
ALTER TABLE Payment
    ADD CONSTRAINT payment_method_ck
    CHECK (method IN ('Card', 'Cash', 'HSA', 'Insurance'));

-- ensures payment status falls within the three categories
ALTER TABLE Payment
    ADD CONSTRAINT payment_status_ck
    CHECK (status IN ('Pending', 'Paid', 'Failed'));

-- care packet holds intake urgency only (not a diagnosis)
ALTER TABLE CarePacket
    ADD CONSTRAINT carepacket_urgency_ck
    CHECK (urgency_level IN ('Routine', 'Priority'));

-- allergy severity must be a known level
ALTER TABLE PatientAllergy
    ADD CONSTRAINT patientallergy_severity_ck
    CHECK (severity IN ('Mild', 'Moderate', 'Severe'));

-- Hospital capacity (beds) cannot be negative
ALTER TABLE Hospital
    ADD CONSTRAINT hospital_capacity_ck
    CHECK (capacity IS NULL OR capacity >= 0);



DROP TRIGGER IF EXISTS trg_appointment_bi;
DROP TRIGGER IF EXISTS trg_appointment_bu;
DROP TRIGGER IF EXISTS trg_payment_bi;
DROP TRIGGER IF EXISTS trg_payment_bu;
DROP TRIGGER IF EXISTS trg_record_bi;
DROP TRIGGER IF EXISTS trg_record_bu;
DROP TRIGGER IF EXISTS trg_prescription_bi;
DROP TRIGGER IF EXISTS trg_prescription_bu;
DROP PROCEDURE IF EXISTS sp_validate_payment_insurance;
DROP PROCEDURE IF EXISTS sp_check_prescription_allergy;
DROP FUNCTION IF EXISTS fn_is_doctor_available;

DELIMITER $$

CREATE PROCEDURE sp_validate_payment_insurance (
    IN p_appointment_id INT,
    IN p_insurance_id   INT
)
BEGIN
    DECLARE v_appt_patient   INT DEFAULT NULL;
    DECLARE v_policy_patient INT DEFAULT NULL;

    IF p_insurance_id IS NOT NULL THEN
        SELECT patient_id INTO v_appt_patient
          FROM Appointment
         WHERE appointment_id = p_appointment_id;

        SELECT patient_id INTO v_policy_patient
          FROM Insurance
         WHERE insurance_id = p_insurance_id;

        IF v_appt_patient IS NOT NULL AND v_policy_patient IS NOT NULL
           AND v_appt_patient <> v_policy_patient THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Insurance policy does not belong to the patient who booked this appointment.';
        END IF;
    END IF;
END$$

-- matches prescriptions that a patient has an allergy to
CREATE PROCEDURE sp_check_prescription_allergy (
    IN p_record_id  INT,
    IN p_medication VARCHAR(100)
)
BEGIN
    DECLARE v_patient_id INT          DEFAULT NULL;
    DECLARE v_allergy    VARCHAR(100) DEFAULT NULL;
    DECLARE v_severity   VARCHAR(20)  DEFAULT NULL;
    DECLARE v_msg        VARCHAR(128) DEFAULT NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_allergy = NULL;

    SELECT a.patient_id
      INTO v_patient_id
      FROM Record r
      JOIN Appointment a ON a.appointment_id = r.appointment_id
     WHERE r.record_id = p_record_id;

    IF v_patient_id IS NOT NULL THEN
        SELECT al.name, pa.severity
          INTO v_allergy, v_severity
          FROM PatientAllergy pa
          JOIN Allergy al ON al.allergy_id = pa.allergy_id
         WHERE pa.patient_id = v_patient_id
           AND LOCATE(LOWER(al.name), LOWER(p_medication)) > 0
         LIMIT 1;

        IF v_allergy IS NOT NULL THEN
            SET v_msg = LEFT(CONCAT('ALLERGY WARNING: patient has a ', v_severity,
                                    ' allergy to ', v_allergy, '. Prescription blocked.'), 128);
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = v_msg;
        END IF;
    END IF;
END$$

-- checks for doctor availability. Returns 0 if booked and 1 if free (cancelled appointments don't count)
CREATE FUNCTION fn_is_doctor_available (
    p_doctor_id INT,
    p_date      DATE,
    p_time      TIME
)
RETURNS TINYINT
READS SQL DATA
BEGIN
    DECLARE v_count INT;

    SELECT COUNT(*)
      INTO v_count
      FROM Appointment
     WHERE doctor_id = p_doctor_id
       AND `date` = p_date
       AND `time` = p_time
       AND status <> 'Cancelled';   -- a cancelled appointment frees its slot

    RETURN IF(v_count = 0, 1, 0);
END$$


-- BR 10: a doctor cannot have two active (non-cancelled) appointments at the same date and time.
-- Cancelled appointments are ignored, so cancelling frees the slot for a new booking.
-- Two bookings for the same doctor at the same moment: SELECT ... FOR UPDATE puts an exclusive
-- lock on the doctor's row until the transaction ends, so the second booking waits for the first
-- to commit and then sees it. (MySQL does not allow a locking read of Appointment itself here.)
CREATE TRIGGER trg_appointment_bi
BEFORE INSERT ON Appointment
FOR EACH ROW
BEGIN
    DECLARE v_count INT;
    DECLARE v_doctor INT;

    IF NEW.status <> 'Cancelled' THEN
        SELECT doctor_id INTO v_doctor FROM Doctor WHERE doctor_id = NEW.doctor_id FOR UPDATE;

        SELECT COUNT(*) INTO v_count
          FROM Appointment
         WHERE doctor_id = NEW.doctor_id
           AND `date` = NEW.`date`
           AND `time` = NEW.`time`
           AND status <> 'Cancelled';

        IF v_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'SLOT_TAKEN: The doctor is already booked at that time.';
        END IF;
    END IF;
END$$

-- Same rule when an appointment is rescheduled or un-cancelled (the row itself is skipped).
CREATE TRIGGER trg_appointment_bu
BEFORE UPDATE ON Appointment
FOR EACH ROW
BEGIN
    DECLARE v_count INT;
    DECLARE v_doctor INT;

    IF NEW.status <> 'Cancelled' THEN
        SELECT doctor_id INTO v_doctor FROM Doctor WHERE doctor_id = NEW.doctor_id FOR UPDATE;

        SELECT COUNT(*) INTO v_count
          FROM Appointment
         WHERE doctor_id = NEW.doctor_id
           AND `date` = NEW.`date`
           AND `time` = NEW.`time`
           AND status <> 'Cancelled'
           AND appointment_id <> NEW.appointment_id;

        IF v_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'SLOT_TAKEN: The doctor is already booked at that time.';
        END IF;
    END IF;
END$$

-- validate insurance when a payment is being made
CREATE TRIGGER trg_payment_bi
BEFORE INSERT ON Payment
FOR EACH ROW
BEGIN
    CALL sp_validate_payment_insurance(NEW.appointment_id, NEW.insurance_id);
END$$

-- validate insurance when a payment is being updated
CREATE TRIGGER trg_payment_bu
BEFORE UPDATE ON Payment
FOR EACH ROW
BEGIN
    CALL sp_validate_payment_insurance(NEW.appointment_id, NEW.insurance_id);
END$$


-- checks a record details for correctness before being added to the database
CREATE TRIGGER trg_record_bi
BEFORE INSERT ON Record
FOR EACH ROW
BEGIN
    IF TRIM(NEW.diagnosis) = '' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A medical record must include a diagnosis (provisional or confirmed).';
    END IF;
END$$

CREATE TRIGGER trg_record_bu
BEFORE UPDATE ON Record
FOR EACH ROW
BEGIN
    IF TRIM(NEW.diagnosis) = '' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A medical record must include a diagnosis (provisional or confirmed).';
    END IF;
END$$

-- Patient safety: block prescriptions that match a recorded allergy (BR 4, 8).
CREATE TRIGGER trg_prescription_bi
BEFORE INSERT ON Prescription
FOR EACH ROW
BEGIN
    CALL sp_check_prescription_allergy(NEW.record_id, NEW.medication_name);
END$$

-- checks that the updated prescription does not match a recorded allergy
CREATE TRIGGER trg_prescription_bu
BEFORE UPDATE ON Prescription
FOR EACH ROW
BEGIN
    CALL sp_check_prescription_allergy(NEW.record_id, NEW.medication_name);
END$$

DELIMITER ;


