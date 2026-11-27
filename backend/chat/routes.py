"""Chat routes.

    GET  /chat               the chat page
    GET  /api/chat/history   messages so far, to redraw the page after a reload
    POST /api/chat           send a message, get the assistant's reply
    POST /api/chat/reset     start a new conversation

Patients only. The patient id always comes from the login session
(current_user()), never from the request or the model.
"""
import logging

from flask import Blueprint, jsonify, render_template, request, session

from backend.security import current_user, patient_required

from . import agent
from .procedures import get_procedures

log = logging.getLogger(__name__)

chat_bp = Blueprint(
    "chat",
    __name__,
    template_folder="templates",
    static_folder="static",
    static_url_path="/chat-static",
)

MAX_MESSAGE_LENGTH = 2000


def me():
    return current_user()["patient_id"]


def _current_conversation(patient_id, create=False):
    conv = agent.get_conversation(session.get("chat_conversation_id"), patient_id)
    if conv is None and create:
        conv = agent.new_conversation(patient_id)
        session["chat_conversation_id"] = conv.id
    return conv


@chat_bp.get("/chat")
@patient_required
def chat_page():
    try:
        patient = get_procedures().get_patient_context(me()) or {}
    except Exception:
        log.exception("could not load patient context")
        patient = {}
    return render_template("chat/chat.html", patient=patient, active="Assistant")


@chat_bp.get("/api/chat/history")
@patient_required
def chat_history():
    conv = _current_conversation(me())
    return jsonify(messages=conv.display if conv else [])


@chat_bp.post("/api/chat")
@patient_required
def chat_send():
    # JSON only: a form on another site can't send this content type.
    if not request.is_json:
        return jsonify(error="Expected JSON."), 415
    text = str((request.get_json(silent=True) or {}).get("message", "")).strip()
    if not text:
        return jsonify(error="Message is empty."), 400
    if len(text) > MAX_MESSAGE_LENGTH:
        return jsonify(error=f"Please keep messages under {MAX_MESSAGE_LENGTH} characters."), 400

    conv = _current_conversation(me(), create=True)
    if not conv.lock.acquire(blocking=False):
        return jsonify(error="Still working on your last message."), 409
    try:
        return jsonify(agent.send_message(conv, text))
    except agent.ChatError as err:
        return jsonify(error=str(err)), 502
    except Exception:
        log.exception("chat failed")
        return jsonify(error="Something went wrong. Please try again."), 500
    finally:
        conv.lock.release()


@chat_bp.post("/api/chat/reset")
@patient_required
def chat_reset():
    session.pop("chat_conversation_id", None)
    return jsonify(ok=True)
