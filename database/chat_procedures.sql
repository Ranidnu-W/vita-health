USE vita_health;

-- Helpers (not exposed to vita_chat; procedures reach them via DEFINER rights)

-- Active insurance (section 2): started on or before today, and no end date
-- or an end date that has not passed. Single source of truth for "active".
CREATE OR REPLACE VIEW v_active_insurance AS
SELECT insurance_id, patient_id, plan_type_id
FROM Insurance
WHERE start_date <= CURDATE()
  AND (end_date IS NULL OR end_date >= CURDATE());

-- In-network (section 2): one row per (patient, doctor, matching active plan).
CREATE OR REPLACE VIEW v_patient_network AS
SELECT ai.patient_id,
       dip.doctor_id,
       ai.plan_type_id,
       pt.provider_name
FROM v_active_insurance ai
JOIN DoctorInsurancePlan dip ON dip.plan_type_id = ai.plan_type_id
JOIN Plan_type pt            ON pt.plan_type_id  = ai.plan_type_id;

DELIMITER $$

-- Whole years from date_of_birth; NULL if the patient does not exist.
DROP FUNCTION IF EXISTS fn_patient_age$$

CREATE FUNCTION fn_patient_age(p_patient_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_age INT;

    SELECT TIMESTAMPDIFF(YEAR, date_of_birth, CURDATE())
      INTO v_age
      FROM Patient
     WHERE patient_id = p_patient_id;

    RETURN v_age;
END$$


-- 3.1 sp_list_specialties

DROP PROCEDURE IF EXISTS sp_list_specialties$$

CREATE PROCEDURE sp_list_specialties()
BEGIN
    SELECT specialty,
           COUNT(*) AS doctor_count
    FROM Doctor
    GROUP BY specialty
    ORDER BY specialty;
END$$


-- 3.2 sp_get_patient_context

DROP PROCEDURE IF EXISTS sp_get_patient_context$$

CREATE PROCEDURE sp_get_patient_context(
    IN p_patient_id INT
)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM Patient WHERE patient_id = p_patient_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'PATIENT_NOT_FOUND: No patient with that id.';
    END IF;

    SELECT
        p.patient_id,
        p.first_name,
        p.last_name,
        fn_patient_age(p.patient_id) AS age,
        p.gender,

        -- 'Peanuts (Severe); Shellfish (Mild)'; NULL if none
        (SELECT GROUP_CONCAT(CONCAT(a.name, ' (', pa.severity, ')')
                             ORDER BY a.name SEPARATOR '; ')
         FROM PatientAllergy pa
         JOIN Allergy a ON a.allergy_id = pa.allergy_id
         WHERE pa.patient_id = p.patient_id) AS allergies,

        -- provider names of active plans; NULL if none
        (SELECT GROUP_CONCAT(DISTINCT pt.provider_name
                             ORDER BY pt.provider_name SEPARATOR '; ')
         FROM v_active_insurance ai
         JOIN Plan_type pt ON pt.plan_type_id = ai.plan_type_id
         WHERE ai.patient_id = p.patient_id) AS active_plans,

        -- 1 or 0
        EXISTS (SELECT 1
                FROM v_active_insurance ai
                WHERE ai.patient_id = p.patient_id) AS has_active_insurance
    FROM Patient p
    WHERE p.patient_id = p_patient_id;
END$$



-- 3.3 sp_find_doctors

DROP PROCEDURE IF EXISTS sp_find_doctors$$

CREATE PROCEDURE sp_find_doctors(
    IN p_patient_id INT,
    IN p_specialty  VARCHAR(50)
)
BEGIN
    DECLARE v_age INT;

    IF NOT EXISTS (SELECT 1 FROM Patient WHERE patient_id = p_patient_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'PATIENT_NOT_FOUND: No patient with that id.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM v_active_insurance WHERE patient_id = p_patient_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'NO_ACTIVE_INSURANCE: The patient has no active insurance.';
    END IF;

    SET v_age = fn_patient_age(p_patient_id);

    SELECT
        d.doctor_id,
        d.first_name,
        d.last_name,
        d.specialty,
        h.name    AS hospital_name,
        h.address AS hospital_address,
        h.city    AS hospital_city,
        MIN(n.provider_name) AS accepted_plan   -- one plan per doctor
    FROM Doctor d
    JOIN Hospital h
        ON h.hospital_id = d.hospital_id
    JOIN v_patient_network n
        ON n.doctor_id = d.doctor_id
       AND n.patient_id = p_patient_id
    WHERE d.specialty = p_specialty
      AND NOT (v_age >= 18 AND d.specialty = 'Pediatrics')
    GROUP BY d.doctor_id, d.first_name, d.last_name, d.specialty,
             h.name, h.address, h.city
    ORDER BY d.last_name, d.first_name;
END$$


-- 3.4 sp_get_available_slots

DROP PROCEDURE IF EXISTS sp_get_available_slots$$

CREATE PROCEDURE sp_get_available_slots(
    IN p_doctor_id INT,
    IN p_from_date DATE,
    IN p_days      INT
)
BEGIN
    DECLARE v_tomorrow   DATE;
    DECLARE v_start      DATE;
    DECLARE v_days       INT;
    DECLARE v_day_offset INT DEFAULT 0;
    DECLARE v_date       DATE;
    DECLARE v_time       TIME;

    IF NOT EXISTS (SELECT 1 FROM Doctor WHERE doctor_id = p_doctor_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'DOCTOR_NOT_FOUND: No doctor with that id.';
    END IF;

    SET v_tomorrow = CURDATE() + INTERVAL 1 DAY;

    IF p_from_date IS NULL OR p_from_date < v_tomorrow THEN
        SET v_start = v_tomorrow;
    ELSE
        SET v_start = p_from_date;
    END IF;

    IF p_days IS NULL OR p_days < 1 OR p_days > 14 THEN
        SET v_days = 7;
    ELSE
        SET v_days = p_days;
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_open_slots;
    CREATE TEMPORARY TABLE tmp_open_slots (
        slot_date DATE        NOT NULL,
        slot_time TIME        NOT NULL,
        day_name  VARCHAR(10) NOT NULL
    );

    WHILE v_day_offset < v_days DO
        SET v_date = v_start + INTERVAL v_day_offset DAY;

        IF WEEKDAY(v_date) < 5 THEN               -- Monday-Friday
            SET v_time = '09:00:00';

            WHILE v_time <= '16:30:00' DO
                IF NOT EXISTS (
                    SELECT 1
                    FROM Appointment a
                    WHERE a.doctor_id = p_doctor_id
                      AND a.date = v_date
                      AND a.time = v_time
                      AND a.status <> 'Cancelled'
                ) THEN
                    INSERT INTO tmp_open_slots (slot_date, slot_time, day_name)
                    VALUES (v_date, v_time, DAYNAME(v_date));
                END IF;

                SET v_time = ADDTIME(v_time, '00:30:00');
            END WHILE;
        END IF;

        SET v_day_offset = v_day_offset + 1;
    END WHILE;

    SELECT slot_date, slot_time, day_name
    FROM tmp_open_slots
    ORDER BY slot_date, slot_time;

    DROP TEMPORARY TABLE tmp_open_slots;
END$$


-- 3.5 sp_book_appointment
DROP PROCEDURE IF EXISTS sp_book_appointment$$

CREATE PROCEDURE sp_book_appointment(
    IN p_patient_id INT,
    IN p_doctor_id  INT,
    IN p_date       DATE,
    IN p_time       TIME,
    IN p_reason     VARCHAR(255),
    IN p_symptoms   TEXT,
    IN p_ai_summary TEXT,
    IN p_urgency    VARCHAR(20)
)
BEGIN
    DECLARE v_age            INT;
    DECLARE v_specialty      VARCHAR(50);
    DECLARE v_appointment_id INT;
    DECLARE v_packet_id      INT;

    -- Race: the unique key (doctor_id, date, time) rejected the insert
    DECLARE EXIT HANDLER FOR 1062
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'SLOT_TAKEN: The doctor is already booked at that time.';
    END;

    -- Any other failure mid-transaction: undo and re-raise
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- 1. PATIENT_NOT_FOUND
    IF NOT EXISTS (SELECT 1 FROM Patient WHERE patient_id = p_patient_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'PATIENT_NOT_FOUND: No patient with that id.';
    END IF;

    -- 2. DOCTOR_NOT_FOUND
    IF NOT EXISTS (SELECT 1 FROM Doctor WHERE doctor_id = p_doctor_id) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'DOCTOR_NOT_FOUND: No doctor with that id.';
    END IF;

    -- 3. INVALID_URGENCY
    IF p_urgency IS NULL OR p_urgency NOT IN ('Routine', 'Priority') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'INVALID_URGENCY: Urgency must be Routine or Priority.';
    END IF;

    -- 4. INVALID_SLOT
    IF p_date IS NULL
       OR p_time IS NULL
       OR p_date < CURDATE() + INTERVAL 1 DAY
       OR WEEKDAY(p_date) >= 5
       OR p_time < '09:00:00'
       OR p_time > '16:30:00'
       OR MINUTE(p_time) NOT IN (0, 30)
       OR SECOND(p_time) <> 0
    THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'INVALID_SLOT: Slots are Mon-Fri, 09:00-16:30, on the hour or half hour, from tomorrow.';
    END IF;

    SET v_age = fn_patient_age(p_patient_id);

    SELECT specialty INTO v_specialty
      FROM Doctor
     WHERE doctor_id = p_doctor_id;

    -- 5. AGE_MISMATCH
    IF v_age >= 18 AND v_specialty = 'Pediatrics' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'AGE_MISMATCH: Adults cannot book a Pediatrics doctor.';
    END IF;

    -- 6. NOT_IN_NETWORK (also covers "no active insurance")
    IF NOT EXISTS (
        SELECT 1
        FROM v_patient_network
        WHERE patient_id = p_patient_id
          AND doctor_id  = p_doctor_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'NOT_IN_NETWORK: This doctor is not in-network for the patient.';
    END IF;

    -- 7. PATIENT_BUSY
    IF EXISTS (
        SELECT 1
        FROM Appointment
        WHERE patient_id = p_patient_id
          AND date = p_date
          AND time = p_time
          AND status <> 'Cancelled'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'PATIENT_BUSY: The patient already has an appointment at that time.';
    END IF;

    -- 8. SLOT_TAKEN
    IF EXISTS (
        SELECT 1
        FROM Appointment
        WHERE doctor_id = p_doctor_id
          AND date = p_date
          AND time = p_time
          AND status <> 'Cancelled'
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'SLOT_TAKEN: The doctor is already booked at that time.';
    END IF;

    -- Book both rows or neither
    START TRANSACTION;

    INSERT INTO Appointment (patient_id, doctor_id, date, time, reason, status)
    VALUES (p_patient_id, p_doctor_id, p_date, p_time, p_reason, 'Scheduled');
    SET v_appointment_id = LAST_INSERT_ID();

    INSERT INTO CarePacket (appointment_id, symptoms, ai_summary, urgency_level)
    VALUES (v_appointment_id, p_symptoms, p_ai_summary, p_urgency);
    SET v_packet_id = LAST_INSERT_ID();

    COMMIT;

    SELECT
        v_appointment_id AS appointment_id,
        v_packet_id      AS packet_id,
        d.first_name     AS doctor_first_name,
        d.last_name      AS doctor_last_name,
        d.specialty      AS specialty,
        h.name           AS hospital_name,
        p_date           AS appointment_date,
        p_time           AS appointment_time,
        p_urgency        AS urgency_level
    FROM Doctor d
    JOIN Hospital h ON h.hospital_id = d.hospital_id
    WHERE d.doctor_id = p_doctor_id;
END$$

DELIMITER ;


-- Grants: EXECUTE on the five procedures and nothing else.
-- The helper view/function are reached through the procedures' DEFINER rights.
GRANT EXECUTE ON PROCEDURE vita_health.sp_list_specialties    TO 'vita_chat';
GRANT EXECUTE ON PROCEDURE vita_health.sp_get_patient_context TO 'vita_chat';
GRANT EXECUTE ON PROCEDURE vita_health.sp_find_doctors        TO 'vita_chat';
GRANT EXECUTE ON PROCEDURE vita_health.sp_get_available_slots TO 'vita_chat';
GRANT EXECUTE ON PROCEDURE vita_health.sp_book_appointment    TO 'vita_chat';