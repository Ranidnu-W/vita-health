"""Login, signup, doctor account activation and logout.

Routes:
    GET/POST /login            patients and doctors (role picked on the form)
    GET/POST /signup           new patients
    GET/POST /activate         doctors already added by the hospital set their password
    POST     /logout
    GET      /api/me           who is logged in (used by the pages' sidebars)

All queries here run as the vita_auth database user, which can only read and
write Account and see a few columns of Patient and Doctor.
"""
import re
from datetime import date, datetime, timedelta

import pymysql
from flask import Blueprint, jsonify, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash, generate_password_hash

from backend.db import execute, get_conn, query_one
from backend.security import csrf_token, current_user, home_for, login_required, safe_next

bp = Blueprint('auth', __name__)

MAX_FAILED_LOGINS = 5
LOCKOUT_MINUTES = 15
EMAIL_RE = re.compile(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')

# Checked when the email does not exist, so a wrong email takes as long as a
# wrong password and response times do not reveal which emails have accounts.
_DUMMY_HASH = generate_password_hash('not-a-real-password')

LOGIN_ERROR = 'Email or password is incorrect.'


def password_problem(password, confirm):
    if len(password) < 8:
        return 'Password must be at least 8 characters.'
    if len(password) > 128:
        return 'Password must be at most 128 characters.'
    if not re.search(r'[A-Za-z]', password) or not re.search(r'\d', password):
        return 'Password must contain at least one letter and one number.'
    if password != confirm:
        return 'Passwords do not match.'
    return None


def start_session(account_id, role, person_id, name):
    """Create a fresh session after login.

    session.clear() throws away anything from before login (including an old
    session id an attacker might have planted), then only the ids the server
    looked up are stored. Routes read them back through current_user().
    """
    session.clear()
    session.permanent = True  # expires after PERMANENT_SESSION_LIFETIME
    session['account_id'] = account_id
    session['role'] = role
    session['patient_id' if role == 'patient' else 'doctor_id'] = person_id
    session['name'] = name
    csrf_token()  # new CSRF token for the new session


# ------------------------------------------------------------------- login

@bp.route('/login', methods=['GET', 'POST'])
def login():
    user = current_user()
    if user:
        return redirect(home_for(user['role']))

    role = request.values.get('role', 'patient')
    if role not in ('patient', 'doctor'):
        role = 'patient'
    next_url = request.values.get('next', '')

    if request.method == 'GET':
        return render_template('auth/login.html', role=role, next=next_url, email='')

    email = request.form.get('email', '').strip().lower()
    password = request.form.get('password', '')

    def fail(message):
        return render_template('auth/login.html', role=role, next=next_url,
                               email=email, error=message), 401

    if not email or not password:
        return fail(LOGIN_ERROR)

    if role == 'patient':
        account = query_one('auth', """
            SELECT a.account_id, a.password_hash, a.failed_logins, a.locked_until,
                   p.patient_id AS person_id, p.first_name, p.last_name
              FROM Account a
              JOIN Patient p ON p.patient_id = a.patient_id
             WHERE p.email = %s AND a.role = 'patient'
        """, (email,))
    else:
        account = query_one('auth', """
            SELECT a.account_id, a.password_hash, a.failed_logins, a.locked_until,
                   d.doctor_id AS person_id, d.first_name, d.last_name
              FROM Account a
              JOIN Doctor d ON d.doctor_id = a.doctor_id
             WHERE d.email = %s AND a.role = 'doctor'
        """, (email,))

    if account is None:
        check_password_hash(_DUMMY_HASH, password)
        return fail(LOGIN_ERROR)

    now = datetime.now()
    if account['locked_until'] and account['locked_until'] > now:
        minutes = int((account['locked_until'] - now).total_seconds() // 60) + 1
        return fail(f'Too many failed attempts. Try again in {minutes} minute(s).')

    if not check_password_hash(account['password_hash'], password):
        failed = account['failed_logins'] + 1
        if failed >= MAX_FAILED_LOGINS:
            execute('auth', """
                UPDATE Account SET failed_logins = 0, locked_until = %s WHERE account_id = %s
            """, (now + timedelta(minutes=LOCKOUT_MINUTES), account['account_id']))
            return fail(f'Too many failed attempts. Try again in {LOCKOUT_MINUTES} minutes.')
        execute('auth', 'UPDATE Account SET failed_logins = %s WHERE account_id = %s',
                (failed, account['account_id']))
        return fail(LOGIN_ERROR)

    execute('auth', """
        UPDATE Account SET failed_logins = 0, locked_until = NULL, last_login = %s
         WHERE account_id = %s
    """, (now, account['account_id']))

    name = f"{account['first_name']} {account['last_name']}"
    if role == 'doctor':
        name = f'Dr. {name}'
    start_session(account['account_id'], role, account['person_id'], name)
    return redirect(safe_next(next_url, role))


# ------------------------------------------------------------------- patient signup

@bp.route('/signup', methods=['GET', 'POST'])
def signup():
    if current_user():
        return redirect(home_for(session['role']))

    if request.method == 'GET':
        return render_template('auth/signup.html', form={})

    form = {k: request.form.get(k, '').strip() for k in
            ('first_name', 'last_name', 'date_of_birth', 'gender', 'phone', 'email')}
    form['email'] = form['email'].lower()
    password = request.form.get('password', '')
    confirm = request.form.get('confirm', '')

    def fail(message):
        return render_template('auth/signup.html', form=form, error=message), 400

    if not form['first_name'] or not form['last_name']:
        return fail('Please enter your first and last name.')
    if len(form['first_name']) > 50 or len(form['last_name']) > 50:
        return fail('Names must be 50 characters or fewer.')
    if not EMAIL_RE.match(form['email']) or len(form['email']) > 100:
        return fail('Please enter a valid email address.')
    try:
        dob = date.fromisoformat(form['date_of_birth'])
    except ValueError:
        return fail('Please enter your date of birth.')
    if dob >= date.today() or dob.year < 1900:
        return fail('Please enter a valid date of birth.')
    if len(form['phone']) > 20 or len(form['gender']) > 20:
        return fail('Phone or gender is too long.')
    problem = password_problem(password, confirm)
    if problem:
        return fail(problem)

    # Patient row and Account row are created together or not at all.
    conn = get_conn('auth')
    try:
        with conn.cursor() as cur:
            cur.execute("""
                INSERT INTO Patient (first_name, last_name, date_of_birth, gender, phone, email)
                VALUES (%s, %s, %s, %s, %s, %s)
            """, (form['first_name'], form['last_name'], dob,
                  form['gender'] or None, form['phone'] or None, form['email']))
            patient_id = cur.lastrowid
            cur.execute("""
                INSERT INTO Account (role, patient_id, password_hash)
                VALUES ('patient', %s, %s)
            """, (patient_id, generate_password_hash(password)))
            account_id = cur.lastrowid
        conn.commit()
    except pymysql.err.IntegrityError:
        conn.rollback()
        return fail('An account with this email already exists. Try logging in instead.')
    except Exception:
        conn.rollback()
        raise

    start_session(account_id, 'patient', patient_id, f"{form['first_name']} {form['last_name']}")
    return redirect(home_for('patient'))


# ------------------------------------------------------------------- doctor activation

@bp.route('/activate', methods=['GET', 'POST'])
def activate():
    """Doctors cannot sign themselves up. The hospital adds them to the Doctor
    table, and the doctor proves who they are with their email and license
    number before choosing a password."""
    if current_user():
        return redirect(home_for(session['role']))

    if request.method == 'GET':
        return render_template('auth/activate.html', email='')

    email = request.form.get('email', '').strip().lower()
    license_no = request.form.get('license_no', '').strip()
    password = request.form.get('password', '')
    confirm = request.form.get('confirm', '')

    def fail(message):
        return render_template('auth/activate.html', email=email, error=message), 400

    problem = password_problem(password, confirm)
    if problem:
        return fail(problem)

    doctor = query_one('auth', """
        SELECT d.doctor_id, d.first_name, d.last_name, d.license_no
          FROM Doctor d
         WHERE d.email = %s
    """, (email,))
    # Same message whether the email, the license or an existing account is the problem.
    vague = "We couldn't match those details to a doctor without an account. Check them, or log in if you already activated."
    if doctor is None or doctor['license_no'] != license_no:
        return fail(vague)

    try:
        account_id = execute('auth', """
            INSERT INTO Account (role, doctor_id, password_hash) VALUES ('doctor', %s, %s)
        """, (doctor['doctor_id'], generate_password_hash(password)))
    except pymysql.err.IntegrityError:
        return fail(vague)

    start_session(account_id, 'doctor', doctor['doctor_id'],
                  f"Dr. {doctor['first_name']} {doctor['last_name']}")
    return redirect(home_for('doctor'))


# ------------------------------------------------------------------- logout and me

@bp.post('/logout')
def logout():
    session.clear()
    return redirect(url_for('auth.login'))


@bp.get('/api/me')
@login_required
def me():
    user = current_user()
    # csrf_token lets JavaScript pages send it in an X-CSRF-Token header if they post forms.
    data = {'role': user['role'], 'name': user['name'], 'csrf_token': csrf_token()}
    if user['role'] == 'doctor':
        row = query_one('doctor', """
            SELECT d.specialty, h.name AS clinic
              FROM Doctor d JOIN Hospital h ON h.hospital_id = d.hospital_id
             WHERE d.doctor_id = %s
        """, (user['doctor_id'],))
        data.update(row or {})
    return jsonify(data)
