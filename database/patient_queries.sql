-- Author: Anu Nyamdorj
-- Project: Vita Health, CS-UY 3083
-- Milestone 3: patient-side queries
 
-- Queries for Appointments
 
-- Upcoming appointments for a patient
SELECT a.date, a.time, a.reason, d.first_name, d.last_name, d.specialty, h.name AS hospital_name
FROM Appointment a
JOIN Doctor d ON a.doctor_id = d.doctor_id
JOIN Hospital h ON d.hospital_id = h.hospital_id
WHERE a.date >= CURDATE() 
AND a.status = 'Scheduled'
AND a.patient_id = 1
ORDER BY a.date, a.time;
 
-- Past appointments for a patient
SELECT a.date, a.time, a.reason, d.first_name, d.last_name, d.specialty, h.name AS hospital_name, a.status
FROM Appointment a
JOIN Doctor d ON a.doctor_id = d.doctor_id
JOIN Hospital h ON d.hospital_id = h.hospital_id
WHERE a.date < CURDATE() 
AND a.status = 'Completed'
AND a.patient_id = 3
ORDER BY a.date DESC, a.time DESC;
 
-- Cancelled appointments for a patient
SELECT a.date, a.time, a.reason, d.first_name, d.last_name, d.specialty, h.name AS hospital_name, a.status
FROM Appointment a
JOIN Doctor d ON a.doctor_id = d.doctor_id
JOIN Hospital h ON d.hospital_id = h.hospital_id
WHERE a.status = 'Cancelled'
AND a.patient_id = 14
ORDER BY a.date DESC, a.time DESC;

-- Doctor's booked time on a given date
SELECT a.time, d.first_name, d.last_name, d.specialty
FROM Appointment a
JOIN Doctor d on d.doctor_id = a.doctor_id
WHERE a.doctor_id = 1
AND a.date = '2026-11-10'
AND a.status != 'Cancelled'
ORDER BY a.time; 

-- Doctors by specialty
SELECT d.doctor_id, d.first_name, d.last_name, d.specialty, h.name AS hospital_name
FROM Doctor d
JOIN Hospital h ON d.hospital_id = h.hospital_id
WHERE d.specialty = 'Cardiology'
ORDER BY d.last_name;

-- In-network doctors by specialty
SELECT DISTINCT d.doctor_id, d.first_name, d.last_name, d.specialty, h.name AS hospital_name
FROM Doctor d
JOIN Hospital h ON d.hospital_id = h.hospital_id
JOIN DoctorInsurancePlan dip ON dip.doctor_id = d.doctor_id
JOIN Insurance i ON i.plan_type_id = dip.plan_type_id
WHERE d.specialty = 'Cardiology'
AND i.patient_id = 1
ORDER BY d.last_name;
 
-- Booking an appointment
INSERT INTO Appointment(patient_id, doctor_id, date, time, reason)
VALUES
(1, 1, '2026-11-24', '10:30', 'Follow-up for chest discomfort');
 
-- Testing duplicate booking
-- INSERT INTO Appointment(patient_id, doctor_id, date, time, reason)
-- VALUES
-- (1, 1, '2026-11-24', '10:30', 'Follow-up for chest discomfort');
 
-- Reschedule an appointment
UPDATE Appointment a
SET a.date = '2026-11-20', a.time = '11:00'
WHERE a.appointment_id = 1
AND a.patient_id = 1
AND a.status = 'Scheduled';
 
-- Cancel an appointment
-- Limitation: a cancelled appointment still holds its slot, because the UNIQUE (doctor_id, date, time)
-- constraint also counts cancelled rows, so that time cannot be booked again.
UPDATE Appointment a
SET a.status = 'Cancelled'
WHERE a.appointment_id = 1
AND a.patient_id = 1
AND a.status = 'Scheduled';

-- Visit summary
SELECT a.date, d.first_name, d.last_name, r.diagnosis, r.treatment, r.notes
FROM Record r
JOIN Appointment a ON r.appointment_id = a.appointment_id
JOIN Doctor d ON a.doctor_id = d.doctor_id
WHERE a.appointment_id = 3
AND a.patient_id = 3;
 
-- Queries for Prescriptions

-- Allergies on file
SELECT al.name, al.type, pa.severity, pa.reaction
FROM PatientAllergy pa
JOIN Allergy al ON pa.allergy_id = al.allergy_id
WHERE pa.patient_id = 1;

-- Pharmacy list (dropdown behind "Change pharmacy")
SELECT pharmacy_id, name, address, city, hours, phone
FROM Pharmacy
ORDER BY name;

-- Patient's prescriptions
SELECT p.medication_name, p.dosage, p.frequency, d.first_name, d.last_name, c.name AS pharmacy_name, a.date
FROM Prescription p
JOIN Record r ON p.record_id = r.record_id
JOIN Appointment a ON a.appointment_id = r.appointment_id
JOIN Doctor d ON d.doctor_id = a.doctor_id
JOIN Pharmacy c ON p.pharmacy_id = c.pharmacy_id
WHERE a.patient_id = 1
AND a.date >= DATE_SUB(CURDATE(), INTERVAL 90 DAY)
ORDER BY a.date DESC;
 
-- Prescription details
SELECT p.medication_name, p.dosage, p.frequency, r.diagnosis, a.date, c.name, c.address, c.hours, c.phone
FROM Prescription p
JOIN Record r ON p.record_id = r.record_id
JOIN Appointment a ON a.appointment_id = r.appointment_id
JOIN Pharmacy c ON p.pharmacy_id = c.pharmacy_id
WHERE a.patient_id = 1
AND p.prescription_id = 1;
 
-- Prescription history
SELECT p.medication_name, p.dosage, p.frequency, d.first_name, d.last_name, c.name AS pharmacy_name, a.date
FROM Prescription p
JOIN Record r ON p.record_id = r.record_id
JOIN Appointment a ON a.appointment_id = r.appointment_id
JOIN Doctor d ON d.doctor_id = a.doctor_id
JOIN Pharmacy c ON p.pharmacy_id = c.pharmacy_id
WHERE a.patient_id = 1
ORDER BY a.date DESC;
 
-- Change pharmacy
UPDATE Prescription p
JOIN Record r ON p.record_id = r.record_id
JOIN Appointment a ON a.appointment_id = r.appointment_id
SET p.pharmacy_id = 2
WHERE a.patient_id = 1
AND p.prescription_id = 1;
 
-- Remove a prescription (run last in this section)
DELETE p
FROM Prescription p 
JOIN Record r ON p.record_id = r.record_id
JOIN Appointment a ON a.appointment_id = r.appointment_id
WHERE a.patient_id = 1
AND p.prescription_id = 1;
 
-- Queries for Payments
 
-- Unpaid bills
SELECT p.amount, a.date, a.time, d.first_name, d.last_name, p.payment_id
FROM Payment p
JOIN Appointment a ON p.appointment_id = a.appointment_id
JOIN Doctor d ON a.doctor_id = d.doctor_id
WHERE p.status = 'Pending'
AND a.patient_id = 1
ORDER BY a.date ASC, a.time ASC;
 
-- Total owed
SELECT SUM(p.amount) AS total_owed
FROM Payment p
JOIN Appointment a ON p.appointment_id = a.appointment_id
WHERE p.status = 'Pending'
AND a.patient_id = 1;
 
-- Pay a bill (run after Unpaid bills and Total owed)
UPDATE Payment p
JOIN Appointment a ON a.appointment_id = p.appointment_id
SET p.status  = 'Paid', p.method = 'Card', p.date = CURDATE()
WHERE p.payment_id = 1
AND a.patient_id = 1
AND p.status = 'Pending';
 
-- Payment history (run after Pay a bill, so patient 1 has a paid row)
SELECT p.amount, p.date, a.date AS visit_date, p.method, d.first_name, d.last_name
FROM Payment p
JOIN Appointment a ON a.appointment_id = p.appointment_id
JOIN Doctor d ON a.doctor_id = d.doctor_id
WHERE a.patient_id = 1
AND p.status = 'Paid'
ORDER BY p.date DESC;
 
-- Payment with insurance information
SELECT p.amount, p.date, p.method, t.provider_name, i.policy_no
FROM Payment p
JOIN Appointment a ON a.appointment_id = p.appointment_id
LEFT JOIN Insurance i ON p.insurance_id = i.insurance_id
LEFT JOIN Plan_type t ON i.plan_type_id = t.plan_type_id
WHERE a.patient_id = 4
AND p.payment_id = 4;
 
-- New charge
INSERT INTO Payment(appointment_id, insurance_id, amount, date, method)
VALUES (3, NULL, 125, CURDATE(), 'Card');