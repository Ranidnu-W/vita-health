-- Make a synthetic Patient Table 

INSERT INTO Patient
(first_name, last_name, date_of_birth, gender, phone, email)
VALUES
('James', 'Wilson', '1998-04-12', 'Male', '212-555-0101', 'james.wilson@example.com'),
('Sarah', 'Johnson', '1985-09-23', 'Female', '718-555-0102', 'sarah.johnson@example.com'),
('Michael', 'Brown', '2001-02-15', 'Male', '347-555-0103', 'michael.brown@example.com'),
('Emily', 'Davis', '1992-11-08', 'Female', '646-555-0104', 'emily.davis@example.com'),
('Daniel', 'Martinez', '1978-06-30', 'Male', '917-555-0105', 'daniel.martinez@example.com'),
('Jessica', 'Anderson', '1995-03-19', 'Female', '212-555-0106', 'jessica.anderson@example.com'),
('David', 'Thompson', '1969-12-04', 'Male', '718-555-0107', 'david.thompson@example.com'),
('Ashley', 'Rodriguez', '2003-07-21', 'Female', '347-555-0108', 'ashley.rodriguez@example.com'),
('Christopher', 'Lee', '1988-01-14', 'Male', '646-555-0109', 'christopher.lee@example.com'),
('Amanda', 'Harris', '1999-10-27', 'Female', '917-555-0110', 'amanda.harris@example.com'),
('Matthew', 'Clark', '1975-05-06', 'Male', '212-555-0111', 'matthew.clark@example.com'),
('Olivia', 'Lewis', '2000-08-17', 'Female', '718-555-0112', 'olivia.lewis@example.com'),
('Joshua', 'Walker', '1990-12-25', 'Male', '347-555-0113', 'joshua.walker@example.com'),
('Sophia', 'Hall', '1982-04-09', 'Female', '646-555-0114', 'sophia.hall@example.com'),
('Ethan', 'Young', '1997-09-13', 'Male', '917-555-0115', 'ethan.young@example.com');

-- Make a synthetic Allergy Table 
INSERT INTO Allergy (name, type)
VALUES
('Peanuts', 'Food'),
('Shellfish', 'Food'),
('Milk', 'Food'),
('Eggs', 'Food'),
('Wheat', 'Food'),
('Soy', 'Food'),
('Tree Nuts', 'Food'),
('Penicillin', 'Drug'),
('Sulfonamide Antibiotics', 'Drug'),
('Aspirin', 'Drug'),
('Ibuprofen', 'Drug'),
('Pollen', 'Environmental'),
('Dust Mites', 'Environmental'),
('Mold', 'Environmental'),
('Pet Dander', 'Environmental');

-- Make a synthetic Hospital Table
INSERT INTO Hospital
(name, address, city, state, phone, capacity, type)
VALUES
('Brooklyn Central Hospital', '125 Atlantic Avenue', 'Brooklyn', 'NY', '718-555-0201', 450, 'General'),
('Manhattan University Hospital', '320 East 45th Street', 'New York', 'NY', '212-555-0202', 650, 'Teaching'),
('Queens Community Medical Center', '85 Queens Boulevard', 'Queens', 'NY', '718-555-0203', 300, 'General'),
('Bronx Regional Hospital', '410 Grand Concourse', 'Bronx', 'NY', '718-555-0204', 400, 'General'),
('Staten Island Medical Center', '275 Richmond Avenue', 'Staten Island', 'NY', '718-555-0205', 250, 'General'),
('Hudson Valley Medical Center', '150 Main Street', 'Yonkers', 'NY', '914-555-0206', 350, 'General'),
('Long Island University Hospital', '500 Hempstead Turnpike', 'Hempstead', 'NY', '516-555-0207', 550, 'Teaching'),
('Brooklyn Children Hospital', '200 Flatbush Avenue', 'Brooklyn', 'NY', '718-555-0208', 200, 'Specialty'),
('Manhattan Heart Institute', '75 Park Avenue', 'New York', 'NY', '212-555-0209', 180, 'Specialty'),
('Queens Orthopedic Center', '620 Northern Boulevard', 'Flushing', 'NY', '718-555-0210', 150, 'Specialty'),
('Bronx University Medical Center', '350 East 170th Street', 'Bronx', 'NY', '718-555-0211', 600, 'Teaching'),
('Westchester General Hospital', '90 Central Avenue', 'White Plains', 'NY', '914-555-0212', 320, 'General'),
('Brooklyn Cancer Institute', '450 Fulton Street', 'Brooklyn', 'NY', '718-555-0213', 220, 'Specialty'),
('New York Neurological Center', '180 Madison Avenue', 'New York', 'NY', '212-555-0214', 175, 'Specialty'),
('Queens Teaching Hospital', '275 Hillside Avenue', 'Jamaica', 'NY', '718-555-0215', 500, 'Teaching');

-- Make a synthetic Plan_Type Table
INSERT INTO Plan_type
(provider_name, phone)
VALUES
('MetroCare Health Insurance', '800-555-0301'),
('Empire Community Health', '800-555-0302'),
('Liberty Medical Insurance', '800-555-0303'),
('Atlantic Health Coverage', '800-555-0304'),
('United Metro Health', '800-555-0305'),
('Brooklyn Family Insurance', '800-555-0306'),
('Northeast Healthcare Plans', '800-555-0307'),
('Hudson Valley Health Coverage', '800-555-0308'),
('Premier Medical Benefits', '800-555-0309'),
('Citywide Health Insurance', '800-555-0310'),
('Queens Community Insurance', '800-555-0311'),
('Bronx Family Health Plans', '800-555-0312'),
('New Horizon Medical Coverage', '800-555-0313'),
('American Wellness Insurance', '800-555-0314'),
('Greater New York Health Plans', '800-555-0315');

-- Make a synthetic Pharmacy Table
INSERT INTO Pharmacy
(name, address, city, state, license_no, hours, phone)
VALUES
('Brooklyn Community Pharmacy', '120 Flatbush Avenue', 'Brooklyn', 'NY', 'TEST-PH-1001', 'Mon-Fri 9AM-9PM', '718-555-0401'),
('Manhattan Family Pharmacy', '250 Lexington Avenue', 'New York', 'NY', 'TEST-PH-1002', 'Mon-Sat 8AM-10PM', '212-555-0402'),
('Queens Wellness Pharmacy', '85 Queens Boulevard', 'Queens', 'NY', 'TEST-PH-1003', 'Mon-Fri 9AM-8PM', '718-555-0403'),
('Bronx Care Pharmacy', '410 Grand Concourse', 'Bronx', 'NY', 'TEST-PH-1004', 'Mon-Sun 8AM-9PM', '718-555-0404'),
('Staten Island Health Pharmacy', '275 Richmond Avenue', 'Staten Island', 'NY', 'TEST-PH-1005', 'Mon-Fri 9AM-7PM', '718-555-0405'),
('Hudson Medical Pharmacy', '150 Main Street', 'Yonkers', 'NY', 'TEST-PH-1006', 'Mon-Sat 9AM-8PM', '914-555-0406'),
('Long Island Family Pharmacy', '500 Hempstead Turnpike', 'Hempstead', 'NY', 'TEST-PH-1007', 'Mon-Fri 8AM-9PM', '516-555-0407'),
('Brooklyn Heights Pharmacy', '75 Montague Street', 'Brooklyn', 'NY', 'TEST-PH-1008', 'Mon-Sun 9AM-10PM', '718-555-0408'),
('Midtown Prescription Center', '320 West 42nd Street', 'New York', 'NY', 'TEST-PH-1009', 'Mon-Fri 8AM-8PM', '212-555-0409'),
('Flushing Community Pharmacy', '620 Northern Boulevard', 'Flushing', 'NY', 'TEST-PH-1010', 'Mon-Sat 9AM-9PM', '718-555-0410'),
('Bronx Neighborhood Pharmacy', '350 East 170th Street', 'Bronx', 'NY', 'TEST-PH-1011', 'Mon-Fri 9AM-7PM', '718-555-0411'),
('Westchester Wellness Pharmacy', '90 Central Avenue', 'White Plains', 'NY', 'TEST-PH-1012', 'Mon-Sat 8AM-8PM', '914-555-0412'),
('Downtown Brooklyn Pharmacy', '450 Fulton Street', 'Brooklyn', 'NY', 'TEST-PH-1013', 'Mon-Sun 9AM-9PM', '718-555-0413'),
('Madison Medical Pharmacy', '180 Madison Avenue', 'New York', 'NY', 'TEST-PH-1014', 'Mon-Fri 8AM-9PM', '212-555-0414'),
('Jamaica Family Pharmacy', '275 Hillside Avenue', 'Jamaica', 'NY', 'TEST-PH-1015', 'Mon-Sat 9AM-8PM', '718-555-0415');

-- Populate the PatientAllergy table with 15 synthetic records
INSERT INTO PatientAllergy
(patient_id, allergy_id, severity, reaction)
VALUES
(1, 1, 'Severe', 'Anaphylaxis and difficulty breathing'),
(2, 12, 'Mild', 'Sneezing and watery eyes'),
(3, 3, 'Moderate', 'Stomach cramps and hives'),
(4, 8, 'Severe', 'Facial swelling and difficulty breathing'),
(5, 13, 'Mild', 'Sneezing and nasal congestion'),
(6, 2, 'Severe', 'Throat swelling and anaphylaxis'),
(7, 10, 'Moderate', 'Hives and facial swelling'),
(8, 7, 'Severe', 'Difficulty breathing and throat swelling'),
(9, 14, 'Mild', 'Coughing and nasal irritation'),
(10, 4, 'Moderate', 'Skin rash and stomach discomfort'),
(11, 9, 'Severe', 'Widespread rash and breathing difficulty'),
(12, 15, 'Mild', 'Sneezing and itchy eyes'),
(13, 5, 'Moderate', 'Hives and abdominal discomfort'),
(14, 6, 'Mild', 'Skin itching and mild rash'),
(15, 11, 'Moderate', 'Hives and facial swelling');

-- Populate the Doctor table with 15 synthetic records
INSERT INTO Doctor
(hospital_id, first_name, last_name, email, phone, specialty, license_no)
VALUES
(1, 'Robert', 'Mitchell', 'robert.mitchell@vita-example.com', '718-555-0501', 'Cardiology', 'TEST-MD-1001'),
(2, 'Jennifer', 'Parker', 'jennifer.parker@vita-example.com', '212-555-0502', 'Neurology', 'TEST-MD-1002'),
(3, 'William', 'Scott', 'william.scott@vita-example.com', '718-555-0503', 'Internal Medicine', 'TEST-MD-1003'),
(4, 'Elizabeth', 'Adams', 'elizabeth.adams@vita-example.com', '718-555-0504', 'Pediatrics', 'TEST-MD-1004'),
(5, 'Richard', 'Nelson', 'richard.nelson@vita-example.com', '718-555-0505', 'Orthopedics', 'TEST-MD-1005'),
(6, 'Patricia', 'Carter', 'patricia.carter@vita-example.com', '914-555-0506', 'Dermatology', 'TEST-MD-1006'),
(7, 'Charles', 'Turner', 'charles.turner@vita-example.com', '516-555-0507', 'Oncology', 'TEST-MD-1007'),
(8, 'Rebecca', 'Phillips', 'rebecca.phillips@vita-example.com', '718-555-0508', 'Pediatrics', 'TEST-MD-1008'),
(9, 'Jonathan', 'Evans', 'jonathan.evans@vita-example.com', '212-555-0509', 'Cardiology', 'TEST-MD-1009'),
(10, 'Michelle', 'Collins', 'michelle.collins@vita-example.com', '718-555-0510', 'Orthopedics', 'TEST-MD-1010'),
(11, 'Anthony', 'Stewart', 'anthony.stewart@vita-example.com', '718-555-0511', 'Emergency Medicine', 'TEST-MD-1011'),
(12, 'Laura', 'Morris', 'laura.morris@vita-example.com', '914-555-0512', 'Family Medicine', 'TEST-MD-1012'),
(13, 'Steven', 'Rogers', 'steven.rogers@vita-example.com', '718-555-0513', 'Oncology', 'TEST-MD-1013'),
(14, 'Natalie', 'Bennett', 'natalie.bennett@vita-example.com', '212-555-0514', 'Neurology', 'TEST-MD-1014'),
(15, 'Kevin', 'Brooks', 'kevin.brooks@vita-example.com', '718-555-0515', 'Internal Medicine', 'TEST-MD-1015');

-- Populate the Plan_coverage table with 15 synthetic records
INSERT INTO Plan_coverage
(plan_type_id, coverage_type, description, coverage_percent)
VALUES
(1, 'Primary Care', 'Routine physician visits and preventive care', 90.00),
(2, 'Specialist', 'Consultations with specialized medical professionals', 80.00),
(3, 'Prescription', 'Coverage for eligible prescription medications', 75.00),
(4, 'Emergency Care', 'Emergency room visits and urgent treatment', 85.00),
(5, 'Hospitalization', 'Inpatient hospital stays and medical treatment', 90.00),
(6, 'Primary Care', 'Annual checkups and general medical consultations', 95.00),
(7, 'Surgery', 'Medically necessary surgical procedures', 80.00),
(8, 'Prescription', 'Generic and approved brand name medications', 70.00),
(9, 'Mental Health', 'Behavioral health consultations and therapy', 85.00),
(10, 'Specialist', 'Specialist visits with approved referrals', 75.00),
(11, 'Dental', 'Routine dental examinations and preventive treatment', 60.00),
(12, 'Vision', 'Eye examinations and corrective lenses', 65.00),
(13, 'Cancer Treatment', 'Oncology consultations and approved cancer treatments', 90.00),
(14, 'Physical Therapy', 'Rehabilitation and physical therapy sessions', 80.00),
(15, 'Primary Care', 'Preventive screenings and routine physician services', 100.00);

-- Populate the Insurance table with 15 synthetic records
INSERT INTO Insurance
(patient_id, plan_type_id, policy_no, start_date, end_date)
VALUES
(1, 1, 'VITA-POL-1001', '2025-01-01', '2027-12-31'),
(2, 2, 'VITA-POL-1002', '2024-06-15', '2027-06-14'),
(3, 3, 'VITA-POL-1003', '2025-03-01', NULL),
(4, 4, 'VITA-POL-1004', '2025-07-01', '2027-06-30'),
(5, 5, 'VITA-POL-1005', '2024-11-01', '2027-10-31'),
(6, 6, 'VITA-POL-1006', '2025-02-15', NULL),
(7, 7, 'VITA-POL-1007', '2025-09-01', '2027-08-31'),
(8, 8, 'VITA-POL-1008', '2026-01-01', '2027-12-31'),
(9, 9, 'VITA-POL-1009', '2025-04-20', NULL),
(10, 10, 'VITA-POL-1010', '2025-08-01', '2027-07-31'),
(11, 11, 'VITA-POL-1011', '2024-12-01', '2027-11-30'),
(12, 12, 'VITA-POL-1012', '2026-03-01', NULL),
(13, 13, 'VITA-POL-1013', '2025-05-15', '2027-05-14'),
(14, 14, 'VITA-POL-1014', '2025-10-01', '2027-09-30'),
(15, 15, 'VITA-POL-1015', '2026-02-01', NULL);

-- Populate the DoctorInsurancePlan table with 15 synthetic records
INSERT INTO DoctorInsurancePlan
(doctor_id, plan_type_id)
VALUES
(1, 1),
(1, 3),
(2, 2),
(3, 3),
(4, 4),
(5, 5),
(6, 6),
(7, 7),
(8, 8),
(9, 9),
(10, 10),
(11, 11),
(12, 12),
(13, 13),
(14, 14);

-- Populate the Appointment table with 15 synthetic records
INSERT INTO Appointment
(patient_id, doctor_id, date, time, reason, status)
VALUES
(1, 1, '2026-11-10', '09:00:00', 'Cardiology consultation for chest discomfort', 'Scheduled'),
(2, 2, '2026-11-11', '10:30:00', 'Neurological evaluation for recurring headaches', 'Scheduled'),
(3, 3, '2026-10-15', '11:00:00', 'Routine annual physical examination', 'Completed'),
(4, 4, '2026-10-20', '09:30:00', 'General health consultation', 'Completed'),
(5, 5, '2026-11-12', '14:00:00', 'Orthopedic consultation for knee pain', 'Scheduled'),
(6, 6, '2026-10-22', '13:30:00', 'Dermatology evaluation for skin irritation', 'Completed'),
(7, 7, '2026-11-13', '08:30:00', 'Oncology consultation and screening', 'Scheduled'),
(8, 8, '2026-10-25', '10:00:00', 'Pediatric wellness consultation', 'Completed'),
(9, 9, '2026-11-14', '11:30:00', 'Cardiology follow-up examination', 'Scheduled'),
(10, 10, '2026-11-16', '15:00:00', 'Orthopedic evaluation for ankle discomfort', 'Scheduled'),
(11, 11, '2026-10-28', '12:00:00', 'Emergency medicine follow-up consultation', 'Completed'),
(12, 12, '2026-11-17', '09:00:00', 'Family medicine annual checkup', 'Scheduled'),
(13, 13, '2026-11-18', '13:00:00', 'Oncology screening consultation', 'Scheduled'),
(14, 14, '2026-10-30', '14:30:00', 'Neurological consultation for dizziness', 'Cancelled'),
(15, 1, '2026-11-19', '10:00:00', 'Cardiology evaluation for elevated blood pressure', 'Scheduled');
-- Additional insurance acceptance for Doctor 1, and a plan for Doctor 15
-- (without one, no patient is in-network for Doctor 15 and the chat can never book them)
INSERT INTO DoctorInsurancePlan
(doctor_id, plan_type_id)
VALUES
(1, 15),
(15, 15);

-- Wider insurance acceptance so the chat can find an in-network doctor for every patient.
-- Before this, most patients matched exactly one doctor, and patients 4 and 8 (adults)
-- only matched pediatricians, so they could not book anyone.
-- Primary care (Internal Medicine 3 and 15, Family Medicine 12) accepts every plan,
-- and every doctor accepts MetroCare (plan 1).
INSERT INTO DoctorInsurancePlan
(doctor_id, plan_type_id)
VALUES
(3, 1),
(3, 2),
(3, 4),
(3, 5),
(3, 6),
(3, 7),
(3, 8),
(3, 9),
(3, 10),
(3, 11),
(3, 12),
(3, 13),
(3, 14),
(3, 15),
(12, 1),
(12, 2),
(12, 3),
(12, 4),
(12, 5),
(12, 6),
(12, 7),
(12, 8),
(12, 9),
(12, 10),
(12, 11),
(12, 13),
(12, 14),
(12, 15),
(15, 1),
(15, 2),
(15, 3),
(15, 4),
(15, 5),
(15, 6),
(15, 7),
(15, 8),
(15, 9),
(15, 10),
(15, 11),
(15, 12),
(15, 13),
(15, 14),
(2, 1),
(4, 1),
(5, 1),
(6, 1),
(7, 1),
(8, 1),
(9, 1),
(10, 1),
(11, 1),
(13, 1),
(14, 1);

-- Populate the CarePacket table with 15 synthetic records
INSERT INTO CarePacket
(appointment_id, symptoms, ai_summary, urgency_level)
VALUES
(1, 'Intermittent chest discomfort and shortness of breath during physical activity',
'Patient reports chest discomfort and exertional shortness of breath. Prompt clinical assessment is recommended.', 'Priority'),

(2, 'Recurring headaches, occasional dizziness, and sensitivity to light',
'Patient reports frequent headaches with dizziness and light sensitivity. Neurological evaluation is recommended.', 'Priority'),

(3, 'No significant symptoms. Patient requesting an annual physical examination',
'Patient reports no current medical concerns and is seeking routine preventive care.', 'Routine'),

(4, 'Occasional fatigue and difficulty sleeping',
'Patient reports fatigue and sleep disturbances. Routine clinical evaluation is recommended.', 'Routine'),

(5, 'Persistent knee pain and stiffness after physical activity',
'Patient reports ongoing knee discomfort and reduced mobility following exercise. Orthopedic assessment is recommended.', 'Routine'),

(6, 'Skin redness, itching, and irritation on both arms',
'Patient reports a localized itchy rash. Dermatological evaluation is recommended.', 'Routine'),

(7, 'Unexplained weight loss, fatigue, and reduced appetite',
'Patient reports unexplained weight loss and persistent fatigue. Timely medical evaluation is recommended.', 'Priority'),

(8, 'Mild seasonal allergies with sneezing and nasal congestion',
'Patient reports symptoms consistent with seasonal allergic rhinitis. Routine evaluation is recommended.', 'Routine'),

(9, 'Occasional heart palpitations and mild chest discomfort',
'Patient reports intermittent palpitations and chest discomfort. Prompt cardiovascular evaluation is recommended.', 'Priority'),

(10, 'Ankle discomfort, mild swelling, and difficulty walking after exercise',
'Patient reports ankle pain and swelling following physical activity. Orthopedic evaluation is recommended.', 'Routine'),

(11, 'Persistent fatigue following a recent respiratory infection',
'Patient reports lingering fatigue after respiratory illness. Follow-up evaluation is recommended.', 'Routine'),

(12, 'No significant symptoms. Patient requesting routine preventive screening',
'Patient seeks a routine health examination and preventive screening.', 'Routine'),

(13, 'Persistent fatigue and unexplained swollen lymph nodes',
'Patient reports fatigue and enlarged lymph nodes. Timely medical assessment is recommended.', 'Priority'),

(14, 'Recurring dizziness and occasional difficulty maintaining balance',
'Patient reports intermittent dizziness and balance disturbances. Neurological assessment is recommended.', 'Priority'),

(15, 'Elevated blood pressure readings and occasional headaches',
'Patient reports elevated blood pressure readings and intermittent headaches. Cardiovascular evaluation is recommended.', 'Priority');

-- Populate the Record table with 15 synthetic records
INSERT INTO Record
(appointment_id, diagnosis, treatment, notes)
VALUES
(1, 'Chest discomfort under evaluation',
'Cardiovascular assessment planned',
'Provisional documentation. Appointment scheduled; diagnosis not yet confirmed.'),

(2, 'Recurrent headaches under evaluation',
'Neurological evaluation planned',
'Provisional documentation. Patient scheduled for assessment of recurring headaches.'),

(3, 'Routine preventive health examination',
'General wellness counseling and preventive screening',
'Completed annual physical examination. No significant concerns documented.'),

(4, 'Fatigue and sleep disturbance',
'Sleep hygiene counseling and routine follow-up',
'Completed consultation. Patient advised to monitor sleep habits and fatigue.'),

(5, 'Knee pain under evaluation',
'Orthopedic examination and mobility assessment planned',
'Provisional documentation. Patient scheduled for evaluation of knee discomfort.'),

(6, 'Contact dermatitis',
'Topical skin care recommendations',
'Completed dermatology consultation. Symptoms consistent with localized skin irritation.'),

(7, 'Unexplained weight loss under evaluation',
'Diagnostic evaluation planned',
'Provisional documentation. Further evaluation needed to investigate reported symptoms.'),

(8, 'Seasonal allergic rhinitis',
'Allergen avoidance counseling',
'Completed consultation. Patient reports recurring seasonal allergy symptoms.'),

(9, 'Heart palpitations under evaluation',
'Cardiovascular examination and ECG planned',
'Provisional documentation. Appointment scheduled for evaluation of intermittent palpitations.'),

(10, 'Ankle pain under evaluation',
'Orthopedic evaluation and physical examination planned',
'Provisional documentation. Patient reports swelling and discomfort following exercise.'),

(11, 'Post-infectious fatigue',
'Rest, hydration, and follow-up as needed',
'Completed follow-up consultation after recent respiratory illness.'),

(12, 'Routine preventive health screening pending',
'Annual physical examination planned',
'Provisional documentation. Patient scheduled for routine preventive care.'),

(13, 'Lymphadenopathy under evaluation',
'Clinical examination and diagnostic testing planned',
'Provisional documentation. Assessment planned for persistent swollen lymph nodes.'),

(14, 'Dizziness reported; evaluation not completed',
'Neurological assessment to be rescheduled',
'Appointment was cancelled. No clinical examination or confirmed diagnosis recorded.'),

(15, 'Elevated blood pressure readings under evaluation',
'Blood pressure monitoring and cardiovascular evaluation planned',
'Provisional documentation. Diagnosis pending examination.');

-- Populate the Payment table with 15 synthetic records
INSERT INTO Payment
(appointment_id, insurance_id, amount, date, method, status)
VALUES
(1, 1, 150.00, '2026-11-10', 'Insurance', 'Pending'),
(2, 2, 200.00, '2026-11-11', 'Insurance', 'Pending'),
(3, 3, 75.00, '2026-10-15', 'Card', 'Paid'),
(4, 4, 100.00, '2026-10-20', 'Insurance', 'Paid'),
(5, 5, 250.00, '2026-11-12', 'Insurance', 'Pending'),
(6, 6, 125.00, '2026-10-22', 'Card', 'Paid'),
(7, 7, 300.00, '2026-11-13', 'Insurance', 'Pending'),
(8, 8, 80.00, '2026-10-25', 'Insurance', 'Paid'),
(9, 9, 175.00, '2026-11-14', 'Insurance', 'Pending'),
(10, 10, 220.00, '2026-11-16', 'HSA', 'Pending'),
(11, 11, 95.00, '2026-10-28', 'Cash', 'Paid'),
(12, 12, 85.00, '2026-11-17', 'Insurance', 'Pending'),
(13, 13, 350.00, '2026-11-18', 'Insurance', 'Pending'),
(14, NULL, 0.00, '2026-10-30', 'Card', 'Failed'),
(15, 15, 180.00, '2026-11-19', 'Insurance', 'Pending');


-- Populate the Prescription table with 15 synthetic records
INSERT INTO Prescription
(record_id, pharmacy_id, medication_name, dosage, frequency)
VALUES
(1, 1, 'Acetaminophen', '500 mg', 'As needed'),
(2, 2, 'Sumatriptan', '50 mg', 'As directed'),
(3, 3, 'Vitamin D3', '1000 IU', 'Once daily'),
(4, 4, 'Melatonin', '3 mg', 'Once nightly'),
(5, 5, 'Naproxen', '250 mg', 'As directed'),
(6, 6, 'Hydrocortisone Cream', '1%', 'Twice daily'),
(7, 7, 'Multivitamin', '1 tablet', 'Once daily'),
(8, 8, 'Cetirizine', '10 mg', 'Once daily'),
(9, 9, 'Metoprolol', '25 mg', 'As directed'),
(10, 10, 'Acetaminophen', '500 mg', 'As needed'),
(11, 11, 'Vitamin B12', '1000 mcg', 'Once daily'),
(12, 12, 'Multivitamin', '1 tablet', 'Once daily'),
(13, 13, 'Vitamin D3', '1000 IU', 'Once daily'),
(14, 14, 'Meclizine', '25 mg', 'As directed'),
(15, 15, 'Lisinopril', '10 mg', 'Once daily');
 
-- Milestone 4: Populate the Account table with 15 patient records and 15 doctor records
-- Plaintext demo passwords for testing 
-- Patient 1: James : eK0hDDlg2sxaMIskjzcr1PH9
-- Patient 2: Sarah : GpPkmZ6RyLC2CTmrSBc8JQLk
-- Patient 3: Michael : haBdc0XnlHSr2txNuUQhdJA8
-- Patient 4: Emily : TCxSANn2qL0pLaQ3WYRgfjqv
-- Patient 5: Daniel : y2XdVbvWZioNtyb71uGEWJtM
-- Patient 6: Jessica : j2KOleXLWByQToKHfl5hAtxR
-- Patient 7: David : Cj8H8eEJ8GuJdovBkoN8wKKS
-- Patient 8: Ashley : 82ypzD1S7DcHSdu8HQY3xGcB
-- Patient 9: Christopher : 5g8ugF8d2RRaWZxn0o62B2Xz
-- Patient 10: Amanda : QF2KeHveWHbQPGv2TwThTqJb
-- Patient 11: Matthew : nJ8CcKYqS7f0klQ9eQHTaSlr
-- Patient 12: Olivia : 4xteFWHsHmvdhS1NsMghzBDS
-- Patient 13: Joshua : 1BWH3Bqamg53cvWj6BWe5kJd
-- Patient 14: Sophia : XB61HfosOFpggqcuQrrxVBe4
-- Patient 15: Ethan : B9h8COVTVsi5dnJZjUF1afci

-- Doctor 1: Robert : 6nTKzIrQwqE2BRB5gdGyCO3d
-- Doctor 2: Jennifer : sSZG6vK3Jbjz7NegOhuNxUXn
-- Doctor 3: William : HymSiq10fcISFNwFKnuDCu9a
-- Doctor 4: Elizabeth : jdG014hsS6L7r9UkQNNoRjsZ
-- Doctor 5: Richard : 0HODJrka0GskC8X5hdyC52aI
-- Doctor 6: Patricia : 3zCCEFeChaXIsM7aZwMtVff9
-- Doctor 7: Charles : zpNW0qhODyefwUNnWvnzixQf
-- Doctor 8: Rebecca : MMUcXfHDv2VsiOL12P3qU9Xq
-- Doctor 9: Jonathan : xn8oSdqKANZciiTQGOefIDWM
-- Doctor 10: Michelle : Xf3UA6zo78pKilxKyyDqampv
-- Doctor 11: Anthony : kc7EnS4UavZ7xxkkrzDrAvAI
-- Doctor 12: Laura : QTOnFOVffzE679xPsbmE2jTr
-- Doctor 13: Steven : WBUTEWvrPpFFcr4gQX4wBYfa
-- Doctor 14: Natalie : faYRRgOKLhK23ypGFGmUwaAe
-- Doctor 15: Kevin : OMhX54pANq1zJjDrOeRUTh5R

-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 1, 'pbkdf2:sha256:1000000$6be04bb00e37a71142d34349968fddbe$4819b2fc6d8bf8c7b96123a2dfb57748bd7ca287dcb61c3293f6d18f7f8c7a95');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 2, 'pbkdf2:sha256:1000000$b8d5f81303743eda471c9496b93a4383$e5ac8899c35794379027dfaa9ff02215ad49bc0d80572e8fc212d46131c8d04f');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 3, 'pbkdf2:sha256:1000000$4c08ce5d122c161764558d703c2b8ccc$787eb2da152c3b14c2345903575023ca7ca42ed1a3938cc4cfa956672ada9a46');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 4, 'pbkdf2:sha256:1000000$4c938aac1c51f9a37712475f5c7a6370$085232591d6691d8a66171974c015717d5e4e9c0b60e76de0751e83feede9994');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 5, 'pbkdf2:sha256:1000000$f586292b72051347f92546730a55caee$85a7541bc6b1c3c7d6dac058ebf4214b430f36652904ce189f7833e371a60148');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 6, 'pbkdf2:sha256:1000000$101d899547ac7e6dff20f6508bab170e$287aee466c56599c169861a8b4fee6d4e591356a4451508874207c72db3689b4');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 7, 'pbkdf2:sha256:1000000$a601587a78bb2d2a7c25f547ff006ac6$7c817a3b12b10b2b3f2494d11061583233d307e7a633e397a1b8c0f8af888511');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 8, 'pbkdf2:sha256:1000000$0915bb511a8d220f090585c9179461de$f4fcc8ba0a37df5b0552fab9cdacc1c618957befe0b73af242b554d9de48f8ae');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 9, 'pbkdf2:sha256:1000000$6dedbd48761cfd3fe263f44069839164$3ce1bc69e40e8b17c9cdc6ac1d2c54c2699c3ed84d2d0b745bb69d0209366e1e');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 10, 'pbkdf2:sha256:1000000$24f77d05c9729c6ead854ef6432385d3$b485a27537482c880bf2eec1ad2e9fa431cf563feeaefa2a721bf9b9ab8c4a2c');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 11, 'pbkdf2:sha256:1000000$8c731fa08cb29c977715e6014e1d0778$6d2f2d485a70ddff3e8fd810844785b94588831f4885ed84098d829203170161');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 12, 'pbkdf2:sha256:1000000$94727c499dff2ae5cf27edbf67ed4f7b$7b143313ba70702da65889df8bbddc553057cdc1c9138f1b71b3bdb93694338b');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 13, 'pbkdf2:sha256:1000000$d0f8b6f98ae80c2134399a20d9e75ea3$f9206b357f08a2c31953a84f806e1aea8e3cde17db121bf0f2ff23a5f8483a37');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 14, 'pbkdf2:sha256:1000000$9953f232d99fe8ad1efea355cef6ffa6$5cf13fdae40af841fc6b1a0ecf5d2f349d20859908609d5d6934b25f2874a70f');
-- INSERT INTO Account (role, patient_id, password_hash) VALUES ('patient', 15, 'pbkdf2:sha256:1000000$efc64e3c82bd7b172579ad81368dbede$a74121edceea6f809c32d4faa51de1e2492fb84ff3c67d6389539ee7394eb85a');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 1, 'pbkdf2:sha256:1000000$55339fc83b6a767acee0f6f481ca3c10$e02f4c0f458c7ba517fad858002f7f85860cad970600d55ea5463770715e6903');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 2, 'pbkdf2:sha256:1000000$2d5a173c775f9ca5549a94feeae7306a$840ba191445136f19b9637136175174fc3370ad8f6265f3bb7fbd4472f18c771');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 3, 'pbkdf2:sha256:1000000$3d446ccd1a8a80c30e2af1b47e3cf7d3$1337a87e6e42cb4765c281d72e7106a689bc39e7535936b790b865a49cb5bcd4');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 4, 'pbkdf2:sha256:1000000$08cd70a581fbb39a3592ae8f358a1276$538be5d8b6b5df33fe51f66629b6746ee6cff022cb361112d700ce4748f146f1');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 5, 'pbkdf2:sha256:1000000$4ea48a2230fe7799f6d52fdc24f1c86f$b70a1d35ab303d1cd9a6d15a5e191bf686513c4c69566066dc40a230a4c61ce2');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 6, 'pbkdf2:sha256:1000000$6a8f4a8037c72ee457e7895b99427213$9579a712f1886174af1a25afdca0fb3e9751c59035f11a77b3b59f147a5a30c0');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 7, 'pbkdf2:sha256:1000000$a6f7adddc26ece8212faff7d7d2f7021$26a630558268a4eddba31bcd0e5eb69b8fc1ae848a044f9e7f2efae404f2e2f6');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 8, 'pbkdf2:sha256:1000000$0e856d6e8f5d52101a3159d7b194ad4f$95f8c99bfe4a350dd04d7bde0f957bf3e200f0eba9288300d3b18316a250af36');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 9, 'pbkdf2:sha256:1000000$b0c473bd272077aefbec8d8bf20074d9$cc87db797a43203fcb44e1686290a8303fbca0ad6ee2d45bdbf262a6f1282423');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 10, 'pbkdf2:sha256:1000000$b13b65eec3e9b05e254a2bcf9ad9b3f2$8e93c30faaf79de3eff80eb15cdcf3502e31672019cf69019e0de250d479389a');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 11, 'pbkdf2:sha256:1000000$a57cb3bdf10903807edc06212f79a9f9$06f0d824393504ccd63d7154ded8a4f3703ecff412a383c811caa32059f2c5a5');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 12, 'pbkdf2:sha256:1000000$70879c90e8542126f012d1ca113c2156$244ba56d537bcd42c6d6ae4f5dc80c4e474a2ef8c6187135d56ef8f37ffe1a58');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 13, 'pbkdf2:sha256:1000000$d225777fe3feed86457d98caf97c1283$b282acba960da1c0a8e1b79722f9e844bb4c3d2468331c5edc9dedeac4612eb5');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 14, 'pbkdf2:sha256:1000000$98e80d6b282276305a7a1b355e320aa5$fdf60f9dd135ee13d53f3eba0950dd8866ce09ee61d750af9fe55a2cc048234c');
-- INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', 15, 'pbkdf2:sha256:1000000$44782f5ead6ef472499596b85478e3da$c8dcc0409ac26c8bd51bda712d3f5e718fac575d8ec165b79d94eb6a90c2f4d3');





