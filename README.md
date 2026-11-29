# Vita Health

Vita Health is a web application for a hospital network, built on a MySQL database. Patients describe their symptoms to a chat-based health assistant, which helps them book an appointment with an in-network doctor and prepares a care packet the doctor can review before the visit. The database also tracks medical records, prescriptions, insurance coverage, and payments.

Course project for CS-UY 3083 Introduction to Databases, NYU Tandon, Fall 2026.

## Team

Team Elite Syndicate

- Jacob Kinyua
- Derrick Kessie
- Deyon Wijewardana
- Anu Nyamdorj

## Repository Structure

```
database/
  schema.sql           Table definitions (CREATE TABLE), including Account for logins
  seed_data.sql        Sample data
  seed_accounts.sql    Demo login accounts for the sample patients and doctors
  advanced.sql         Triggers, stored procedures, and functions
  security.sql         Database users, roles and privileges
  chat_procedures.sql  Stored procedures the AI chat calls
backend/
  app.py               Flask app
  db.py                Database connections, one MySQL user per part of the app
  security.py          Login checks, role checks, CSRF protection
  auth.py              Login, signup, doctor activation, logout
  patient.py           Patient pages
  chat/                AI assistant page and the code that calls the chat procedures
frontend/
  doctor_UI/           Doctor pages
```

## Database Setup

The project uses MySQL 8.0, run locally through MAMP and managed with phpMyAdmin.

1. Install [MAMP](https://www.mamp.info) (macOS) or [XAMPP](https://www.apachefriends.org) (Windows/Linux).
2. Start the Apache and MySQL servers and open phpMyAdmin.
3. Create a database, for example `vita_health`. Any name works: the SQL files never name the database, so they run in whichever one you select (on the hosted server it is called `railway`).
4. Select that database, open the Import tab, and import the files from `database/` in this order:
   1. `schema.sql`
   2. `seed_data.sql`
   3. `seed_accounts.sql`
   4. `advanced.sql`
   5. `security.sql`
   6. `chat_procedures.sql`

Default MAMP connection settings: host `localhost`, port `8889`, user `root`, password `root`.

## Workflow

Each team member runs their own local copy of the database. The `.sql` files in this repository are the shared source of truth.

- Make every schema or data change in the appropriate `.sql` file and commit it. Changes made only in phpMyAdmin are not shared with the rest of the team.
- After pulling changes, rebuild your local database by re-importing the files in the order above.
- Pull before starting work and keep commits focused on a single change.

## Running the App

1. Install Python 3.10 or newer, then from the repo root run `pip install -r requirements.txt`.
2. Copy `.env.example` to `.env` and fill in the database host, the passwords for the MySQL users from `security.sql`, a `SECRET_KEY`, and an `LLM_API_KEY` for the chat (see `backend/chat/README.md`). Never commit `.env`.
3. Run `flask --app backend.app run` and open http://127.0.0.1:5000.

Demo logins: any patient or doctor email from `seed_data.sql` with the password `VitaDemo2026!`. Doctor 15 (kevin.brooks@vita-example.com, license TEST-MD-1015) has no account yet, to try the doctor activation page.
