# Chat Procedures Contract

By: Deyon. Last updated 11/24.

- **Feedback by:** Wed 11/25, 11:59pm. After that we treat this as final.
- **Procedures ready by:** Fri 11/27, so we have the weekend to hook up the chat and test.

The chat never writes or runs SQL on its own. Every tool the assistant can use calls exactly one of the stored procedures below. This doc is what the chat side (Deyon) and the procedures/security side (Jacob, Anu) agree on: what each procedure takes, what it returns, and what errors it raises. How you write each one is up to you, as long as it behaves the way it's described here.

If anything needs to change after the 11/25 deadline, post it in the group chat first and then update this doc.

---

## 1. Conventions

- **File:** put the procedures in a new file, `database/chat_procedures.sql`, imported after `advanced.sql`. The grants can go with the rest of the security SQL.
- **Naming:** `sp_` for procedures and `p_` for parameters, same as `advanced.sql`.
- **Types:** dates are `DATE` (`'YYYY-MM-DD'`) and times are `TIME` (`'HH:MM:SS'`).
- **Results:** each procedure returns one result set (a single `SELECT` at the end) with the columns listed below, in that order. If it raises an error, it returns nothing.
- **Errors:** every expected failure uses `SIGNAL SQLSTATE '45000'` with the message in the form `'<CODE>: <short message>'`, for example:

  `'SLOT_TAKEN: Dr. Mitchell is already booked at that time.'`

  The chat looks at the code before the colon to decide what to tell the patient, so the codes need to match this doc exactly. Keep the full message under 128 characters (MySQL's limit, same as in `sp_check_prescription_allergy`).
- **Security:** leave the procedures on the default `SQL SECURITY DEFINER`. That way the chat's database user only needs `EXECUTE` (see section 4).

## 2. The patient

The chat is only for logged-in patients. `p_patient_id` always comes from the Flask session, never from the assistant. The assistant can't see or pick a patient id, so one patient can't book anything or read anything for someone else.

**Active insurance:** an `Insurance` row for the patient where `start_date <= CURDATE()` and (`end_date IS NULL` or `end_date >= CURDATE()`).

**In-network:** `DoctorInsurancePlan` links the doctor to the `plan_type_id` of at least one of the patient's active insurance rows.

## 3. Procedures

### 3.1 `sp_list_specialties()`

Used so the assistant only picks specialties we actually have.

| Column | Type | Notes |
|---|---|---|
| `specialty` | VARCHAR | Distinct values from `Doctor.specialty` |
| `doctor_count` | INT | Number of doctors with that specialty |

Ordered by `specialty`. No errors.

### 3.2 `sp_get_patient_context(p_patient_id INT)`

Basic info about the patient the assistant is talking to. Returns one row.

| Column | Type | Notes |
|---|---|---|
| `patient_id` | INT | |
| `first_name` | VARCHAR | |
| `last_name` | VARCHAR | |
| `age` | INT | Whole years, from `date_of_birth` |
| `gender` | VARCHAR | Can be NULL |
| `allergies` | TEXT | e.g. `'Peanuts (Severe); Shellfish (Mild)'`, NULL if none |
| `active_plans` | TEXT | Provider names of active plans, e.g. `'MetroCare Health Insurance'`, NULL if none |
| `has_active_insurance` | TINYINT | 1 or 0 |

| Error code | When |
|---|---|
| `PATIENT_NOT_FOUND` | No patient with that id |

### 3.3 `sp_find_doctors(p_patient_id INT, p_specialty VARCHAR(50))`

In-network doctors for a specialty.

| Column | Type | Notes |
|---|---|---|
| `doctor_id` | INT | |
| `first_name` | VARCHAR | |
| `last_name` | VARCHAR | |
| `specialty` | VARCHAR | |
| `hospital_name` | VARCHAR | |
| `hospital_address` | VARCHAR | |
| `hospital_city` | VARCHAR | |
| `accepted_plan` | VARCHAR | The patient's plan (provider name) that this doctor takes |

Rules:
- Only doctors who are in-network for this patient. One row per doctor, even if more than one of the patient's plans matches.
- If the patient is 18 or older, leave out `Pediatrics`.
- Exact specialty match (the default collation already makes it case-insensitive).
- No matches is not an error. The chat will just tell the patient nobody in-network was found.
- Ordered by `last_name`, then `first_name`.

| Error code | When |
|---|---|
| `PATIENT_NOT_FOUND` | No patient with that id |
| `NO_ACTIVE_INSURANCE` | The patient has no active insurance |

### 3.4 `sp_get_available_slots(p_doctor_id INT, p_from_date DATE, p_days INT)`

Open appointment times for one doctor.

| Column | Type | Notes |
|---|---|---|
| `slot_date` | DATE | |
| `slot_time` | TIME | |
| `day_name` | VARCHAR | e.g. `'Monday'` |

We don't have a schedule table, so every doctor uses the same hours:
- Monday to Friday, every 30 minutes from `09:00:00` to `16:30:00` (16 slots a day).
- The earliest day you can book is tomorrow. If `p_from_date` is NULL or before tomorrow, start from tomorrow.
- `p_days` is how many calendar days to look ahead. If it's NULL or outside 1–14, use 7.
- A slot is open if the doctor has no appointment at that date and time, not counting `'Cancelled'` ones.
- Ordered by `slot_date`, then `slot_time`. No open slots is not an error.

| Error code | When |
|---|---|
| `DOCTOR_NOT_FOUND` | No doctor with that id |

### 3.5 `sp_book_appointment(p_patient_id INT, p_doctor_id INT, p_date DATE, p_time TIME, p_reason VARCHAR(255), p_symptoms TEXT, p_ai_summary TEXT, p_urgency VARCHAR(20))`

Books the appointment and saves its CarePacket in one transaction, so we never end up with only one of the two. New appointments get status `'Scheduled'`.

Check these in this order:

| Error code | When |
|---|---|
| `PATIENT_NOT_FOUND` | No patient with that id |
| `DOCTOR_NOT_FOUND` | No doctor with that id |
| `INVALID_URGENCY` | `p_urgency` isn't `'Routine'` or `'Priority'` |
| `INVALID_SLOT` | Not a valid slot under the rules in 3.4 (weekend, outside hours, not on the hour or half hour, or before tomorrow) |
| `AGE_MISMATCH` | The patient is 18 or older and the doctor is `Pediatrics` |
| `NOT_IN_NETWORK` | The doctor isn't in-network for the patient (this also covers having no active insurance) |
| `PATIENT_BUSY` | The patient already has a non-cancelled appointment at that date and time |
| `SLOT_TAKEN` | The doctor already has a non-cancelled appointment at that date and time |

Since several people can use the app at once, two patients could try to book the same slot at the same moment. Both might pass the `SLOT_TAKEN` check, and then the unique key rejects the second insert with MySQL error 1062. The procedure should catch 1062, roll back, and raise `SLOT_TAKEN`, so the chat handles both cases the same way.

On success it returns one row:

| Column | Type |
|---|---|
| `appointment_id` | INT |
| `packet_id` | INT |
| `doctor_first_name` | VARCHAR |
| `doctor_last_name` | VARCHAR |
| `specialty` | VARCHAR |
| `hospital_name` | VARCHAR |
| `appointment_date` | DATE |
| `appointment_time` | TIME |
| `urgency_level` | VARCHAR |

## 4. Database user for the chat

| User | Privileges |
|---|---|
| `vita_chat` | `EXECUTE` on the five procedures above and nothing else. No `SELECT`, `INSERT`, `UPDATE` or `DELETE` on any table. |

The procedures run with the definer's privileges, so this is all the chat needs. It also means that even if someone tricks the assistant, the most it can do is call these five procedures for the patient who's logged in. We can use this in part 3 of the report (DB-level security).

## 5. Schema fixes needed

1. **Cancelled appointments should free up the slot.** Right now `appointment_doctor_date_time_uk` is `UNIQUE (doctor_id, date, time)`, which also counts cancelled appointments, so a cancelled slot can never be booked again. It should only allow one non-cancelled appointment per doctor, date and time. One way to do it is a generated column that's NULL when `status = 'Cancelled'` and 1 otherwise, then put the unique key on `(doctor_id, date, time, <that column>)`. MySQL allows repeated NULLs in a unique key.
2. **`fn_is_doctor_available` should also ignore cancelled appointments**, so it matches.
3. **Seed data:** Doctor 15 doesn't accept any insurance plans, so the chat can never find or book them. Add at least one `DoctorInsurancePlan` row for them.

## 6. What the chat does on its side

This is all in the chat code, not the database. It's here so everyone knows how the assistant behaves.

- It doesn't diagnose. It asks about symptoms, picks a specialty, and writes a short summary for the doctor (`ai_summary`).
- For emergency symptoms (like chest pain with trouble breathing, or signs of a stroke) it tells the patient to call 911 instead of booking.
- Before calling `sp_book_appointment`, it shows the doctor, date and time and waits for the patient to say yes.
- It turns error codes into normal messages. For example, on `SLOT_TAKEN` it offers the next open times.
- Until the procedures are ready, I'm building the chat against mock data that uses the same columns and error codes.

## 7. How the chat plugs into Flask

- The chat is its own Flask blueprint with two routes: `GET /chat` for the page and `POST /api/chat` for messages.
- Both need a logged-in session with `session['role'] == 'patient'` and `session['patient_id']` set. If not, `/chat` redirects to login and `/api/chat` returns 401.
- Database settings come from a gitignored `.env` file: `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_CHAT_USER`, `DB_CHAT_PASSWORD`. The LLM API key goes in the same file as `LLM_API_KEY`. The README will explain how a grader sets these up.
