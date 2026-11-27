"""Calls the chat's stored procedures (database/chat_procedures.sql).

Everything runs as the vita_chat database user, which can only EXECUTE these
five procedures. Columns and error codes follow docs/ai_procedures_contract.md.
"""

import datetime
import decimal

import pymysql

from backend.db import get_conn

SIGNAL_ERRNO = 1644  # what MySQL reports for SIGNAL SQLSTATE '45000'


class ProcedureError(Exception):
    """An expected error raised by a procedure, e.g. 'SLOT_TAKEN: ...'."""

    def __init__(self, code, message):
        super().__init__(f"{code}: {message}")
        self.code = code
        self.message = message


def to_json_value(value):
    """Turn MySQL types into plain JSON values."""
    if isinstance(value, datetime.timedelta):  # TIME columns come back as timedelta
        total = int(value.total_seconds())
        return f"{total // 3600:02d}:{total % 3600 // 60:02d}:{total % 60:02d}"
    if isinstance(value, (datetime.date, datetime.time)):
        return value.isoformat()
    if isinstance(value, decimal.Decimal):
        return float(value)
    if isinstance(value, bytes):
        return value.decode()
    return value


def _call(name, args):
    """CALL a procedure and return its result set as a list of dicts."""
    conn = get_conn("chat")
    placeholders = ", ".join(["%s"] * len(args))
    try:
        with conn.cursor() as cur:
            cur.execute(f"CALL {name}({placeholders})", args)
            rows = cur.fetchall()
        # Commit after every call so the next one sees fresh data (e.g. a slot
        # someone else just booked) instead of this request's old snapshot.
        conn.commit()
    except pymysql.MySQLError as err:
        conn.rollback()
        errno = err.args[0] if err.args else None
        msg = err.args[1] if len(err.args) > 1 else ""
        if errno == SIGNAL_ERRNO and ":" in msg:
            code, _, message = msg.partition(":")
            raise ProcedureError(code.strip(), message.strip()) from err
        raise
    return [{col: to_json_value(val) for col, val in row.items()} for row in rows]


class Procedures:
    def list_specialties(self):
        return _call("sp_list_specialties", [])

    def get_patient_context(self, patient_id):
        rows = _call("sp_get_patient_context", [patient_id])
        return rows[0] if rows else None

    def find_doctors(self, patient_id, specialty):
        return _call("sp_find_doctors", [patient_id, specialty])

    def get_available_slots(self, doctor_id, from_date, days):
        return _call("sp_get_available_slots", [doctor_id, from_date, days])

    def book_appointment(self, patient_id, doctor_id, date, time, reason,
                         symptoms, ai_summary, urgency):
        rows = _call(
            "sp_book_appointment",
            [patient_id, doctor_id, date, time, reason, symptoms, ai_summary, urgency],
        )
        return rows[0] if rows else None


_procedures = Procedures()


def get_procedures():
    return _procedures
