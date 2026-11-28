
"""Doctor pages and API routes for Vita Health.

All database queries use the vita_doctor database account.
Doctor-specific queries are filtered using the authenticated
doctor's ID from current_user().
"""

from datetime import date, datetime, time, timedelta

from flask import (
    Blueprint,
    jsonify,
    request,
    g,
    render_template,
    redirect,
    url_for,
    abort
)

from pymysql.err import IntegrityError, OperationalError

from backend.db import (
    query,
    query_one,
    execute,
    execute_update
)

from backend.security import current_user


doctor_bp = Blueprint("doctor", __name__)


# ==========================================================
# AUTHENTICATION
# ==========================================================

@doctor_bp.before_request
def require_doctor():

    user = current_user()
    is_api = request.path.startswith("/api/")

    if user is None:
        if is_api:
            return jsonify(error="Not logged in"), 401

        return redirect(url_for("auth.login"))

    if user["role"] != "doctor":
        if is_api:
            return jsonify(error="Access denied"), 403

        abort(403)

    if user.get("doctor_id") is None:
        if is_api:
            return jsonify(error="Invalid doctor session"), 403

        abort(403)

    g.doctor_id = user["doctor_id"]


def me():
    """Return the authenticated doctor's ID."""
    return g.doctor_id


# ==========================================================
# HELPER FUNCTIONS
# ==========================================================

def serialize(row):
    """Convert MySQL values into JSON-compatible values."""

    result = {}

    for key, value in row.items():

        if isinstance(value, (date, datetime, time)):
            result[key] = value.isoformat()

        elif isinstance(value, timedelta):
            seconds = int(value.total_seconds())
            hours, remainder = divmod(seconds, 3600)
            minutes, seconds = divmod(remainder, 60)

            result[key] = (
                f"{hours:02}:{minutes:02}:{seconds:02}"
            )

        else:
            result[key] = value

    return result


def json_rows(rows):
    return jsonify([serialize(row) for row in rows])


# ==========================================================
# DATABASE ERROR HANDLERS
# ==========================================================

@doctor_bp.errorhandler(IntegrityError)
def handle_integrity_error(error):

    if error.args and error.args[0] == 1062:
        return jsonify(
            error="A conflicting record already exists."
        ), 409

    return jsonify(
        error="The operation violates a database constraint."
    ), 400


@doctor_bp.errorhandler(OperationalError)
def handle_operational_error(error):

    # SQL SIGNAL raised by a stored procedure or trigger.
    if error.args and error.args[0] == 1644:
        return jsonify(error=error.args[1]), 400

    return jsonify(error="Database operation failed."), 500


# ==========================================================
# HTML PAGE ROUTES
# ==========================================================

@doctor_bp.get("/dashboard")
def dashboard_page():

    return render_template(
        "doctor/dashboard.html",
        active="Dashboard"
    )


@doctor_bp.get("/appointments")
def appointments_page():

    return render_template(
        "doctor/appointments.html",
        active="Appointments"
    )


@doctor_bp.get("/calendar")
def calendar_page():

    return render_template(
        "doctor/calendar.html",
        active="Calendar"
    )


@doctor_bp.get("/care-packets")
def care_packets_page():

    return render_template(
        "doctor/care-packets.html",
        active="Care Packets"
    )


@doctor_bp.get("/profile")
def profile_page():

    return render_template(
        "doctor/profile.html",
        active="Profile"
    )


# ==========================================================
# CURRENT DOCTOR
# ==========================================================

@doctor_bp.get("/api/me")
def current_doctor():

    doctor = query_one("doctor", """
        SELECT
            d.doctor_id,
            d.first_name,
            d.last_name,
            d.specialty,
            d.email,
            h.name AS clinic

        FROM Doctor d

        JOIN Hospital h
            ON h.hospital_id = d.hospital_id

        WHERE d.doctor_id = %s

    """, (me(),))

    if doctor is None:
        return jsonify(error="Doctor not found"), 404

    return jsonify({
        "doctor_id": doctor["doctor_id"],
        "name": (
            f"Dr. {doctor['first_name']} "
            f"{doctor['last_name']}"
        ),
        "clinic": doctor["clinic"],
        "specialty": doctor["specialty"],
        "email": doctor["email"],
        "role": "doctor"
    })


# ==========================================================
# DASHBOARD
# ==========================================================

@doctor_bp.get("/api/dashboard")
def dashboard_data():

    visits = query("doctor", """
        SELECT
            a.appointment_id,
            TIMESTAMP(a.date, a.time) AS start,
            CONCAT(
                p.first_name, ' ', p.last_name
            ) AS patient_name,
            a.reason,
            a.status

        FROM Appointment a

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE a.doctor_id = %s
          AND a.date = CURDATE()

        ORDER BY a.time

    """, (me(),))

    packets = query("doctor", """
        SELECT
            cp.packet_id,
            CONCAT(
                p.first_name, ' ', p.last_name
            ) AS patient_name,
            cp.symptoms AS chief_complaint,
            (cp.urgency_level = 'Priority') AS urgent

        FROM CarePacket cp

        JOIN Appointment a
            ON a.appointment_id = cp.appointment_id

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE a.doctor_id = %s
          AND a.status = 'Scheduled'

        ORDER BY urgent DESC, a.date, a.time

    """, (me(),))

    for packet in packets:
        packet["urgent"] = bool(packet["urgent"])

    return jsonify({
        "visits": [serialize(row) for row in visits],
        "packets": [serialize(row) for row in packets]
    })


# ==========================================================
# APPOINTMENTS
# ==========================================================

@doctor_bp.get("/api/appointments/<category>")
def get_appointments(category):

    conditions = {
        "upcoming": """
            TIMESTAMP(a.date, a.time) >= NOW()
            AND a.status = 'Scheduled'
        """,

        "past": """
            (
                a.status = 'Completed'
                OR (
                    a.status = 'Scheduled'
                    AND TIMESTAMP(a.date, a.time) < NOW()
                )
            )
        """,

        "cancelled": """
            a.status = 'Cancelled'
        """
    }

    if category not in conditions:
        return jsonify(error="Invalid category"), 404

    order = "ASC" if category == "upcoming" else "DESC"

    # Both interpolated values come from fixed server-side
    # choices, not directly from user input.

    sql = f"""
        SELECT
            a.appointment_id,
            a.patient_id,
            a.doctor_id,
            a.date,
            a.time,
            a.reason,
            a.status,
            p.first_name,
            p.last_name,
            CONCAT(
                p.first_name, ' ', p.last_name
            ) AS patient_name

        FROM Appointment a

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE a.doctor_id = %s
          AND ({conditions[category]})

        ORDER BY a.date {order}, a.time {order}
    """

    rows = query("doctor", sql, (me(),))

    return json_rows(rows)


# ==========================================================
# DOCTOR CALENDAR
# ==========================================================

@doctor_bp.get("/api/schedule")
def doctor_schedule():

    requested_date = request.args.get(
        "date",
        date.today().isoformat()
    )

    try:
        requested_date = date.fromisoformat(requested_date)

    except ValueError:
        return jsonify(error="Invalid date"), 400

    rows = query("doctor", """
        SELECT
            a.appointment_id,
            a.patient_id,
            a.doctor_id,
            a.date,
            a.time,
            a.reason,
            a.status,
            CONCAT(
                p.first_name, ' ', p.last_name
            ) AS patient_name

        FROM Appointment a

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE a.doctor_id = %s
          AND a.date = %s
          AND a.status <> 'Cancelled'

        ORDER BY a.time

    """, (me(), requested_date))

    return json_rows(rows)


# ==========================================================
# RESCHEDULE APPOINTMENT
# ==========================================================

@doctor_bp.patch("/api/appointments/<int:appointment_id>")
def reschedule_appointment(appointment_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify(error="Invalid request"), 400

    try:
        new_date = date.fromisoformat(data["date"])
        new_time = time.fromisoformat(data["time"])

    except (KeyError, TypeError, ValueError):
        return jsonify(error="Invalid date or time"), 400

    if new_time.tzinfo is not None:
        return jsonify(error="Use local appointment time"), 400

    if datetime.combine(new_date, new_time) <= datetime.now():
        return jsonify(
            error="Appointment must be in the future"
        ), 400

    appointment = query_one("doctor", """
        SELECT appointment_id, status, date, time

        FROM Appointment

        WHERE appointment_id = %s
          AND doctor_id = %s

    """, (appointment_id, me()))

    if appointment is None:
        return jsonify(error="Appointment not found"), 404

    if appointment["status"] != "Scheduled":
        return jsonify(
            error="Only scheduled appointments can be changed"
        ), 400

    existing = serialize(appointment)

    if (
        existing["date"] == new_date.isoformat()
        and existing["time"] == new_time.isoformat()
    ):
        return jsonify(
            success=True,
            message="Appointment is already at this time"
        )

    try:
        affected = execute_update("doctor", """
            UPDATE Appointment

            SET date = %s,
                time = %s

            WHERE appointment_id = %s
              AND doctor_id = %s
              AND status = 'Scheduled'

        """, (
            new_date.isoformat(),
            new_time.isoformat(),
            appointment_id,
            me()
        ))

    except IntegrityError as error:

        if error.args and error.args[0] == 1062:
            return jsonify(
                error="This time slot is already booked"
            ), 409

        raise

    if affected == 0:
        return jsonify(
            error="Appointment could not be rescheduled"
        ), 409

    return jsonify(
        success=True,
        message="Appointment rescheduled successfully"
    )


# ==========================================================
# CANCEL APPOINTMENT
# ==========================================================

@doctor_bp.post(
    "/api/appointments/<int:appointment_id>/cancel"
)
def cancel_appointment(appointment_id):

    affected = execute_update("doctor", """
        UPDATE Appointment

        SET status = 'Cancelled'

        WHERE appointment_id = %s
          AND doctor_id = %s
          AND status = 'Scheduled'

    """, (appointment_id, me()))

    if affected == 0:
        return jsonify(
            error="Appointment not found or cannot be cancelled"
        ), 409

    return jsonify(
        success=True,
        status="Cancelled"
    )


# ==========================================================
# APPOINTMENT SUMMARY
# ==========================================================

@doctor_bp.get(
    "/api/appointments/<int:appointment_id>/summary"
)
def appointment_summary(appointment_id):

    record = query_one("doctor", """
        SELECT
            a.appointment_id,
            a.date,
            p.first_name,
            p.last_name,
            r.record_id,
            r.diagnosis,
            r.treatment,
            r.notes

        FROM Record r

        JOIN Appointment a
            ON a.appointment_id = r.appointment_id

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE a.appointment_id = %s
          AND a.doctor_id = %s

    """, (appointment_id, me()))

    if record is None:
        return jsonify(
            error="Appointment summary not found"
        ), 404

    return jsonify(serialize(record))


# ==========================================================
# DOCTOR AVAILABILITY
# ==========================================================

@doctor_bp.get("/api/availability")
def check_availability():

    try:
        requested_date = date.fromisoformat(
            request.args.get("date", "")
        )

        requested_time = time.fromisoformat(
            request.args.get("time", "")
        )

    except ValueError:
        return jsonify(error="Invalid date or time"), 400

    if requested_time.tzinfo is not None:
        return jsonify(error="Use local appointment time"), 400

    result = query_one("doctor", """
        SELECT fn_is_doctor_available(
            %s, %s, %s
        ) AS available

    """, (
        me(),
        requested_date.isoformat(),
        requested_time.isoformat()
    ))

    return jsonify({
        "date": requested_date.isoformat(),
        "time": requested_time.isoformat(),
        "available": bool(result["available"])
    })


# ==========================================================
# CARE PACKETS
# ==========================================================

@doctor_bp.get("/api/care-packets")
def get_care_packets():

    search = request.args.get("q", "").strip()

    rows = query("doctor", """
        SELECT
            cp.packet_id,
            CONCAT(
                p.first_name, ' ', p.last_name
            ) AS patient_name,
            cp.symptoms AS chief_complaint,
            TIMESTAMP(
                a.date, a.time
            ) AS appointment_at,
            (cp.urgency_level = 'Priority') AS urgent

        FROM CarePacket cp

        JOIN Appointment a
            ON a.appointment_id = cp.appointment_id

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE a.doctor_id = %s

          AND (
              CONCAT(
                  p.first_name, ' ', p.last_name
              ) LIKE %s

              OR cp.symptoms LIKE %s
          )

        ORDER BY urgent DESC, a.date, a.time

    """, (
        me(),
        f"%{search}%",
        f"%{search}%"
    ))

    for row in rows:

        row["urgent"] = bool(row["urgent"])

        # Temporary UI classification.
        # The database does not store review status.

        row["status"] = (
            "needs_review" if row["urgent"] else "ready"
        )

    return json_rows(rows)


# ==========================================================
# INDIVIDUAL CARE PACKET
# ==========================================================

@doctor_bp.get("/api/care-packets/<int:packet_id>")
def get_care_packet(packet_id):

    packet = query_one("doctor", """
        SELECT
            cp.packet_id,
            cp.symptoms,
            cp.ai_summary,
            cp.urgency_level,
            cp.created_at,
            a.reason,

            TIMESTAMP(
                a.date, a.time
            ) AS appointment_at,

            p.patient_id,

            CONCAT(
                p.first_name, ' ', p.last_name
            ) AS patient_name,

            TIMESTAMPDIFF(
                YEAR, p.date_of_birth, CURDATE()
            ) AS age,

            p.gender

        FROM CarePacket cp

        JOIN Appointment a
            ON a.appointment_id = cp.appointment_id

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE cp.packet_id = %s
          AND a.doctor_id = %s

    """, (packet_id, me()))

    if packet is None:
        return jsonify(error="Care packet not found"), 404

    patient_id = packet["patient_id"]

    # Recent prescriptions for the patient associated
    # with this doctor's authorized care packet.

    medications = query("doctor", """
        SELECT DISTINCT
            pr.medication_name,
            pr.dosage,
            pr.frequency

        FROM Prescription pr

        JOIN Record r
            ON r.record_id = pr.record_id

        JOIN Appointment a
            ON a.appointment_id = r.appointment_id

        WHERE a.patient_id = %s

          AND a.date >= DATE_SUB(
              CURDATE(), INTERVAL 90 DAY
          )

          AND a.date <= CURDATE()

    """, (patient_id,))

    allergies = query("doctor", """
        SELECT
            al.name,
            al.type,
            pa.severity,
            pa.reaction

        FROM PatientAllergy pa

        JOIN Allergy al
            ON al.allergy_id = pa.allergy_id

        WHERE pa.patient_id = %s

    """, (patient_id,))

    urgent = packet["urgency_level"] == "Priority"

    packet = serialize(packet)

    return jsonify({

        "packet_id": packet["packet_id"],

        "status": (
            "needs_review" if urgent else "ready"
        ),

        "urgent": urgent,

        "patient": {
            "patient_id": patient_id,
            "name": packet["patient_name"],
            "age": packet["age"],
            "sex": packet["gender"]
        },

        "chief_complaint": (
            packet["reason"] or packet["symptoms"]
        ),

        "appointment_at": packet["appointment_at"],

        "chat_at": None,

        "report": {
            "text": packet["symptoms"]
        },

        "synthesis": {
            "generated_at": packet["created_at"],
            "summary": packet["ai_summary"],
            "chart_context": [],
            "clarify": []
        },

        "medications": [
            serialize(row) for row in medications
        ],

        "allergies": [
            serialize(row) for row in allergies
        ],

        "suggested_questions": [],

        "review": None

    })


# ==========================================================
# REVIEW CARE PACKET
# ==========================================================

@doctor_bp.post("/api/care-packets/<int:packet_id>/review")
def review_care_packet(packet_id):

    return jsonify(
        error="Care packet review is not supported "
              "by the current database schema."
    ), 501


# ==========================================================
# EXPORT CARE PACKET
# ==========================================================

@doctor_bp.get("/api/care-packets/<int:packet_id>/export")
def export_care_packet(packet_id):

    return jsonify(
        error="Care packet PDF export is not implemented."
    ), 501


# ==========================================================
# DOCTOR PROFILE
# ==========================================================

@doctor_bp.get("/api/profile")
def get_profile():

    doctor = query_one("doctor", """
        SELECT
            doctor_id,
            first_name,
            last_name,
            specialty,
            hospital_id,
            phone,
            email,
            license_no

        FROM Doctor

        WHERE doctor_id = %s

    """, (me(),))

    if doctor is None:
        return jsonify(error="Doctor not found"), 404

    doctor["office_address"] = ""
    doctor["verified"] = False

    return jsonify({

        "doctor": doctor,

        "preferences": {
            "visit_minutes": None,
            "buffer_minutes": None,
            "min_notice_hours": None,
            "max_per_day": None
        },

        "availability": []

    })


# ==========================================================
# UPDATE DOCTOR PROFILE
# ==========================================================

@doctor_bp.put("/api/profile")
def update_profile():

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify(error="Invalid request"), 400

    doctor = data.get("doctor", {})

    if not isinstance(doctor, dict):
        return jsonify(error="Invalid doctor details"), 400

    required_fields = [
        "first_name",
        "last_name",
        "specialty",
        "hospital_id",
        "email",
        "license_no"
    ]

    for field in required_fields:

        if not doctor.get(field):
            return jsonify(
                error=f"{field} is required"
            ), 400

    for field in (
        "first_name",
        "last_name",
        "specialty",
        "email",
        "license_no"
    ):
        if not isinstance(doctor[field], str):
            return jsonify(
                error=f"Invalid {field}"
            ), 400

        doctor[field] = doctor[field].strip()

        if not doctor[field]:
            return jsonify(
                error=f"{field} is required"
            ), 400

    try:
        hospital_id = int(doctor["hospital_id"])

    except (ValueError, TypeError):
        return jsonify(error="Invalid hospital"), 400

    hospital = query_one("doctor", """
        SELECT hospital_id

        FROM Hospital

        WHERE hospital_id = %s

    """, (hospital_id,))

    if hospital is None:
        return jsonify(error="Hospital not found"), 400

    execute("doctor", """
        UPDATE Doctor

        SET first_name = %s,
            last_name = %s,
            specialty = %s,
            hospital_id = %s,
            phone = %s,
            email = %s,
            license_no = %s

        WHERE doctor_id = %s

    """, (
        doctor["first_name"],
        doctor["last_name"],
        doctor["specialty"],
        hospital_id,
        doctor.get("phone"),
        doctor["email"],
        doctor["license_no"],
        me()
    ))

    return jsonify(
        success=True,
        message="Professional details updated",
        unsupported_fields=[
            "office_address",
            "preferences"
        ]
    )


# ==========================================================
# HOSPITALS
# ==========================================================

@doctor_bp.get("/api/hospitals")
def get_hospitals():

    rows = query("doctor", """
        SELECT
            hospital_id,
            name

        FROM Hospital

        ORDER BY name

    """)

    return json_rows(rows)


# ==========================================================
# DOCTOR INSURANCE PLANS
# ==========================================================

@doctor_bp.get("/api/profile/insurance")
def get_insurance_plans():

    rows = query("doctor", """
        SELECT
            t.plan_type_id,
            t.provider_name,

            (
                dip.doctor_id IS NOT NULL
            ) AS accepted

        FROM Plan_type t

        LEFT JOIN DoctorInsurancePlan dip

            ON dip.plan_type_id = t.plan_type_id

            AND dip.doctor_id = %s

        ORDER BY t.provider_name

    """, (me(),))

    for row in rows:
        row["accepted"] = bool(row["accepted"])

    return json_rows(rows)


# ==========================================================
# UPDATE ACCEPTED INSURANCE PLAN
# ==========================================================

@doctor_bp.put("/api/profile/insurance/<int:plan_type_id>")
def update_insurance_plan(plan_type_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify(error="Invalid request"), 400

    accepted = data.get("accepted")

    if not isinstance(accepted, bool):
        return jsonify(
            error="Accepted must be true or false"
        ), 400

    plan = query_one("doctor", """
        SELECT plan_type_id

        FROM Plan_type

        WHERE plan_type_id = %s

    """, (plan_type_id,))

    if plan is None:
        return jsonify(error="Insurance plan not found"), 404

    if accepted:

        execute("doctor", """
            INSERT INTO DoctorInsurancePlan (
                doctor_id,
                plan_type_id
            )

            VALUES (%s, %s)

            ON DUPLICATE KEY UPDATE
                plan_type_id = VALUES(plan_type_id)

        """, (me(), plan_type_id))

    else:

        execute("doctor", """
            DELETE FROM DoctorInsurancePlan

            WHERE doctor_id = %s
              AND plan_type_id = %s

        """, (me(), plan_type_id))

    return jsonify(
        success=True,
        plan_type_id=plan_type_id,
        accepted=accepted
    )


# ==========================================================
# UPDATE WEEKLY AVAILABILITY
# ==========================================================

@doctor_bp.put("/api/profile/availability")
def update_availability():

    return jsonify(
        error="Weekly availability is not supported "
              "by the current database schema."
    ), 501
