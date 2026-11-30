-- One-time update for a database created before Nov 30 (e.g. the hosted Railway database).
-- Replaces the active_flag generated column + UNIQUE key on Appointment with the
-- double-booking triggers now in advanced.sql. Run it once with an admin account,
-- then run chat_procedures.sql again so sp_book_appointment gets its new error handler.
-- A fresh install does not need this file (schema.sql and advanced.sql already have the change).

ALTER TABLE Appointment
    DROP INDEX appointment_doctor_date_time_uk,
    DROP COLUMN active_flag,
    ADD INDEX appointment_doctor_date_time_idx (doctor_id, date, time);

DROP TRIGGER IF EXISTS trg_appointment_bi;
DROP TRIGGER IF EXISTS trg_appointment_bu;

DELIMITER $$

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

DELIMITER ;
