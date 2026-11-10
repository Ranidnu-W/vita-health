-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: localhost
-- Generation Time: Nov 10, 2026 at 04:02 AM
-- Server version: 10.4.28-MariaDB
-- PHP Version: 8.2.4

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `vita_health`
--
CREATE DATABASE IF NOT EXISTS `vita_health` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE `vita_health`;

DELIMITER $$
--
-- Procedures
--
DROP PROCEDURE IF EXISTS `sp_check_prescription_allergy`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_check_prescription_allergy` (IN `p_record_id` INT, IN `p_medication` VARCHAR(100))   BEGIN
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

DROP PROCEDURE IF EXISTS `sp_validate_payment_insurance`$$
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_validate_payment_insurance` (IN `p_appointment_id` INT, IN `p_insurance_id` INT)   BEGIN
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

--
-- Functions
--
DROP FUNCTION IF EXISTS `fn_is_doctor_available`$$
CREATE DEFINER=`root`@`localhost` FUNCTION `fn_is_doctor_available` (`p_doctor_id` INT, `p_date` DATE, `p_time` TIME) RETURNS TINYINT(4) READS SQL DATA BEGIN
    DECLARE v_count INT;

    SELECT COUNT(*)
      INTO v_count
      FROM Appointment
     WHERE doctor_id = p_doctor_id
       AND `date` = p_date
       AND `time` = p_time;

    RETURN IF(v_count = 0, 1, 0);
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `Allergy`
--

DROP TABLE IF EXISTS `Allergy`;
CREATE TABLE `Allergy` (
  `allergy_id` int(11) NOT NULL,
  `name` varchar(100) NOT NULL,
  `type` varchar(30) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Allergy`
--

INSERT INTO `Allergy` (`allergy_id`, `name`, `type`) VALUES
(1, 'Peanuts', 'Food'),
(2, 'Shellfish', 'Food'),
(3, 'Milk', 'Food'),
(4, 'Eggs', 'Food'),
(5, 'Wheat', 'Food'),
(6, 'Soy', 'Food'),
(7, 'Tree Nuts', 'Food'),
(8, 'Penicillin', 'Drug'),
(9, 'Sulfonamide Antibiotics', 'Drug'),
(10, 'Aspirin', 'Drug'),
(11, 'Ibuprofen', 'Drug'),
(12, 'Pollen', 'Environmental'),
(13, 'Dust Mites', 'Environmental'),
(14, 'Mold', 'Environmental'),
(15, 'Pet Dander', 'Environmental');

-- --------------------------------------------------------

--
-- Table structure for table `Appointment`
--

DROP TABLE IF EXISTS `Appointment`;
CREATE TABLE `Appointment` (
  `appointment_id` int(11) NOT NULL,
  `patient_id` int(11) NOT NULL,
  `doctor_id` int(11) NOT NULL,
  `date` date NOT NULL,
  `time` time NOT NULL,
  `reason` varchar(255) DEFAULT NULL,
  `status` varchar(20) NOT NULL DEFAULT 'Scheduled'
) ;

--
-- Dumping data for table `Appointment`
--

INSERT INTO `Appointment` (`appointment_id`, `patient_id`, `doctor_id`, `date`, `time`, `reason`, `status`) VALUES
(1, 1, 1, '2026-11-10', '09:00:00', 'Cardiology consultation for chest discomfort', 'Scheduled'),
(2, 2, 2, '2026-11-11', '10:30:00', 'Neurological evaluation for recurring headaches', 'Scheduled'),
(3, 3, 3, '2026-10-15', '11:00:00', 'Routine annual physical examination', 'Completed'),
(4, 4, 4, '2026-10-20', '09:30:00', 'General health consultation', 'Completed'),
(5, 5, 5, '2026-11-12', '14:00:00', 'Orthopedic consultation for knee pain', 'Scheduled'),
(6, 6, 6, '2026-10-22', '13:30:00', 'Dermatology evaluation for skin irritation', 'Completed'),
(7, 7, 7, '2026-11-13', '08:30:00', 'Oncology consultation and screening', 'Scheduled'),
(8, 8, 8, '2026-10-25', '10:00:00', 'Pediatric wellness consultation', 'Completed'),
(9, 9, 9, '2026-11-14', '11:30:00', 'Cardiology follow-up examination', 'Scheduled'),
(10, 10, 10, '2026-11-16', '15:00:00', 'Orthopedic evaluation for ankle discomfort', 'Scheduled'),
(11, 11, 11, '2026-10-28', '12:00:00', 'Emergency medicine follow-up consultation', 'Completed'),
(12, 12, 12, '2026-11-17', '09:00:00', 'Family medicine annual checkup', 'Scheduled'),
(13, 13, 13, '2026-11-18', '13:00:00', 'Oncology screening consultation', 'Scheduled'),
(14, 14, 14, '2026-10-30', '14:30:00', 'Neurological consultation for dizziness', 'Cancelled'),
(15, 15, 1, '2026-11-19', '10:00:00', 'Cardiology evaluation for elevated blood pressure', 'Scheduled');

-- --------------------------------------------------------

--
-- Table structure for table `CarePacket`
--

DROP TABLE IF EXISTS `CarePacket`;
CREATE TABLE `CarePacket` (
  `packet_id` int(11) NOT NULL,
  `appointment_id` int(11) NOT NULL,
  `symptoms` text NOT NULL,
  `ai_summary` text DEFAULT NULL,
  `urgency_level` varchar(20) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ;

--
-- Dumping data for table `CarePacket`
--

INSERT INTO `CarePacket` (`packet_id`, `appointment_id`, `symptoms`, `ai_summary`, `urgency_level`, `created_at`) VALUES
(1, 1, 'Intermittent chest discomfort and shortness of breath during physical activity', 'Patient reports chest discomfort and exertional shortness of breath. Prompt clinical assessment is recommended.', 'Priority', '2026-11-10 03:00:20'),
(2, 2, 'Recurring headaches, occasional dizziness, and sensitivity to light', 'Patient reports frequent headaches with dizziness and light sensitivity. Neurological evaluation is recommended.', 'Priority', '2026-11-10 03:00:20'),
(3, 3, 'No significant symptoms. Patient requesting an annual physical examination', 'Patient reports no current medical concerns and is seeking routine preventive care.', 'Routine', '2026-11-10 03:00:20'),
(4, 4, 'Occasional fatigue and difficulty sleeping', 'Patient reports fatigue and sleep disturbances. Routine clinical evaluation is recommended.', 'Routine', '2026-11-10 03:00:20'),
(5, 5, 'Persistent knee pain and stiffness after physical activity', 'Patient reports ongoing knee discomfort and reduced mobility following exercise. Orthopedic assessment is recommended.', 'Routine', '2026-11-10 03:00:20'),
(6, 6, 'Skin redness, itching, and irritation on both arms', 'Patient reports a localized itchy rash. Dermatological evaluation is recommended.', 'Routine', '2026-11-10 03:00:20'),
(7, 7, 'Unexplained weight loss, fatigue, and reduced appetite', 'Patient reports unexplained weight loss and persistent fatigue. Timely medical evaluation is recommended.', 'Priority', '2026-11-10 03:00:20'),
(8, 8, 'Mild seasonal allergies with sneezing and nasal congestion', 'Patient reports symptoms consistent with seasonal allergic rhinitis. Routine evaluation is recommended.', 'Routine', '2026-11-10 03:00:20'),
(9, 9, 'Occasional heart palpitations and mild chest discomfort', 'Patient reports intermittent palpitations and chest discomfort. Prompt cardiovascular evaluation is recommended.', 'Priority', '2026-11-10 03:00:20'),
(10, 10, 'Ankle discomfort, mild swelling, and difficulty walking after exercise', 'Patient reports ankle pain and swelling following physical activity. Orthopedic evaluation is recommended.', 'Routine', '2026-11-10 03:00:20'),
(11, 11, 'Persistent fatigue following a recent respiratory infection', 'Patient reports lingering fatigue after respiratory illness. Follow-up evaluation is recommended.', 'Routine', '2026-11-10 03:00:20'),
(12, 12, 'No significant symptoms. Patient requesting routine preventive screening', 'Patient seeks a routine health examination and preventive screening.', 'Routine', '2026-11-10 03:00:20'),
(13, 13, 'Persistent fatigue and unexplained swollen lymph nodes', 'Patient reports fatigue and enlarged lymph nodes. Timely medical assessment is recommended.', 'Priority', '2026-11-10 03:00:20'),
(14, 14, 'Recurring dizziness and occasional difficulty maintaining balance', 'Patient reports intermittent dizziness and balance disturbances. Neurological assessment is recommended.', 'Priority', '2026-11-10 03:00:20'),
(15, 15, 'Elevated blood pressure readings and occasional headaches', 'Patient reports elevated blood pressure readings and intermittent headaches. Cardiovascular evaluation is recommended.', 'Priority', '2026-11-10 03:00:20');

-- --------------------------------------------------------

--
-- Table structure for table `Doctor`
--

DROP TABLE IF EXISTS `Doctor`;
CREATE TABLE `Doctor` (
  `doctor_id` int(11) NOT NULL,
  `hospital_id` int(11) NOT NULL,
  `first_name` varchar(50) NOT NULL,
  `last_name` varchar(50) NOT NULL,
  `email` varchar(100) NOT NULL,
  `phone` varchar(20) DEFAULT NULL,
  `specialty` varchar(50) NOT NULL,
  `license_no` varchar(20) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Doctor`
--

INSERT INTO `Doctor` (`doctor_id`, `hospital_id`, `first_name`, `last_name`, `email`, `phone`, `specialty`, `license_no`) VALUES
(1, 1, 'Robert', 'Mitchell', 'robert.mitchell@vita-example.com', '718-555-0501', 'Cardiology', 'TEST-MD-1001'),
(2, 2, 'Jennifer', 'Parker', 'jennifer.parker@vita-example.com', '212-555-0502', 'Neurology', 'TEST-MD-1002'),
(3, 3, 'William', 'Scott', 'william.scott@vita-example.com', '718-555-0503', 'Internal Medicine', 'TEST-MD-1003'),
(4, 4, 'Elizabeth', 'Adams', 'elizabeth.adams@vita-example.com', '718-555-0504', 'Pediatrics', 'TEST-MD-1004'),
(5, 5, 'Richard', 'Nelson', 'richard.nelson@vita-example.com', '718-555-0505', 'Orthopedics', 'TEST-MD-1005'),
(6, 6, 'Patricia', 'Carter', 'patricia.carter@vita-example.com', '914-555-0506', 'Dermatology', 'TEST-MD-1006'),
(7, 7, 'Charles', 'Turner', 'charles.turner@vita-example.com', '516-555-0507', 'Oncology', 'TEST-MD-1007'),
(8, 8, 'Rebecca', 'Phillips', 'rebecca.phillips@vita-example.com', '718-555-0508', 'Pediatrics', 'TEST-MD-1008'),
(9, 9, 'Jonathan', 'Evans', 'jonathan.evans@vita-example.com', '212-555-0509', 'Cardiology', 'TEST-MD-1009'),
(10, 10, 'Michelle', 'Collins', 'michelle.collins@vita-example.com', '718-555-0510', 'Orthopedics', 'TEST-MD-1010'),
(11, 11, 'Anthony', 'Stewart', 'anthony.stewart@vita-example.com', '718-555-0511', 'Emergency Medicine', 'TEST-MD-1011'),
(12, 12, 'Laura', 'Morris', 'laura.morris@vita-example.com', '914-555-0512', 'Family Medicine', 'TEST-MD-1012'),
(13, 13, 'Steven', 'Rogers', 'steven.rogers@vita-example.com', '718-555-0513', 'Oncology', 'TEST-MD-1013'),
(14, 14, 'Natalie', 'Bennett', 'natalie.bennett@vita-example.com', '212-555-0514', 'Neurology', 'TEST-MD-1014'),
(15, 15, 'Kevin', 'Brooks', 'kevin.brooks@vita-example.com', '718-555-0515', 'Internal Medicine', 'TEST-MD-1015');

-- --------------------------------------------------------

--
-- Table structure for table `DoctorInsurancePlan`
--

DROP TABLE IF EXISTS `DoctorInsurancePlan`;
CREATE TABLE `DoctorInsurancePlan` (
  `doctor_id` int(11) NOT NULL,
  `plan_type_id` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `DoctorInsurancePlan`
--

INSERT INTO `DoctorInsurancePlan` (`doctor_id`, `plan_type_id`) VALUES
(1, 1),
(1, 3),
(1, 15),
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

-- --------------------------------------------------------

--
-- Table structure for table `Hospital`
--

DROP TABLE IF EXISTS `Hospital`;
CREATE TABLE `Hospital` (
  `hospital_id` int(11) NOT NULL,
  `name` varchar(100) NOT NULL,
  `address` varchar(255) DEFAULT NULL,
  `city` varchar(50) DEFAULT NULL,
  `state` char(2) DEFAULT NULL,
  `phone` varchar(20) DEFAULT NULL,
  `capacity` int(11) DEFAULT NULL,
  `type` varchar(30) DEFAULT NULL
) ;

--
-- Dumping data for table `Hospital`
--

INSERT INTO `Hospital` (`hospital_id`, `name`, `address`, `city`, `state`, `phone`, `capacity`, `type`) VALUES
(1, 'Brooklyn Central Hospital', '125 Atlantic Avenue', 'Brooklyn', 'NY', '718-555-0201', 450, 'General'),
(2, 'Manhattan University Hospital', '320 East 45th Street', 'New York', 'NY', '212-555-0202', 650, 'Teaching'),
(3, 'Queens Community Medical Center', '85 Queens Boulevard', 'Queens', 'NY', '718-555-0203', 300, 'General'),
(4, 'Bronx Regional Hospital', '410 Grand Concourse', 'Bronx', 'NY', '718-555-0204', 400, 'General'),
(5, 'Staten Island Medical Center', '275 Richmond Avenue', 'Staten Island', 'NY', '718-555-0205', 250, 'General'),
(6, 'Hudson Valley Medical Center', '150 Main Street', 'Yonkers', 'NY', '914-555-0206', 350, 'General'),
(7, 'Long Island University Hospital', '500 Hempstead Turnpike', 'Hempstead', 'NY', '516-555-0207', 550, 'Teaching'),
(8, 'Brooklyn Children Hospital', '200 Flatbush Avenue', 'Brooklyn', 'NY', '718-555-0208', 200, 'Specialty'),
(9, 'Manhattan Heart Institute', '75 Park Avenue', 'New York', 'NY', '212-555-0209', 180, 'Specialty'),
(10, 'Queens Orthopedic Center', '620 Northern Boulevard', 'Flushing', 'NY', '718-555-0210', 150, 'Specialty'),
(11, 'Bronx University Medical Center', '350 East 170th Street', 'Bronx', 'NY', '718-555-0211', 600, 'Teaching'),
(12, 'Westchester General Hospital', '90 Central Avenue', 'White Plains', 'NY', '914-555-0212', 320, 'General'),
(13, 'Brooklyn Cancer Institute', '450 Fulton Street', 'Brooklyn', 'NY', '718-555-0213', 220, 'Specialty'),
(14, 'New York Neurological Center', '180 Madison Avenue', 'New York', 'NY', '212-555-0214', 175, 'Specialty'),
(15, 'Queens Teaching Hospital', '275 Hillside Avenue', 'Jamaica', 'NY', '718-555-0215', 500, 'Teaching');

-- --------------------------------------------------------

--
-- Table structure for table `Insurance`
--

DROP TABLE IF EXISTS `Insurance`;
CREATE TABLE `Insurance` (
  `insurance_id` int(11) NOT NULL,
  `patient_id` int(11) NOT NULL,
  `plan_type_id` int(11) NOT NULL,
  `policy_no` varchar(30) NOT NULL,
  `start_date` date NOT NULL,
  `end_date` date DEFAULT NULL
) ;

--
-- Dumping data for table `Insurance`
--

INSERT INTO `Insurance` (`insurance_id`, `patient_id`, `plan_type_id`, `policy_no`, `start_date`, `end_date`) VALUES
(1, 1, 1, 'VITA-POL-1001', '2025-01-01', '2027-12-31'),
(2, 2, 2, 'VITA-POL-1002', '2024-06-15', '2027-06-14'),
(3, 3, 3, 'VITA-POL-1003', '2025-03-01', NULL),
(4, 4, 4, 'VITA-POL-1004', '2025-07-01', '2027-06-30'),
(5, 5, 5, 'VITA-POL-1005', '2024-11-01', '2027-10-31'),
(6, 6, 6, 'VITA-POL-1006', '2025-02-15', NULL),
(7, 7, 7, 'VITA-POL-1007', '2025-09-01', '2027-08-31'),
(8, 8, 8, 'VITA-POL-1008', '2026-01-01', '2027-12-31'),
(9, 9, 9, 'VITA-POL-1009', '2025-04-20', NULL),
(10, 10, 10, 'VITA-POL-1010', '2025-08-01', '2027-07-31'),
(11, 11, 11, 'VITA-POL-1011', '2024-12-01', '2027-11-30'),
(12, 12, 12, 'VITA-POL-1012', '2026-03-01', NULL),
(13, 13, 13, 'VITA-POL-1013', '2025-05-15', '2027-05-14'),
(14, 14, 14, 'VITA-POL-1014', '2025-10-01', '2027-09-30'),
(15, 15, 15, 'VITA-POL-1015', '2026-02-01', NULL);

-- --------------------------------------------------------

--
-- Table structure for table `Patient`
--

DROP TABLE IF EXISTS `Patient`;
CREATE TABLE `Patient` (
  `patient_id` int(11) NOT NULL,
  `first_name` varchar(50) NOT NULL,
  `last_name` varchar(50) NOT NULL,
  `date_of_birth` date NOT NULL,
  `gender` varchar(20) DEFAULT NULL,
  `phone` varchar(20) DEFAULT NULL,
  `email` varchar(100) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Patient`
--

INSERT INTO `Patient` (`patient_id`, `first_name`, `last_name`, `date_of_birth`, `gender`, `phone`, `email`) VALUES
(1, 'James', 'Wilson', '1998-04-12', 'Male', '212-555-0101', 'james.wilson@example.com'),
(2, 'Sarah', 'Johnson', '1985-09-23', 'Female', '718-555-0102', 'sarah.johnson@example.com'),
(3, 'Michael', 'Brown', '2001-02-15', 'Male', '347-555-0103', 'michael.brown@example.com'),
(4, 'Emily', 'Davis', '1992-11-08', 'Female', '646-555-0104', 'emily.davis@example.com'),
(5, 'Daniel', 'Martinez', '1978-06-30', 'Male', '917-555-0105', 'daniel.martinez@example.com'),
(6, 'Jessica', 'Anderson', '1995-03-19', 'Female', '212-555-0106', 'jessica.anderson@example.com'),
(7, 'David', 'Thompson', '1969-12-04', 'Male', '718-555-0107', 'david.thompson@example.com'),
(8, 'Ashley', 'Rodriguez', '2003-07-21', 'Female', '347-555-0108', 'ashley.rodriguez@example.com'),
(9, 'Christopher', 'Lee', '1988-01-14', 'Male', '646-555-0109', 'christopher.lee@example.com'),
(10, 'Amanda', 'Harris', '1999-10-27', 'Female', '917-555-0110', 'amanda.harris@example.com'),
(11, 'Matthew', 'Clark', '1975-05-06', 'Male', '212-555-0111', 'matthew.clark@example.com'),
(12, 'Olivia', 'Lewis', '2000-08-17', 'Female', '718-555-0112', 'olivia.lewis@example.com'),
(13, 'Joshua', 'Walker', '1990-12-25', 'Male', '347-555-0113', 'joshua.walker@example.com'),
(14, 'Sophia', 'Hall', '1982-04-09', 'Female', '646-555-0114', 'sophia.hall@example.com'),
(15, 'Ethan', 'Young', '1997-09-13', 'Male', '917-555-0115', 'ethan.young@example.com');

-- --------------------------------------------------------

--
-- Table structure for table `PatientAllergy`
--

DROP TABLE IF EXISTS `PatientAllergy`;
CREATE TABLE `PatientAllergy` (
  `patient_id` int(11) NOT NULL,
  `allergy_id` int(11) NOT NULL,
  `severity` varchar(20) NOT NULL,
  `reaction` varchar(255) DEFAULT NULL
) ;

--
-- Dumping data for table `PatientAllergy`
--

INSERT INTO `PatientAllergy` (`patient_id`, `allergy_id`, `severity`, `reaction`) VALUES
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

-- --------------------------------------------------------

--
-- Table structure for table `Payment`
--

DROP TABLE IF EXISTS `Payment`;
CREATE TABLE `Payment` (
  `payment_id` int(11) NOT NULL,
  `appointment_id` int(11) NOT NULL,
  `insurance_id` int(11) DEFAULT NULL,
  `amount` decimal(10,2) NOT NULL,
  `date` date NOT NULL,
  `method` varchar(20) NOT NULL,
  `status` varchar(20) NOT NULL DEFAULT 'Pending'
) ;

--
-- Dumping data for table `Payment`
--

INSERT INTO `Payment` (`payment_id`, `appointment_id`, `insurance_id`, `amount`, `date`, `method`, `status`) VALUES
(1, 1, 1, 150.00, '2026-11-10', 'Insurance', 'Pending'),
(2, 2, 2, 200.00, '2026-11-11', 'Insurance', 'Pending'),
(3, 3, 3, 75.00, '2026-10-15', 'Card', 'Paid'),
(4, 4, 4, 100.00, '2026-10-20', 'Insurance', 'Paid'),
(5, 5, 5, 250.00, '2026-11-12', 'Insurance', 'Pending'),
(6, 6, 6, 125.00, '2026-10-22', 'Card', 'Paid'),
(7, 7, 7, 300.00, '2026-11-13', 'Insurance', 'Pending'),
(8, 8, 8, 80.00, '2026-10-25', 'Insurance', 'Paid'),
(9, 9, 9, 175.00, '2026-11-14', 'Insurance', 'Pending'),
(10, 10, 10, 220.00, '2026-11-16', 'HSA', 'Pending'),
(11, 11, 11, 95.00, '2026-10-28', 'Cash', 'Paid'),
(12, 12, 12, 85.00, '2026-11-17', 'Insurance', 'Pending'),
(13, 13, 13, 350.00, '2026-11-18', 'Insurance', 'Pending'),
(14, 14, NULL, 0.00, '2026-10-30', 'Card', 'Failed'),
(15, 15, 15, 180.00, '2026-11-19', 'Insurance', 'Pending');

--
-- Triggers `Payment`
--
DROP TRIGGER IF EXISTS `trg_payment_bi`;
DELIMITER $$
CREATE TRIGGER `trg_payment_bi` BEFORE INSERT ON `Payment` FOR EACH ROW BEGIN
    CALL sp_validate_payment_insurance(NEW.appointment_id, NEW.insurance_id);
END
$$
DELIMITER ;
DROP TRIGGER IF EXISTS `trg_payment_bu`;
DELIMITER $$
CREATE TRIGGER `trg_payment_bu` BEFORE UPDATE ON `Payment` FOR EACH ROW BEGIN
    CALL sp_validate_payment_insurance(NEW.appointment_id, NEW.insurance_id);
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `Pharmacy`
--

DROP TABLE IF EXISTS `Pharmacy`;
CREATE TABLE `Pharmacy` (
  `pharmacy_id` int(11) NOT NULL,
  `name` varchar(100) NOT NULL,
  `address` varchar(255) DEFAULT NULL,
  `city` varchar(50) DEFAULT NULL,
  `state` char(2) DEFAULT NULL,
  `license_no` varchar(20) NOT NULL,
  `hours` varchar(50) DEFAULT NULL,
  `phone` varchar(20) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Pharmacy`
--

INSERT INTO `Pharmacy` (`pharmacy_id`, `name`, `address`, `city`, `state`, `license_no`, `hours`, `phone`) VALUES
(1, 'Brooklyn Community Pharmacy', '120 Flatbush Avenue', 'Brooklyn', 'NY', 'TEST-PH-1001', 'Mon-Fri 9AM-9PM', '718-555-0401'),
(2, 'Manhattan Family Pharmacy', '250 Lexington Avenue', 'New York', 'NY', 'TEST-PH-1002', 'Mon-Sat 8AM-10PM', '212-555-0402'),
(3, 'Queens Wellness Pharmacy', '85 Queens Boulevard', 'Queens', 'NY', 'TEST-PH-1003', 'Mon-Fri 9AM-8PM', '718-555-0403'),
(4, 'Bronx Care Pharmacy', '410 Grand Concourse', 'Bronx', 'NY', 'TEST-PH-1004', 'Mon-Sun 8AM-9PM', '718-555-0404'),
(5, 'Staten Island Health Pharmacy', '275 Richmond Avenue', 'Staten Island', 'NY', 'TEST-PH-1005', 'Mon-Fri 9AM-7PM', '718-555-0405'),
(6, 'Hudson Medical Pharmacy', '150 Main Street', 'Yonkers', 'NY', 'TEST-PH-1006', 'Mon-Sat 9AM-8PM', '914-555-0406'),
(7, 'Long Island Family Pharmacy', '500 Hempstead Turnpike', 'Hempstead', 'NY', 'TEST-PH-1007', 'Mon-Fri 8AM-9PM', '516-555-0407'),
(8, 'Brooklyn Heights Pharmacy', '75 Montague Street', 'Brooklyn', 'NY', 'TEST-PH-1008', 'Mon-Sun 9AM-10PM', '718-555-0408'),
(9, 'Midtown Prescription Center', '320 West 42nd Street', 'New York', 'NY', 'TEST-PH-1009', 'Mon-Fri 8AM-8PM', '212-555-0409'),
(10, 'Flushing Community Pharmacy', '620 Northern Boulevard', 'Flushing', 'NY', 'TEST-PH-1010', 'Mon-Sat 9AM-9PM', '718-555-0410'),
(11, 'Bronx Neighborhood Pharmacy', '350 East 170th Street', 'Bronx', 'NY', 'TEST-PH-1011', 'Mon-Fri 9AM-7PM', '718-555-0411'),
(12, 'Westchester Wellness Pharmacy', '90 Central Avenue', 'White Plains', 'NY', 'TEST-PH-1012', 'Mon-Sat 8AM-8PM', '914-555-0412'),
(13, 'Downtown Brooklyn Pharmacy', '450 Fulton Street', 'Brooklyn', 'NY', 'TEST-PH-1013', 'Mon-Sun 9AM-9PM', '718-555-0413'),
(14, 'Madison Medical Pharmacy', '180 Madison Avenue', 'New York', 'NY', 'TEST-PH-1014', 'Mon-Fri 8AM-9PM', '212-555-0414'),
(15, 'Jamaica Family Pharmacy', '275 Hillside Avenue', 'Jamaica', 'NY', 'TEST-PH-1015', 'Mon-Sat 9AM-8PM', '718-555-0415');

-- --------------------------------------------------------

--
-- Table structure for table `Plan_coverage`
--

DROP TABLE IF EXISTS `Plan_coverage`;
CREATE TABLE `Plan_coverage` (
  `coverage_id` int(11) NOT NULL,
  `plan_type_id` int(11) NOT NULL,
  `coverage_type` varchar(50) NOT NULL,
  `description` varchar(255) DEFAULT NULL,
  `coverage_percent` decimal(5,2) NOT NULL
) ;

--
-- Dumping data for table `Plan_coverage`
--

INSERT INTO `Plan_coverage` (`coverage_id`, `plan_type_id`, `coverage_type`, `description`, `coverage_percent`) VALUES
(1, 1, 'Primary Care', 'Routine physician visits and preventive care', 90.00),
(2, 2, 'Specialist', 'Consultations with specialized medical professionals', 80.00),
(3, 3, 'Prescription', 'Coverage for eligible prescription medications', 75.00),
(4, 4, 'Emergency Care', 'Emergency room visits and urgent treatment', 85.00),
(5, 5, 'Hospitalization', 'Inpatient hospital stays and medical treatment', 90.00),
(6, 6, 'Primary Care', 'Annual checkups and general medical consultations', 95.00),
(7, 7, 'Surgery', 'Medically necessary surgical procedures', 80.00),
(8, 8, 'Prescription', 'Generic and approved brand name medications', 70.00),
(9, 9, 'Mental Health', 'Behavioral health consultations and therapy', 85.00),
(10, 10, 'Specialist', 'Specialist visits with approved referrals', 75.00),
(11, 11, 'Dental', 'Routine dental examinations and preventive treatment', 60.00),
(12, 12, 'Vision', 'Eye examinations and corrective lenses', 65.00),
(13, 13, 'Cancer Treatment', 'Oncology consultations and approved cancer treatments', 90.00),
(14, 14, 'Physical Therapy', 'Rehabilitation and physical therapy sessions', 80.00),
(15, 15, 'Primary Care', 'Preventive screenings and routine physician services', 100.00);

-- --------------------------------------------------------

--
-- Table structure for table `Plan_type`
--

DROP TABLE IF EXISTS `Plan_type`;
CREATE TABLE `Plan_type` (
  `plan_type_id` int(11) NOT NULL,
  `provider_name` varchar(100) NOT NULL,
  `phone` varchar(20) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Plan_type`
--

INSERT INTO `Plan_type` (`plan_type_id`, `provider_name`, `phone`) VALUES
(1, 'MetroCare Health Insurance', '800-555-0301'),
(2, 'Empire Community Health', '800-555-0302'),
(3, 'Liberty Medical Insurance', '800-555-0303'),
(4, 'Atlantic Health Coverage', '800-555-0304'),
(5, 'United Metro Health', '800-555-0305'),
(6, 'Brooklyn Family Insurance', '800-555-0306'),
(7, 'Northeast Healthcare Plans', '800-555-0307'),
(8, 'Hudson Valley Health Coverage', '800-555-0308'),
(9, 'Premier Medical Benefits', '800-555-0309'),
(10, 'Citywide Health Insurance', '800-555-0310'),
(11, 'Queens Community Insurance', '800-555-0311'),
(12, 'Bronx Family Health Plans', '800-555-0312'),
(13, 'New Horizon Medical Coverage', '800-555-0313'),
(14, 'American Wellness Insurance', '800-555-0314'),
(15, 'Greater New York Health Plans', '800-555-0315');

-- --------------------------------------------------------

--
-- Table structure for table `Prescription`
--

DROP TABLE IF EXISTS `Prescription`;
CREATE TABLE `Prescription` (
  `prescription_id` int(11) NOT NULL,
  `record_id` int(11) NOT NULL,
  `pharmacy_id` int(11) NOT NULL,
  `medication_name` varchar(100) NOT NULL,
  `dosage` varchar(50) NOT NULL,
  `frequency` varchar(50) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Prescription`
--

INSERT INTO `Prescription` (`prescription_id`, `record_id`, `pharmacy_id`, `medication_name`, `dosage`, `frequency`) VALUES
(1, 1, 1, 'Acetaminophen', '500 mg', 'As needed'),
(2, 2, 2, 'Sumatriptan', '50 mg', 'As directed'),
(3, 3, 3, 'Vitamin D3', '1000 IU', 'Once daily'),
(4, 4, 4, 'Melatonin', '3 mg', 'Once nightly'),
(5, 5, 5, 'Naproxen', '250 mg', 'As directed'),
(6, 6, 6, 'Hydrocortisone Cream', '1%', 'Twice daily'),
(7, 7, 7, 'Multivitamin', '1 tablet', 'Once daily'),
(8, 8, 8, 'Cetirizine', '10 mg', 'Once daily'),
(9, 9, 9, 'Metoprolol', '25 mg', 'As directed'),
(10, 10, 10, 'Acetaminophen', '500 mg', 'As needed'),
(11, 11, 11, 'Vitamin B12', '1000 mcg', 'Once daily'),
(12, 12, 12, 'Multivitamin', '1 tablet', 'Once daily'),
(13, 13, 13, 'Vitamin D3', '1000 IU', 'Once daily'),
(14, 14, 14, 'Meclizine', '25 mg', 'As directed'),
(15, 15, 15, 'Lisinopril', '10 mg', 'Once daily');

--
-- Triggers `Prescription`
--
DROP TRIGGER IF EXISTS `trg_prescription_bi`;
DELIMITER $$
CREATE TRIGGER `trg_prescription_bi` BEFORE INSERT ON `Prescription` FOR EACH ROW BEGIN
    CALL sp_check_prescription_allergy(NEW.record_id, NEW.medication_name);
END
$$
DELIMITER ;
DROP TRIGGER IF EXISTS `trg_prescription_bu`;
DELIMITER $$
CREATE TRIGGER `trg_prescription_bu` BEFORE UPDATE ON `Prescription` FOR EACH ROW BEGIN
    CALL sp_check_prescription_allergy(NEW.record_id, NEW.medication_name);
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Table structure for table `Record`
--

DROP TABLE IF EXISTS `Record`;
CREATE TABLE `Record` (
  `record_id` int(11) NOT NULL,
  `appointment_id` int(11) NOT NULL,
  `diagnosis` varchar(255) NOT NULL,
  `treatment` varchar(255) DEFAULT NULL,
  `notes` text DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Dumping data for table `Record`
--

INSERT INTO `Record` (`record_id`, `appointment_id`, `diagnosis`, `treatment`, `notes`) VALUES
(1, 1, 'Chest discomfort under evaluation', 'Cardiovascular assessment planned', 'Provisional documentation. Appointment scheduled; diagnosis not yet confirmed.'),
(2, 2, 'Recurrent headaches under evaluation', 'Neurological evaluation planned', 'Provisional documentation. Patient scheduled for assessment of recurring headaches.'),
(3, 3, 'Routine preventive health examination', 'General wellness counseling and preventive screening', 'Completed annual physical examination. No significant concerns documented.'),
(4, 4, 'Fatigue and sleep disturbance', 'Sleep hygiene counseling and routine follow-up', 'Completed consultation. Patient advised to monitor sleep habits and fatigue.'),
(5, 5, 'Knee pain under evaluation', 'Orthopedic examination and mobility assessment planned', 'Provisional documentation. Patient scheduled for evaluation of knee discomfort.'),
(6, 6, 'Contact dermatitis', 'Topical skin care recommendations', 'Completed dermatology consultation. Symptoms consistent with localized skin irritation.'),
(7, 7, 'Unexplained weight loss under evaluation', 'Diagnostic evaluation planned', 'Provisional documentation. Further evaluation needed to investigate reported symptoms.'),
(8, 8, 'Seasonal allergic rhinitis', 'Allergen avoidance counseling', 'Completed consultation. Patient reports recurring seasonal allergy symptoms.'),
(9, 9, 'Heart palpitations under evaluation', 'Cardiovascular examination and ECG planned', 'Provisional documentation. Appointment scheduled for evaluation of intermittent palpitations.'),
(10, 10, 'Ankle pain under evaluation', 'Orthopedic evaluation and physical examination planned', 'Provisional documentation. Patient reports swelling and discomfort following exercise.'),
(11, 11, 'Post-infectious fatigue', 'Rest, hydration, and follow-up as needed', 'Completed follow-up consultation after recent respiratory illness.'),
(12, 12, 'Routine preventive health screening pending', 'Annual physical examination planned', 'Provisional documentation. Patient scheduled for routine preventive care.'),
(13, 13, 'Lymphadenopathy under evaluation', 'Clinical examination and diagnostic testing planned', 'Provisional documentation. Assessment planned for persistent swollen lymph nodes.'),
(14, 14, 'Dizziness reported; evaluation not completed', 'Neurological assessment to be rescheduled', 'Appointment was cancelled. No clinical examination or confirmed diagnosis recorded.'),
(15, 15, 'Elevated blood pressure readings under evaluation', 'Blood pressure monitoring and cardiovascular evaluation planned', 'Provisional documentation. Diagnosis pending examination.');

--
-- Triggers `Record`
--
DROP TRIGGER IF EXISTS `trg_record_bi`;
DELIMITER $$
CREATE TRIGGER `trg_record_bi` BEFORE INSERT ON `Record` FOR EACH ROW BEGIN
    IF TRIM(NEW.diagnosis) = '' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A medical record must include a diagnosis (provisional or confirmed).';
    END IF;
END
$$
DELIMITER ;
DROP TRIGGER IF EXISTS `trg_record_bu`;
DELIMITER $$
CREATE TRIGGER `trg_record_bu` BEFORE UPDATE ON `Record` FOR EACH ROW BEGIN
    IF TRIM(NEW.diagnosis) = '' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A medical record must include a diagnosis (provisional or confirmed).';
    END IF;
END
$$
DELIMITER ;

--
-- Indexes for dumped tables
--

--
-- Indexes for table `Allergy`
--
ALTER TABLE `Allergy`
  ADD PRIMARY KEY (`allergy_id`),
  ADD UNIQUE KEY `allergy_name_uk` (`name`);

--
-- Indexes for table `Appointment`
--
ALTER TABLE `Appointment`
  ADD PRIMARY KEY (`appointment_id`),
  ADD UNIQUE KEY `appointment_doctor_date_time_uk` (`doctor_id`,`date`,`time`),
  ADD KEY `appointment_patient_id_fk` (`patient_id`);

--
-- Indexes for table `CarePacket`
--
ALTER TABLE `CarePacket`
  ADD PRIMARY KEY (`packet_id`),
  ADD UNIQUE KEY `carepacket_appointment_id_uk` (`appointment_id`);

--
-- Indexes for table `Doctor`
--
ALTER TABLE `Doctor`
  ADD PRIMARY KEY (`doctor_id`),
  ADD UNIQUE KEY `doctor_email_uk` (`email`),
  ADD UNIQUE KEY `doctor_license_no_uk` (`license_no`),
  ADD KEY `doctor_hospital_id_fk` (`hospital_id`);

--
-- Indexes for table `DoctorInsurancePlan`
--
ALTER TABLE `DoctorInsurancePlan`
  ADD PRIMARY KEY (`doctor_id`,`plan_type_id`),
  ADD KEY `doctorinsuranceplan_plan_type_id_fk` (`plan_type_id`);

--
-- Indexes for table `Hospital`
--
ALTER TABLE `Hospital`
  ADD PRIMARY KEY (`hospital_id`);

--
-- Indexes for table `Insurance`
--
ALTER TABLE `Insurance`
  ADD PRIMARY KEY (`insurance_id`),
  ADD KEY `insurance_patient_id_fk` (`patient_id`),
  ADD KEY `insurance_plan_type_id_fk` (`plan_type_id`);

--
-- Indexes for table `Patient`
--
ALTER TABLE `Patient`
  ADD PRIMARY KEY (`patient_id`),
  ADD UNIQUE KEY `patient_email_uk` (`email`);

--
-- Indexes for table `PatientAllergy`
--
ALTER TABLE `PatientAllergy`
  ADD PRIMARY KEY (`patient_id`,`allergy_id`),
  ADD KEY `patientallergy_allergy_id_fk` (`allergy_id`);

--
-- Indexes for table `Payment`
--
ALTER TABLE `Payment`
  ADD PRIMARY KEY (`payment_id`),
  ADD KEY `payment_appointment_id_fk` (`appointment_id`),
  ADD KEY `payment_insurance_id_fk` (`insurance_id`);

--
-- Indexes for table `Pharmacy`
--
ALTER TABLE `Pharmacy`
  ADD PRIMARY KEY (`pharmacy_id`),
  ADD UNIQUE KEY `pharmacy_license_no_uk` (`license_no`);

--
-- Indexes for table `Plan_coverage`
--
ALTER TABLE `Plan_coverage`
  ADD PRIMARY KEY (`coverage_id`),
  ADD KEY `plan_coverage_plan_type_id_fk` (`plan_type_id`);

--
-- Indexes for table `Plan_type`
--
ALTER TABLE `Plan_type`
  ADD PRIMARY KEY (`plan_type_id`);

--
-- Indexes for table `Prescription`
--
ALTER TABLE `Prescription`
  ADD PRIMARY KEY (`prescription_id`),
  ADD KEY `prescription_record_id_fk` (`record_id`),
  ADD KEY `prescription_pharmacy_id_fk` (`pharmacy_id`);

--
-- Indexes for table `Record`
--
ALTER TABLE `Record`
  ADD PRIMARY KEY (`record_id`),
  ADD UNIQUE KEY `record_appointment_id_uk` (`appointment_id`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `Allergy`
--
ALTER TABLE `Allergy`
  MODIFY `allergy_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `Appointment`
--
ALTER TABLE `Appointment`
  MODIFY `appointment_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `CarePacket`
--
ALTER TABLE `CarePacket`
  MODIFY `packet_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `Doctor`
--
ALTER TABLE `Doctor`
  MODIFY `doctor_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `Hospital`
--
ALTER TABLE `Hospital`
  MODIFY `hospital_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `Insurance`
--
ALTER TABLE `Insurance`
  MODIFY `insurance_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `Patient`
--
ALTER TABLE `Patient`
  MODIFY `patient_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `Payment`
--
ALTER TABLE `Payment`
  MODIFY `payment_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `Pharmacy`
--
ALTER TABLE `Pharmacy`
  MODIFY `pharmacy_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `Plan_coverage`
--
ALTER TABLE `Plan_coverage`
  MODIFY `coverage_id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `Plan_type`
--
ALTER TABLE `Plan_type`
  MODIFY `plan_type_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `Prescription`
--
ALTER TABLE `Prescription`
  MODIFY `prescription_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- AUTO_INCREMENT for table `Record`
--
ALTER TABLE `Record`
  MODIFY `record_id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=16;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `Appointment`
--
ALTER TABLE `Appointment`
  ADD CONSTRAINT `appointment_doctor_id_fk` FOREIGN KEY (`doctor_id`) REFERENCES `Doctor` (`doctor_id`),
  ADD CONSTRAINT `appointment_patient_id_fk` FOREIGN KEY (`patient_id`) REFERENCES `Patient` (`patient_id`);

--
-- Constraints for table `CarePacket`
--
ALTER TABLE `CarePacket`
  ADD CONSTRAINT `carepacket_appointment_id_fk` FOREIGN KEY (`appointment_id`) REFERENCES `Appointment` (`appointment_id`);

--
-- Constraints for table `Doctor`
--
ALTER TABLE `Doctor`
  ADD CONSTRAINT `doctor_hospital_id_fk` FOREIGN KEY (`hospital_id`) REFERENCES `Hospital` (`hospital_id`);

--
-- Constraints for table `DoctorInsurancePlan`
--
ALTER TABLE `DoctorInsurancePlan`
  ADD CONSTRAINT `doctorinsuranceplan_doctor_id_fk` FOREIGN KEY (`doctor_id`) REFERENCES `Doctor` (`doctor_id`),
  ADD CONSTRAINT `doctorinsuranceplan_plan_type_id_fk` FOREIGN KEY (`plan_type_id`) REFERENCES `Plan_type` (`plan_type_id`);

--
-- Constraints for table `Insurance`
--
ALTER TABLE `Insurance`
  ADD CONSTRAINT `insurance_patient_id_fk` FOREIGN KEY (`patient_id`) REFERENCES `Patient` (`patient_id`),
  ADD CONSTRAINT `insurance_plan_type_id_fk` FOREIGN KEY (`plan_type_id`) REFERENCES `Plan_type` (`plan_type_id`);

--
-- Constraints for table `PatientAllergy`
--
ALTER TABLE `PatientAllergy`
  ADD CONSTRAINT `patientallergy_allergy_id_fk` FOREIGN KEY (`allergy_id`) REFERENCES `Allergy` (`allergy_id`),
  ADD CONSTRAINT `patientallergy_patient_id_fk` FOREIGN KEY (`patient_id`) REFERENCES `Patient` (`patient_id`);

--
-- Constraints for table `Payment`
--
ALTER TABLE `Payment`
  ADD CONSTRAINT `payment_appointment_id_fk` FOREIGN KEY (`appointment_id`) REFERENCES `Appointment` (`appointment_id`),
  ADD CONSTRAINT `payment_insurance_id_fk` FOREIGN KEY (`insurance_id`) REFERENCES `Insurance` (`insurance_id`);

--
-- Constraints for table `Plan_coverage`
--
ALTER TABLE `Plan_coverage`
  ADD CONSTRAINT `plan_coverage_plan_type_id_fk` FOREIGN KEY (`plan_type_id`) REFERENCES `Plan_type` (`plan_type_id`);

--
-- Constraints for table `Prescription`
--
ALTER TABLE `Prescription`
  ADD CONSTRAINT `prescription_pharmacy_id_fk` FOREIGN KEY (`pharmacy_id`) REFERENCES `Pharmacy` (`pharmacy_id`),
  ADD CONSTRAINT `prescription_record_id_fk` FOREIGN KEY (`record_id`) REFERENCES `Record` (`record_id`);

--
-- Constraints for table `Record`
--
ALTER TABLE `Record`
  ADD CONSTRAINT `record_appointment_id_fk` FOREIGN KEY (`appointment_id`) REFERENCES `Appointment` (`appointment_id`);

--
-- CHECK constraints (phpMyAdmin export omits them on MariaDB)
--
ALTER TABLE Plan_coverage
ADD CONSTRAINT plan_coverage_percent_ck
CHECK (coverage_percent BETWEEN 0 AND 100);

ALTER TABLE Appointment
ADD CONSTRAINT appointment_status_ck
CHECK (status IN ('Scheduled', 'Completed', 'Cancelled'));

ALTER TABLE Insurance
ADD CONSTRAINT insurance_dates_ck
CHECK (end_date IS NULL OR end_date >= start_date);

ALTER TABLE Payment
ADD CONSTRAINT payment_amount_ck
CHECK (amount >= 0);

ALTER TABLE Payment
ADD CONSTRAINT payment_method_ck
CHECK (method IN ('Card', 'Cash', 'HSA', 'Insurance'));

ALTER TABLE Payment
ADD CONSTRAINT payment_status_ck
CHECK (status IN ('Pending', 'Paid', 'Failed'));

ALTER TABLE CarePacket
ADD CONSTRAINT carepacket_urgency_ck
CHECK (urgency_level IN ('Routine', 'Priority'));

ALTER TABLE PatientAllergy
ADD CONSTRAINT patientallergy_severity_ck
CHECK (severity IN ('Mild', 'Moderate', 'Severe'));

ALTER TABLE Hospital
ADD CONSTRAINT hospital_capacity_ck
CHECK (capacity IS NULL OR capacity >= 0);

COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;