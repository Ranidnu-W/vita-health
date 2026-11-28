"""Database connections.

Each part of the app connects as its own MySQL user (see database/security.sql),
so a bug or injection in one part can only reach the tables that part is allowed to use:

    'auth'     login, signup, account activation
    'patient'  patient pages
    'doctor'   doctor pages
    'chat'     AI chat (EXECUTE on its stored procedures only)

Usage in a route:

    from backend.db import query, execute

    rows = query('patient', 'SELECT * FROM Appointment WHERE patient_id = %s', (patient_id,))
    execute('doctor', 'UPDATE Appointment SET status = %s WHERE appointment_id = %s', ('Completed', 7))

Always pass values as the params tuple, never with f-strings or +, so every
query is parameterized and safe from SQL injection.
"""
import os

import pymysql
from flask import g

KINDS = ('auth', 'patient', 'doctor', 'chat')


def _connect(kind):
    prefix = f'DB_{kind.upper()}_'
    user = os.environ.get(prefix + 'USER')
    password = os.environ.get(prefix + 'PASSWORD')
    if not user or password is None:
        raise RuntimeError(f'{prefix}USER and {prefix}PASSWORD must be set in .env')
    return pymysql.connect(
        host=os.environ.get('DB_HOST', 'localhost'),
        port=int(os.environ.get('DB_PORT', '3306')),
        database=os.environ.get('DB_NAME', 'vita_health'),
        user=user,
        password=password,
        cursorclass=pymysql.cursors.DictCursor,
        autocommit=False,
        charset='utf8mb4',
    )


def get_conn(kind):
    """One connection per database user per request, closed when the request ends."""
    if kind not in KINDS:
        raise ValueError(f'unknown connection kind: {kind}')
    conns = g.setdefault('db_conns', {})
    if kind not in conns:
        conns[kind] = _connect(kind)
    return conns[kind]


def query(kind, sql, params=()):
    """Run a SELECT (or CALL) and return all rows as dicts."""
    with get_conn(kind).cursor() as cur:
        cur.execute(sql, params)
        return cur.fetchall()


def query_one(kind, sql, params=()):
    rows = query(kind, sql, params)
    return rows[0] if rows else None

def query_all(kind, sql, params=()):
    """Run a SELECT and return all matching rows."""
    return query(kind, sql, params)


def execute(kind, sql, params=()):
    """Run an INSERT, UPDATE or DELETE and commit. Returns the new row id for inserts."""
    conn = get_conn(kind)
    try:
        with conn.cursor() as cur:
            cur.execute(sql, params)
            last_id = cur.lastrowid
        conn.commit()
        return last_id
    except Exception:
        conn.rollback()
        raise

def execute_update(kind, sql, params=()):
    """Run an UPDATE or DELETE and return affected rows."""

    conn = get_conn(kind)

    try:
        with conn.cursor() as cur:
            cur.execute(sql, params)
            affected_rows = cur.rowcount

        conn.commit()

        return affected_rows

    except Exception:
        conn.rollback()
        raise
    
def close_all(exc=None):
    for conn in g.pop('db_conns', {}).values():
        try:
            conn.close()
        except Exception:
            pass


def init_app(app):
    app.teardown_appcontext(close_all)
