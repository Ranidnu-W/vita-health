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
  schema.sql      Table definitions (CREATE TABLE)
  seed_data.sql   Sample data
  queries.sql     Queries used by the application
  advanced.sql    Triggers, stored procedures, and functions
```

## Database Setup

The project uses MySQL 8.0, run locally through MAMP and managed with phpMyAdmin.

1. Install [MAMP](https://www.mamp.info) (macOS) or [XAMPP](https://www.apachefriends.org) (Windows/Linux).
2. Start the Apache and MySQL servers and open phpMyAdmin.
3. Create a database named `vita_health`.
4. Select `vita_health`, open the Import tab, and import the files from `database/` in this order:
   1. `schema.sql`
   2. `seed_data.sql`
   3. `advanced.sql`

Default MAMP connection settings: host `localhost`, port `8889`, user `root`, password `root`.

## Workflow

Each team member runs their own local copy of the database. The `.sql` files in this repository are the shared source of truth.

- Make every schema or data change in the appropriate `.sql` file and commit it. Changes made only in phpMyAdmin are not shared with the rest of the team.
- After pulling changes, rebuild your local database by re-importing the files in the order above.
- Pull before starting work and keep commits focused on a single change.
