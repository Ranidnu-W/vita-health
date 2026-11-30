"""Patient pages: appointments, prescriptions, payments, account.

Every query runs as the vita_patient database user and filters by the patient id
from the login session (current_user()), never by an id sent in the request.
When a route acts on one row (cancel an appointment, pay a bill, delete a
policy), the WHERE clause also checks that the row belongs to this patient, so
changing the id in the URL cannot reach someone else's data.
"""
import csv
import io
from datetime import date

import pymysql
from flask import (Blueprint, Response, flash, jsonify, redirect, render_template,
                   request, url_for)

from backend.db import execute, query, query_one
from backend.security import current_user, patient_required

bp = Blueprint('patient', __name__)

PAY_METHODS = ('Card', 'HSA', 'Cash', 'Insurance')
SEVERITIES = ('Mild', 'Moderate', 'Severe')


def me():
    return current_user()['patient_id']


@bp.app_context_processor
def sidebar_info():
    """Insurance plan and upcoming visit count for the sidebar on every patient page."""
    user = current_user()
    if not user or user['role'] != 'patient':
        return {}
    try:
        info = query_one('patient', """
            SELECT (SELECT GROUP_CONCAT(DISTINCT pt.provider_name ORDER BY pt.provider_name SEPARATOR ', ')
                      FROM Insurance i JOIN Plan_type pt ON pt.plan_type_id = i.plan_type_id
                     WHERE i.patient_id = %s AND i.start_date <= CURDATE()
                       AND (i.end_date IS NULL OR i.end_date >= CURDATE())) AS plan,
                   (SELECT COUNT(*) FROM Appointment
                     WHERE patient_id = %s AND status = 'Scheduled' AND date >= CURDATE()) AS upcoming
        """, (user['patient_id'], user['patient_id']))
    except pymysql.MySQLError:
        info = None
    return {'sidebar': info or {}}


# ===================================================================== appointments

@bp.get('/patient/appointments')
@patient_required
def appointments():
    rows = query('patient', """
        SELECT a.appointment_id, a.date, a.time, a.reason, a.status,
               d.first_name AS doctor_first, d.last_name AS doctor_last, d.specialty,
               h.name AS hospital, h.address, h.city,
               (cp.packet_id IS NOT NULL) AS has_packet, cp.urgency_level,
               r.diagnosis
          FROM Appointment a
          JOIN Doctor d       ON d.doctor_id = a.doctor_id
          JOIN Hospital h     ON h.hospital_id = d.hospital_id
          LEFT JOIN CarePacket cp ON cp.appointment_id = a.appointment_id
          LEFT JOIN Record r      ON r.appointment_id = a.appointment_id
         WHERE a.patient_id = %s
         ORDER BY a.date DESC, a.time DESC
    """, (me(),))
    today = date.today()
    for r in rows:
        # MySQL TIME comes back as a timedelta; turn it into 'HH:MM'.
        mins = int(r['time'].total_seconds() // 60)
        r['hhmm'] = f'{mins // 60:02d}:{mins % 60:02d}'
        r['can_cancel'] = r['status'] == 'Scheduled' and r['date'] >= today
    return render_template('patient/appointments.html', rows=rows, active='Appointments')


@bp.post('/api/patient/appointments/<int:appointment_id>/cancel')
@patient_required
def cancel_appointment(appointment_id):
    appt = query_one('patient', """
        SELECT status, date FROM Appointment WHERE appointment_id = %s AND patient_id = %s
    """, (appointment_id, me()))
    if appt is None:
        return jsonify(error='Appointment not found.'), 404
    if appt['status'] != 'Scheduled' or appt['date'] < date.today():
        return jsonify(error='Only upcoming scheduled appointments can be cancelled.'), 400
    execute('patient', """
        UPDATE Appointment SET status = 'Cancelled'
         WHERE appointment_id = %s AND patient_id = %s AND status = 'Scheduled'
    """, (appointment_id, me()))
    return jsonify(status='Cancelled')


# ===================================================================== prescriptions

@bp.get('/patient/prescriptions')
@patient_required
def prescriptions():
    rows = query('patient', """
        SELECT pr.prescription_id, pr.medication_name, pr.dosage, pr.frequency,
               a.date AS visit_date, r.diagnosis,
               d.first_name AS doctor_first, d.last_name AS doctor_last,
               ph.name AS pharmacy, ph.address AS pharmacy_address, ph.city AS pharmacy_city,
               ph.hours AS pharmacy_hours, ph.phone AS pharmacy_phone
          FROM Prescription pr
          JOIN Record r       ON r.record_id = pr.record_id
          JOIN Appointment a  ON a.appointment_id = r.appointment_id
          JOIN Doctor d       ON d.doctor_id = a.doctor_id
          JOIN Pharmacy ph    ON ph.pharmacy_id = pr.pharmacy_id
         WHERE a.patient_id = %s
         ORDER BY a.date DESC, pr.medication_name
    """, (me(),))
    return render_template('patient/prescriptions.html', rows=rows, active='Prescriptions')


# ===================================================================== payments

PAYMENTS_SQL = """
    SELECT p.payment_id, p.amount, p.date, p.method, p.status,
           a.date AS visit_date, a.reason,
           d.first_name AS doctor_first, d.last_name AS doctor_last,
           i.policy_no, pt.provider_name
      FROM Payment p
      JOIN Appointment a     ON a.appointment_id = p.appointment_id
      JOIN Doctor d          ON d.doctor_id = a.doctor_id
      LEFT JOIN Insurance i  ON i.insurance_id = p.insurance_id
      LEFT JOIN Plan_type pt ON pt.plan_type_id = i.plan_type_id
     WHERE a.patient_id = %s
     ORDER BY p.date DESC, p.payment_id DESC
"""


def my_policies(active_only=False):
    sql = """
        SELECT i.insurance_id, i.plan_type_id, i.policy_no, i.start_date, i.end_date, pt.provider_name
          FROM Insurance i JOIN Plan_type pt ON pt.plan_type_id = i.plan_type_id
         WHERE i.patient_id = %s
    """
    if active_only:
        sql += " AND i.start_date <= CURDATE() AND (i.end_date IS NULL OR i.end_date >= CURDATE())"
    return query('patient', sql + ' ORDER BY i.start_date DESC', (me(),))


@bp.get('/patient/payments')
@patient_required
def payments():
    rows = query('patient', PAYMENTS_SQL, (me(),))
    due = sum(r['amount'] for r in rows if r['status'] == 'Pending')
    return render_template('patient/payments.html', rows=rows, due=due,
                           policies=my_policies(active_only=True), methods=PAY_METHODS,
                           active='Payments')


@bp.post('/api/patient/payments/<int:payment_id>/pay')
@patient_required
def pay(payment_id):
    data = request.get_json(silent=True) or {}
    method = data.get('method')
    insurance_id = data.get('insurance_id') or None
    if method not in PAY_METHODS:
        return jsonify(error='Choose a payment method.'), 400

    bill = query_one('patient', """
        SELECT p.status FROM Payment p
          JOIN Appointment a ON a.appointment_id = p.appointment_id
         WHERE p.payment_id = %s AND a.patient_id = %s
    """, (payment_id, me()))
    if bill is None:
        return jsonify(error='Bill not found.'), 404
    if bill['status'] == 'Paid':
        return jsonify(error='This bill is already paid.'), 400

    if insurance_id is not None:
        try:
            insurance_id = int(insurance_id)
        except (TypeError, ValueError):
            return jsonify(error='Invalid insurance policy.'), 400
        if insurance_id not in {p['insurance_id'] for p in my_policies(active_only=True)}:
            return jsonify(error='Choose one of your active insurance policies.'), 400
    if method == 'Insurance' and insurance_id is None:
        return jsonify(error='Choose which insurance policy to use.'), 400

    try:
        # trg_payment_bu also checks the policy belongs to the patient who booked the visit.
        execute('patient', """
            UPDATE Payment SET status = 'Paid', method = %s, insurance_id = %s, date = CURDATE()
             WHERE payment_id = %s AND status <> 'Paid'
        """, (method, insurance_id, payment_id))
    except pymysql.err.MySQLError as e:
        if e.args and e.args[0] == 1644:   # SIGNAL from the trigger
            return jsonify(error=e.args[1]), 400
        raise
    return jsonify(status='Paid', method=method, date=date.today().isoformat())


@bp.get('/patient/payments/export.csv')
@patient_required
def export_payments():
    rows = query('patient', PAYMENTS_SQL, (me(),))
    out = io.StringIO()
    writer = csv.writer(out)
    writer.writerow(['Payment ID', 'Visit date', 'Doctor', 'Reason', 'Amount (USD)',
                     'Payment date', 'Method', 'Insurance', 'Policy number', 'Status'])
    for r in rows:
        writer.writerow([r['payment_id'], r['visit_date'], f"Dr. {r['doctor_first']} {r['doctor_last']}",
                         r['reason'] or '', f"{r['amount']:.2f}", r['date'], r['method'],
                         r['provider_name'] or '', r['policy_no'] or '', r['status']])
    return Response(out.getvalue(), mimetype='text/csv', headers={
        'Content-Disposition': f'attachment; filename=vita-health-payments-{date.today()}.csv'})


# ===================================================================== account

@bp.get('/patient/account')
@patient_required
def account():
    profile = query_one('patient', 'SELECT * FROM Patient WHERE patient_id = %s', (me(),))
    policies = my_policies()
    coverage = query('patient', """
        SELECT DISTINCT pc.plan_type_id, pc.coverage_type, pc.description, pc.coverage_percent
          FROM Plan_coverage pc
          JOIN Insurance i ON i.plan_type_id = pc.plan_type_id
         WHERE i.patient_id = %s
         ORDER BY pc.coverage_type
    """, (me(),))
    for p in policies:
        p['coverage'] = [c for c in coverage if c['plan_type_id'] == p['plan_type_id']]
        p['active'] = p['start_date'] <= date.today() and (p['end_date'] is None or p['end_date'] >= date.today())
    allergies = query('patient', """
        SELECT a.allergy_id, a.name, a.type, pa.severity, pa.reaction
          FROM PatientAllergy pa JOIN Allergy a ON a.allergy_id = pa.allergy_id
         WHERE pa.patient_id = %s ORDER BY a.name
    """, (me(),))
    return render_template('patient/account.html', profile=profile, policies=policies,
                           allergies=allergies, severities=SEVERITIES,
                           plans=query('patient', 'SELECT plan_type_id, provider_name FROM Plan_type ORDER BY provider_name'),
                           all_allergies=query('patient', 'SELECT allergy_id, name, type FROM Allergy ORDER BY name'),
                           active='Account')


def back_to_account(message, error=False):
    flash(message, 'error' if error else 'ok')
    return redirect(url_for('patient.account'))


@bp.post('/patient/account/profile')
@patient_required
def update_profile():
    f = {k: request.form.get(k, '').strip() for k in ('first_name', 'last_name', 'gender', 'phone')}
    if not f['first_name'] or not f['last_name'] or len(f['first_name']) > 50 or len(f['last_name']) > 50:
        return back_to_account('First and last name are required (50 characters max).', True)
    if len(f['phone']) > 20 or len(f['gender']) > 20:
        return back_to_account('Phone or gender is too long.', True)
    execute('patient', """
        UPDATE Patient SET first_name = %s, last_name = %s, gender = %s, phone = %s
         WHERE patient_id = %s
    """, (f['first_name'], f['last_name'], f['gender'] or None, f['phone'] or None, me()))
    return back_to_account('Profile saved.')


@bp.post('/patient/account/insurance')
@patient_required
def add_insurance():
    try:
        plan_type_id = int(request.form.get('plan_type_id', ''))
        start = date.fromisoformat(request.form.get('start_date', ''))
        end_raw = request.form.get('end_date', '').strip()
        end = date.fromisoformat(end_raw) if end_raw else None
    except ValueError:
        return back_to_account('Choose a plan and a valid start date.', True)
    policy_no = request.form.get('policy_no', '').strip()
    if not policy_no or len(policy_no) > 30:
        return back_to_account('Enter a policy number (30 characters max).', True)
    if end and end < start:
        return back_to_account('The end date cannot be before the start date.', True)
    if not query_one('patient', 'SELECT 1 AS ok FROM Plan_type WHERE plan_type_id = %s', (plan_type_id,)):
        return back_to_account('Choose a plan from the list.', True)
    execute('patient', """
        INSERT INTO Insurance (patient_id, plan_type_id, policy_no, start_date, end_date)
        VALUES (%s, %s, %s, %s, %s)
    """, (me(), plan_type_id, policy_no, start, end))
    return back_to_account('Insurance policy added.')


@bp.post('/patient/account/insurance/<int:insurance_id>/delete')
@patient_required
def delete_insurance(insurance_id):
    try:
        execute('patient', 'DELETE FROM Insurance WHERE insurance_id = %s AND patient_id = %s',
                          (insurance_id, me()))
    except pymysql.err.IntegrityError:
        return back_to_account('This policy was used for a payment, so it has to stay on record. '
                               'You can add a new policy instead.', True)
    return back_to_account('Insurance policy removed.')


@bp.post('/patient/account/allergies')
@patient_required
def save_allergy():
    try:
        allergy_id = int(request.form.get('allergy_id', ''))
    except ValueError:
        return back_to_account('Choose an allergy from the list.', True)
    severity = request.form.get('severity', '')
    reaction = request.form.get('reaction', '').strip()[:255] or None
    if severity not in SEVERITIES:
        return back_to_account('Choose a severity.', True)
    if not query_one('patient', 'SELECT 1 AS ok FROM Allergy WHERE allergy_id = %s', (allergy_id,)):
        return back_to_account('Choose an allergy from the list.', True)
    try:
        execute('patient', """
            INSERT INTO PatientAllergy (patient_id, allergy_id, severity, reaction)
            VALUES (%s, %s, %s, %s)
        """, (me(), allergy_id, severity, reaction))
    except pymysql.err.IntegrityError:
        # The primary key (patient_id, allergy_id) allows each allergy once per patient.
        return back_to_account('This allergy is already on your list. Remove it first to change it.', True)
    return back_to_account('Allergy saved.')


@bp.post('/patient/account/allergies/<int:allergy_id>/delete')
@patient_required
def delete_allergy(allergy_id):
    execute('patient', 'DELETE FROM PatientAllergy WHERE patient_id = %s AND allergy_id = %s',
            (me(), allergy_id))
    return back_to_account('Allergy removed.')
