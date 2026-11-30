
"""Doctor pages and API routes for Vita Health.

All database queries use the vita_doctor database account.
Doctor-specific queries are filtered using the authenticated
doctor's ID from current_user().
"""

from datetime import date, datetime, time, timedelta
import logging
from io import BytesIO
from xml.sax.saxutils import escape

from flask import (
    Blueprint,
    Response,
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
    execute_update,
    get_conn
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

    except OperationalError as error:

        # SIGNAL from trg_appointment_bu: the doctor already has an appointment then
        if error.args and error.args[0] == 1644:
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




log = logging.getLogger(__name__)

PDF_UNAVAILABLE = (
    "PDF export is unavailable: the 'reportlab' package "
    "is not installed on the server."
)


# ----------------------------------------------------------
# Helpers used only by the records and export routes
# ----------------------------------------------------------

def authorized_packet(packet_id):
    """Return the packet (with patient details) only if it belongs to the
    signed-in doctor, otherwise None. Every route below starts here."""

    return query_one("doctor", """
        SELECT
            cp.packet_id,
            cp.symptoms,
            cp.ai_summary,
            cp.urgency_level,
            cp.created_at,
            a.reason,
            TIMESTAMP(a.date, a.time) AS appointment_at,
            p.patient_id,
            CONCAT(p.first_name, ' ', p.last_name) AS patient_name,
            TIMESTAMPDIFF(YEAR, p.date_of_birth, CURDATE()) AS age,
            p.gender

        FROM CarePacket cp

        JOIN Appointment a
            ON a.appointment_id = cp.appointment_id

        JOIN Patient p
            ON p.patient_id = a.patient_id

        WHERE cp.packet_id = %s
          AND a.doctor_id = %s

    """, (packet_id, me()))


def patient_records(patient_id):
    """Diagnosis, treatment and notes only, newest visit first.
    Nothing else from Record or Appointment is ever returned."""

    return query("doctor", """
        SELECT
            r.diagnosis,
            r.treatment,
            r.notes

        FROM Record r

        JOIN Appointment a
            ON a.appointment_id = r.appointment_id

        WHERE a.patient_id = %s

        ORDER BY a.date DESC, a.time DESC

    """, (patient_id,))


def fmt_dt(value):
    if isinstance(value, datetime):
        return value.strftime("%b %d, %Y %I:%M %p")
    return "Not recorded"


def pdf_response(pdf_bytes, filename):
    return Response(
        pdf_bytes,
        mimetype="application/pdf",
        headers={
            "Content-Disposition": f'attachment; filename="{filename}"',
            "Cache-Control": "no-store"
        }
    )


def build_pdf(title, meta_lines, sections):
    """Build a simple PDF and return its bytes (None if reportlab is missing).

    sections: [{"heading": str, "items": [(label_or_None, text), ...]}]
    """

    try:
        from reportlab.lib import colors
        from reportlab.lib.pagesizes import letter
        from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
        from reportlab.lib.units import inch
        from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer

    except ImportError:
        return None

    def markup(value):
        # Paragraph parses mini-HTML, so escape first, then keep line breaks.
        text = str(value).strip() if value is not None else ""

        if not text:
            return "Not recorded"

        return (
            escape(text)
            .replace("\r\n", "\n")
            .replace("\n", "<br/>")
        )

    styles = getSampleStyleSheet()

    meta_style = ParagraphStyle(
        "meta", parent=styles["Normal"], fontSize=10,
        leading=14, textColor=colors.HexColor("#444444")
    )

    label_style = ParagraphStyle(
        "label", parent=styles["Normal"], fontName="Helvetica-Bold",
        fontSize=9, textColor=colors.HexColor("#555555"), spaceBefore=6
    )

    body_style = ParagraphStyle(
        "body", parent=styles["Normal"], fontSize=10.5, leading=14
    )

    def footer(canvas, doc):
        canvas.saveState()
        canvas.setFont("Helvetica", 8)
        canvas.setFillColor(colors.HexColor("#666666"))

        canvas.drawString(
            doc.leftMargin, 0.5 * inch,
            f"Generated {datetime.now():%b %d, %Y %I:%M %p} · Vita Health · "
            "AI-generated content is not a diagnosis."
        )

        canvas.drawRightString(
            letter[0] - doc.rightMargin, 0.5 * inch,
            f"Page {canvas.getPageNumber()}"
        )

        canvas.restoreState()

    buffer = BytesIO()

    doc = SimpleDocTemplate(
        buffer, pagesize=letter, title=title,
        leftMargin=0.9 * inch, rightMargin=0.9 * inch,
        topMargin=0.8 * inch, bottomMargin=0.9 * inch
    )

    story = [Paragraph(escape(title), styles["Title"])]

    for line in meta_lines:
        story.append(Paragraph(markup(line), meta_style))

    story.append(Spacer(1, 10))

    for section in sections:

        story.append(
            Paragraph(escape(section["heading"]), styles["Heading2"])
        )

        for label, text in section["items"]:

            if label:
                story.append(Paragraph(escape(label), label_style))

            story.append(Paragraph(markup(text), body_style))

    doc.build(story, onFirstPage=footer, onLaterPages=footer)

    return buffer.getvalue()


# ==========================================================
# PAST RECORDS FOR A PATIENT (JSON, used by the dialog)
# ==========================================================

@doctor_bp.get("/api/care-packets/<int:packet_id>/records")
def care_packet_records(packet_id):

    packet = authorized_packet(packet_id)

    if packet is None:
        return jsonify(error="Care packet not found"), 404

    return json_rows(patient_records(packet["patient_id"]))


# ==========================================================
# EXPORT CARE PACKET (PDF)
# ==========================================================

@doctor_bp.get("/api/care-packets/<int:packet_id>/export")
def export_care_packet(packet_id):

    packet = authorized_packet(packet_id)

    if packet is None:
        return jsonify(error="Care packet not found"), 404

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
          AND a.date >= DATE_SUB(CURDATE(), INTERVAL 90 DAY)
          AND a.date <= CURDATE()

    """, (packet["patient_id"],))

    allergies = query("doctor", """
        SELECT
            al.name,
            pa.severity,
            pa.reaction

        FROM PatientAllergy pa

        JOIN Allergy al
            ON al.allergy_id = pa.allergy_id

        WHERE pa.patient_id = %s

    """, (packet["patient_id"],))

    def med_line(m):
        name = " ".join(
            str(x) for x in (m["medication_name"], m["dosage"]) if x
        )
        return f"• {name} · {m['frequency']}" if m["frequency"] else f"• {name}"

    def allergy_line(a):
        detail = ", ".join(str(x) for x in (a["severity"],) if x)
        reaction = f": {a['reaction']}" if a["reaction"] else ""
        return f"• {a['name']}" + (f" ({detail})" if detail else "") + reaction

    none = [(None, "None recorded")]

    sections = [
        {"heading": "Patient report",
         "items": [(None, packet["symptoms"])]},

        {"heading": "AI synthesis",
         "items": [
             ("Generated", fmt_dt(packet["created_at"])),
             (None, packet["ai_summary"]),
             ("Notice",
              "AI-generated content is not a diagnosis. It is meant for "
              "pre-visit preparation only. Verify symptoms, history and any "
              "need for escalation with the patient directly.")
         ]},

        {"heading": "Prescriptions in the last 90 days",
         "items": [(None, med_line(m)) for m in medications] or none},

        {"heading": "Allergies",
         "items": [(None, allergy_line(a)) for a in allergies] or none}
    ]

    meta = [
        f"Patient: {packet['patient_name']}",
        f"{packet['age']} years · {packet['gender']}",
        f"Appointment: {fmt_dt(packet['appointment_at'])}",
        "Urgency: " + (
            "Priority" if packet["urgency_level"] == "Priority" else "Routine"
        )
    ]

    if packet["reason"]:
        meta.append(f"Reason: {packet['reason']}")

    pdf = build_pdf("Care packet", meta, sections)

    if pdf is None:
        return jsonify(error=PDF_UNAVAILABLE), 503

    log.info(
        "EXPORT care_packet doctor_id=%s patient_id=%s packet_id=%s",
        me(), packet["patient_id"], packet_id
    )

    return pdf_response(pdf, f"care-packet-{packet_id}.pdf")


# ==========================================================
# PHARMACIES
# ==========================================================

@doctor_bp.get("/api/pharmacies")
def get_pharmacies():

    rows = query("doctor", """
        SELECT
            pharmacy_id,
            name
        FROM Pharmacy
        ORDER BY name
    """)

    return json_rows(rows)

# ==========================================================
# COMPLETE APPOINTMENT AND CREATE MEDICAL RECORD
# ==========================================================

@doctor_bp.post(
    "/api/appointments/<int:appointment_id>/complete"
)
def complete_appointment(appointment_id):

    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        return jsonify(error="Invalid request"), 400

    diagnosis = data.get("diagnosis", "")
    treatment = data.get("treatment", "")
    notes = data.get("notes", "")
    prescriptions = data.get("prescriptions", [])

    # Validate input types
    if not all(
        isinstance(value, str)
        for value in (diagnosis, treatment, notes)
    ):
        return jsonify(error="Invalid record details"), 400

    diagnosis = diagnosis.strip()
    treatment = treatment.strip()
    notes = notes.strip()

    # Validate diagnosis
    if not diagnosis:
        return jsonify(error="Diagnosis is required"), 400

    if len(diagnosis) > 255:
        return jsonify(
            error="Diagnosis cannot exceed 255 characters"
        ), 400

    # Validate treatment
    if len(treatment) > 255:
        return jsonify(
            error="Treatment cannot exceed 255 characters"
        ), 400

    # MySQL TEXT supports up to 65,535 bytes
    if len(notes.encode("utf-8")) > 65535:
        return jsonify(error="Clinical notes are too long"), 400


    # Validate prescriptions
    if not isinstance(prescriptions, list):
        return jsonify(error="Invalid prescription details"), 400

    for i, prescription in enumerate(prescriptions, start=1):

        if not isinstance(prescription, dict):
            return jsonify(
                error=f"Invalid prescription {i}"
            ), 400

        required_fields = (
            "medication_name",
            "dosage",
            "frequency"
        )

        for field in required_fields:

            value = prescription.get(field)

            if not isinstance(value, str) or not value.strip():
                return jsonify(
                    error=f"Prescription {i}: {field} is required"
                ), 400

            prescription[field] = value.strip()

        if len(prescription["medication_name"]) > 100:
            return jsonify(
                error=f"Prescription {i}: Medication name is too long"
            ), 400

        pharmacy_id = prescription.get("pharmacy_id")

        if (
            type(pharmacy_id) is not int
            or pharmacy_id <= 0
        ):
            return jsonify(
                error=f"Prescription {i}: Select a valid pharmacy"
            ), 400

    conn = get_conn("doctor")

    try:

        conn.begin()

        with conn.cursor() as cur:

            # Verify appointment ownership and lock the row
            cur.execute("""
                SELECT
                    appointment_id,
                    status,
                    TIMESTAMP(date, time) <= NOW() AS can_complete

                FROM Appointment

                WHERE appointment_id = %s
                  AND doctor_id = %s

                FOR UPDATE

            """, (appointment_id, me()))

            appointment = cur.fetchone()

            if appointment is None:

                conn.rollback()

                return jsonify(
                    error="Appointment not found"
                ), 404

            # Only scheduled appointments can be completed
            if appointment["status"] != "Scheduled":

                conn.rollback()

                return jsonify(
                    error="Only scheduled appointments can be completed"
                ), 409

            # Prevent completion of future appointments
            if not appointment["can_complete"]:

                conn.rollback()

                return jsonify(
                    error="Future appointments cannot be completed"
                ), 400

            # Insert the medical record
            cur.execute("""
                INSERT INTO Record (
                    appointment_id,
                    diagnosis,
                    treatment,
                    notes
                )
                VALUES (%s, %s, %s, %s)

            """, (
                appointment_id,
                diagnosis,
                treatment or None,
                notes or None
            ))

            record_id = cur.lastrowid
            # Insert prescriptions associated with the medical record
            for prescription in prescriptions:

                # Verify that the selected pharmacy exists
                cur.execute("""
                    SELECT pharmacy_id
                    FROM Pharmacy
                    WHERE pharmacy_id = %s
                """, (prescription["pharmacy_id"],))

                if cur.fetchone() is None:

                    conn.rollback()

                    return jsonify(
                        error="The selected pharmacy does not exist"
                    ), 400

                # Create prescription
                cur.execute("""
                    INSERT INTO Prescription (
                        record_id,
                        pharmacy_id,
                        medication_name,
                        dosage,
                        frequency
                    )
                    VALUES (%s, %s, %s, %s, %s)
                """, (
                    record_id,
                    prescription["pharmacy_id"],
                    prescription["medication_name"],
                    prescription["dosage"],
                    prescription["frequency"]
                ))

            # Update appointment status
            cur.execute("""
                UPDATE Appointment

                SET status = 'Completed'

                WHERE appointment_id = %s
                  AND doctor_id = %s
                  AND status = 'Scheduled'

            """, (appointment_id, me()))

            if cur.rowcount != 1:

                conn.rollback()

                return jsonify(
                    error="Appointment could not be completed"
                ), 409

        # Save both operations together
        conn.commit()

    except IntegrityError as error:

        conn.rollback()

        if error.args and error.args[0] == 1062:

            return jsonify(
                error="A medical record already exists for this appointment"
            ), 409

        raise

    except Exception:

        conn.rollback()

        raise

    return jsonify(
        success=True,
        appointment_id=appointment_id,
        record_id=record_id,
        prescriptions_created=len(prescriptions),
        status="Completed",
        message="Appointment completed successfully"
    ), 201

# ==========================================================
# EXPORT PAST RECORDS (PDF): diagnosis, treatment, notes only
# ==========================================================

@doctor_bp.get("/api/care-packets/<int:packet_id>/records/export")
def export_patient_records(packet_id):

    packet = authorized_packet(packet_id)

    if packet is None:
        return jsonify(error="Care packet not found"), 404

    rows = patient_records(packet["patient_id"])

    if not rows:
        return jsonify(error="No past records to export"), 404

    sections = [
        {"heading": f"Record {i}",
         "items": [
             ("Diagnosis", row["diagnosis"]),
             ("Treatment", row["treatment"]),
             ("Notes", row["notes"])
         ]}
        for i, row in enumerate(rows, start=1)
    ]

    meta = [
        f"Patient: {packet['patient_name']}",
        "Newest visit first"
    ]

    pdf = build_pdf("Past medical records", meta, sections)

    if pdf is None:
        return jsonify(error=PDF_UNAVAILABLE), 503

    log.info(
        "EXPORT records doctor_id=%s patient_id=%s packet_id=%s",
        me(), packet["patient_id"], packet_id
    )

    return pdf_response(pdf, f"records-{packet_id}.pdf")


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

    allowed_fields = (
        "first_name",
        "last_name",
        "specialty",
        "hospital_id",
        "phone",
        "email"
    )

    updates = []
    values = []

    for field in allowed_fields:

        if field not in doctor:
            continue

        value = doctor[field]

        if field == "hospital_id":

            try:
                value = int(value)
            except (ValueError, TypeError):
                return jsonify(error="Invalid hospital"), 400

            hospital = query_one("doctor", """
                SELECT hospital_id
                FROM Hospital
                WHERE hospital_id = %s
            """, (value,))

            if hospital is None:
                return jsonify(error="Hospital not found"), 400

        elif field == "phone":

            if value is not None:

                if not isinstance(value, str):
                    return jsonify(error="Invalid phone number"), 400

                value = value.strip() or None

                if value and len(value) > 30:
                    return jsonify(error="Phone number is too long"), 400

        else:

            if not isinstance(value, str) or not value.strip():
                return jsonify(error=f"Invalid {field}"), 400

            value = value.strip()

        updates.append(f"{field} = %s")
        values.append(value)

    if not updates:
        return jsonify(error="No editable fields provided"), 400

    values.append(me())

    sql = f"""
        UPDATE Doctor
        SET {", ".join(updates)}
        WHERE doctor_id = %s
    """

    execute("doctor", sql, tuple(values))

    return jsonify(
        success=True,
        message="Professional details updated successfully",
        unsupported_fields=[
            "license_no",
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

        try:
            execute("doctor", """
                INSERT INTO DoctorInsurancePlan (doctor_id, plan_type_id)
                VALUES (%s, %s)
            """, (me(), plan_type_id))

        except IntegrityError as error:
            # Already accepted is fine; anything else is a real error.
            if not (error.args and error.args[0] == 1062):
                raise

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