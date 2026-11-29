"""The tools the assistant can use. Each one calls exactly one procedure,
except show_profile_link, which only shows a button and touches no data.

The patient id never comes from the model. It is passed in from the Flask
session by agent.py, so the assistant can only act for the logged-in patient.
"""

import datetime
import json
import re

from .procedures import ProcedureError, get_procedures


def _schema(properties=None, required=None):
    return {
        "type": "object",
        "properties": properties or {},
        "required": required or [],
        "additionalProperties": False,
    }


TOOLS = [
    {
        "name": "get_patient_context",
        "description": (
            "Get the logged-in patient's name, age, gender, allergies and active "
            "insurance plans. Call this once at the start of a conversation."
        ),
        "input_schema": _schema(),
    },
    {
        "name": "list_specialties",
        "description": (
            "List the medical specialties our doctors have, with how many doctors "
            "each. Use it to pick a specialty that actually exists before searching."
        ),
        "input_schema": _schema(),
    },
    {
        "name": "find_doctors",
        "description": (
            "Find doctors in one specialty who are in-network for the patient's "
            "insurance. An empty list means nobody in that specialty takes their plan."
        ),
        "input_schema": _schema(
            {"specialty": {"type": "string", "description": "Exact name from list_specialties, e.g. 'Neurology'."}},
            ["specialty"],
        ),
    },
    {
        "name": "get_available_slots",
        "description": (
            "Get open appointment times for one doctor. Appointments are Monday to "
            "Friday, every 30 minutes from 09:00 to 16:30, starting tomorrow at the earliest."
        ),
        "input_schema": _schema(
            {
                "doctor_id": {"type": "integer"},
                "from_date": {"type": "string", "description": "First day to look at, YYYY-MM-DD."},
                "days": {"type": "integer", "description": "How many calendar days to look at, 1 to 14."},
            },
            ["doctor_id", "from_date", "days"],
        ),
    },
    {
        "name": "book_appointment",
        "description": (
            "Book an appointment and save its care packet for the doctor. Only call "
            "this after the patient has agreed to this exact doctor, date and time."
        ),
        "input_schema": _schema(
            {
                "doctor_id": {"type": "integer"},
                "date": {"type": "string", "description": "YYYY-MM-DD"},
                "time": {"type": "string", "description": "HH:MM, on the hour or half hour"},
                "reason": {"type": "string", "description": "Short reason for the visit, under 200 characters."},
                "symptoms": {"type": "string", "description": "The patient's symptoms in plain words: what, where, how long, how bad."},
                "summary": {
                    "type": "string",
                    "description": (
                        "2 to 4 sentence pre-visit summary for the doctor: main complaint, "
                        "duration, severity, relevant allergies, what the patient has tried. "
                        "If the patient mentioned an allergy that isn't in their profile, end with "
                        "'New allergy reported in chat: ...'. No diagnosis."
                    ),
                },
                "urgency": {
                    "type": "string",
                    "enum": ["Routine", "Priority"],
                    "description": "Priority if the patient should be seen within a few days, otherwise Routine.",
                },
            },
            ["doctor_id", "date", "time", "reason", "symptoms", "summary", "urgency"],
        ),
    },
    {
        "name": "show_profile_link",
        "description": (
            "Show the patient a button that opens their Patient Profile page, where they "
            "can add an allergy themselves. Use it when the patient mentions an allergy "
            "that isn't in their profile. It doesn't change anything. The button shows up below your reply."
        ),
        "input_schema": _schema(
            {"allergy": {"type": "string", "description": "The allergy the patient mentioned, e.g. 'Penicillin'."}},
            ["allergy"],
        ),
    },
]

for _tool in TOOLS:
    _tool["strict"] = True

# Short labels the chat page shows under the assistant while it works.
ACTIVITY_LABELS = {
    "get_patient_context": "Checked your health profile",
    "list_specialties": "Looked up our specialties",
    "find_doctors": "Matched doctors to your insurance",
    "get_available_slots": "Checked open times",
    "book_appointment": "Booked the appointment",
}

_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
_TIME_RE = re.compile(r"^\d{1,2}:\d{2}(:\d{2})?$")


class ToolInputError(Exception):
    pass


def _check_date(value, field):
    if not isinstance(value, str) or not _DATE_RE.match(value):
        raise ToolInputError(f"{field} must be a date in YYYY-MM-DD format.")
    try:
        datetime.date.fromisoformat(value)
    except ValueError:
        raise ToolInputError(f"{field} is not a real date.")
    return value


def _check_time(value):
    if not isinstance(value, str) or not _TIME_RE.match(value):
        raise ToolInputError("time must be in HH:MM format.")
    parts = value.split(":")
    return f"{int(parts[0]):02d}:{parts[1]}:00"


def run_tool(name, tool_input, patient_id, state):
    """Run one tool call.

    Returns (result_text, is_error, card). result_text goes back to the model,
    card (or None) is extra data the chat page uses to draw doctor cards, time
    slots and the care packet. `state` is per-conversation memory (doctors seen,
    patient context) used to fill in those cards.
    """
    procs = get_procedures()
    try:
        if name == "get_patient_context":
            ctx = procs.get_patient_context(patient_id)
            state["patient"] = ctx
            return json.dumps(ctx), False, None

        if name == "list_specialties":
            return json.dumps(procs.list_specialties()), False, None

        if name == "find_doctors":
            specialty = str(tool_input.get("specialty", "")).strip()
            if not specialty:
                raise ToolInputError("specialty is required.")
            doctors = procs.find_doctors(patient_id, specialty)
            for d in doctors:
                state.setdefault("doctors", {})[d["doctor_id"]] = d
            card = {"type": "doctors", "specialty": specialty, "doctors": doctors}
            return json.dumps(doctors), False, card if doctors else None

        if name == "get_available_slots":
            doctor_id = int(tool_input["doctor_id"])
            from_date = _check_date(tool_input["from_date"], "from_date")
            days = int(tool_input["days"])
            slots = procs.get_available_slots(doctor_id, from_date, days)
            doctor = state.get("doctors", {}).get(doctor_id)
            card = {"type": "slots", "doctor": doctor, "doctor_id": doctor_id, "slots": slots[:40]}
            # The model doesn't need every half hour; the page shows them as buttons.
            return json.dumps({"open_slot_count": len(slots), "slots": slots[:40]}), False, card if slots else None

        if name == "book_appointment":
            urgency = tool_input.get("urgency")
            if urgency not in ("Routine", "Priority"):
                raise ToolInputError("urgency must be Routine or Priority.")
            booking = procs.book_appointment(
                patient_id,
                int(tool_input["doctor_id"]),
                _check_date(tool_input["date"], "date"),
                _check_time(tool_input["time"]),
                str(tool_input["reason"])[:255],
                str(tool_input["symptoms"]),
                str(tool_input["summary"]),
                urgency,
            )
            patient = state.get("patient") or {}
            card = {
                "type": "care_packet",
                "booking": booking,
                "symptoms": tool_input["symptoms"],
                "summary": tool_input["summary"],
                "allergies": patient.get("allergies"),
            }
            return json.dumps(booking), False, card

        if name == "show_profile_link":
            # Only shows a button on the page. The chat can't edit the profile.
            allergy = str(tool_input.get("allergy", "")).strip()[:60]
            card = {"type": "profile_link", "allergy": allergy}
            return json.dumps({"shown": True}), False, card

        return json.dumps({"error": "UNKNOWN_TOOL", "message": f"No tool named {name}."}), True, None

    except ProcedureError as err:
        return json.dumps({"error": err.code, "message": err.message}), True, None
    except (ToolInputError, KeyError, TypeError, ValueError) as err:
        return json.dumps({"error": "BAD_INPUT", "message": str(err)}), True, None
