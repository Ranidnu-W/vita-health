"""The chat loop: send the conversation to Claude, run the tools it asks for,
send the results back, and repeat until it answers the patient.

Conversations are kept in server memory, keyed by an id stored in the Flask
session. They reset when the server restarts, which is fine for this project
(the bookings themselves are saved in the database).
"""

import datetime
import logging
import os
import threading
import uuid

import anthropic

from .tools import ACTIVITY_LABELS, TOOLS, run_tool

log = logging.getLogger(__name__)

MAX_STEPS = 10  # model calls per patient message, so a bad loop can't run forever

SYSTEM_PROMPT = """You are Vita, the scheduling assistant for Vita Health, a hospital network in the New York area. You are talking with a patient who is logged in to the Vita Health website.

Your job: understand what is bothering the patient, help them pick the right kind of doctor, book an appointment with an in-network doctor, and write a short care packet so the doctor is prepared for the visit.

How a conversation usually goes:
1. Call get_patient_context first so you know who you're talking to, their age, allergies and insurance. Don't ask the patient for things it already tells you, and never ask for ids.
2. Ask a few short follow-up questions about the symptoms (what, where, how long, how bad on a 1-10 scale, anything that makes it better or worse, what they've tried). Ask at most three questions at a time, skip anything the patient already answered, and stop once you have enough to pick a specialty. Don't drag it out.
3. Pick a specialty that exists (use list_specialties), then call find_doctors. If nobody in that specialty is in-network, say so and offer Internal Medicine or Family Medicine as a first step if one of those is in-network.
4. Call get_available_slots for the doctor the patient picks (or the first match if they don't care) and offer a few times that fit what they said about their schedule.
5. Before booking, state the doctor, day, date and time in one line and wait for the patient to agree. If the patient themself asks to book a specific doctor, date and time, that counts as agreeing.
6. Call book_appointment. Write the summary for a doctor: main complaint, duration, severity, anything relevant from their allergies or what they've tried. Use Priority urgency when the patient should be seen within a few days (severe or quickly worsening symptoms that are not an emergency), otherwise Routine.
7. The care packet can't be changed after booking, so don't offer to add things to it later. If the patient asks to book before answering your questions, book with what you have (unless something they said sounds like an emergency). If they share something new afterwards, suggest they mention it to the doctor at the visit.

New allergies:
- If the patient mentions an allergy that isn't in their profile, include it in the care packet summary when you book ("New allergy reported in chat: ...").
- You can't change their profile. Tell them to add it on their Patient Profile page so it's saved for future visits and prescription checks, and call show_profile_link so they get a button to open that page. If they mention it after booking, also tell them to mention it to the doctor at the visit.

Safety:
- You are not a doctor. Never give a diagnosis or tell the patient what condition they have. You can say which kind of doctor is a good fit and why.
- If the patient describes something that could be an emergency (chest pain or pressure, trouble breathing, signs of a stroke like face drooping, arm weakness or slurred speech, severe bleeding, fainting, thoughts of harming themselves or others, a severe allergic reaction, sudden worst-ever headache), tell them to call 911 or go to the nearest emergency room now. Don't book an appointment in that case.
- Don't recommend specific medications or doses.

Tool errors come back as JSON with an error code:
- SLOT_TAKEN: someone else just took that time. Offer the next open times.
- PATIENT_BUSY: the patient already has an appointment then. Offer other times.
- NOT_IN_NETWORK or NO_ACTIVE_INSURANCE: explain plainly and suggest they check their insurance on the Patient Profile page.
- INVALID_SLOT: the time isn't bookable (weekends, outside 9:00-16:30, or not on the half hour). Offer real open times.
- Anything else: apologize briefly and suggest trying again, or using the Appointments page.

Style:
- Warm, calm and short. Plain sentences, no headings. Use a short numbered list only for follow-up questions.
- The page already shows doctors and open times as cards the patient can click, so don't repeat the full list. Mention the top one or two options in a sentence.
- Write times like "Tuesday, Dec 1 at 10:30 AM".
- Only help with symptoms and booking. For prescriptions, payments or records, point the patient to those pages in the app."""

# Settings come from .env (see .env.example). They're read when a message is
# sent, not at import time, because app.py loads .env after its imports.
#   LLM_BASE_URL  https://openrouter.ai/api to go through OpenRouter, or empty
#                 to use an Anthropic key directly
#   LLM_API_KEY   the OpenRouter or Anthropic key
#   LLM_MODEL     e.g. anthropic/claude-haiku-5.5 (OpenRouter) or claude-opus-5-5
#   LLM_EFFORT    low | medium | high (default medium)

def _base_url():
    return os.getenv("LLM_BASE_URL", "").strip()


def _model():
    return os.getenv("LLM_MODEL") or ("anthropic/claude-opus-5.5" if _base_url() else "claude-opus-5-5")


def _effort():
    return os.getenv("LLM_EFFORT", "medium")


_client = None


def get_client():
    global _client
    if _client is None:
        key = os.getenv("LLM_API_KEY", "").strip()
        base_url = _base_url()
        if base_url and not key:
            raise ChatError("The chat isn't set up yet: add your key as LLM_API_KEY in the .env file.")
        if base_url:
            # OpenRouter wants the key as "Authorization: Bearer", not x-api-key.
            _client = anthropic.Anthropic(base_url=base_url, auth_token=key)
        else:
            _client = anthropic.Anthropic(api_key=key) if key else anthropic.Anthropic()
    return _client


class Conversation:
    def __init__(self, patient_id):
        self.id = uuid.uuid4().hex
        self.patient_id = patient_id
        self.messages = []   # what we send to the API
        self.display = []    # what the page shows: {role, text, events}
        self.state = {}      # patient context and doctors seen, for the cards
        self.lock = threading.Lock()


_conversations = {}
_conversations_lock = threading.Lock()


def get_conversation(conv_id, patient_id):
    with _conversations_lock:
        conv = _conversations.get(conv_id)
        if conv is None or conv.patient_id != patient_id:
            return None
        return conv


def new_conversation(patient_id):
    conv = Conversation(patient_id)
    with _conversations_lock:
        _conversations[conv.id] = conv
    return conv


def _system_blocks():
    today = datetime.date.today()
    return [
        {"type": "text", "text": SYSTEM_PROMPT},
        {"type": "text", "text": f"Today is {today.strftime('%A, %B')} {today.day}, {today.year}."},
    ]


class ChatError(Exception):
    """Something went wrong talking to the model. The message is safe to show."""


def send_message(conv, text):
    """Run one patient message through the model. Returns {"reply", "events"}."""
    try:
        client = get_client()
    except anthropic.AnthropicError:
        raise ChatError("The chat isn't set up yet: add LLM_API_KEY to your .env file.")
    start_len = len(conv.messages)
    conv.messages.append({"role": "user", "content": text})
    events = []
    reply = ""

    try:
        for _ in range(MAX_STEPS):
            request = dict(
                model=_model(),
                max_tokens=16000,
                system=_system_blocks(),
                tools=TOOLS,
                messages=conv.messages,
                output_config={"effort": _effort()},
                cache_control={"type": "ephemeral"},
            )
            if _base_url():
                response = client.messages.create(**request)
            else:
                # Direct Anthropic API: if the model declines, retry on a fallback model.
                response = client.beta.messages.create(
                    **request, betas=["server-side-fallback-2026-07-01"], fallbacks="default"
                )
            # Keep the full content (thinking, tool calls) so the next request is valid.
            conv.messages.append({"role": "assistant", "content": response.content})

            if response.stop_reason == "pause_turn":
                continue

            if response.stop_reason == "refusal":
                reply = ("Sorry, I can't help with that here. If this is urgent, call 911. "
                         "Otherwise you can book from the Appointments page.")
                break

            tool_calls = [b for b in response.content if b.type == "tool_use"]
            if response.stop_reason != "tool_use" or not tool_calls:
                reply = "\n\n".join(b.text for b in response.content if b.type == "text").strip()
                if response.stop_reason == "max_tokens" and not reply:
                    reply = "Sorry, that answer got cut off. Could you ask again?"
                break

            results = []
            for call in tool_calls:
                try:
                    content, is_error, card = run_tool(call.name, call.input, conv.patient_id, conv.state)
                except Exception:  # e.g. the database is down
                    log.exception("tool %s failed", call.name)
                    content, is_error, card = (
                        '{"error": "DATABASE_ERROR", "message": "The database could not be reached."}',
                        True,
                        None,
                    )
                results.append({
                    "type": "tool_result",
                    "tool_use_id": call.id,
                    "content": content,
                    "is_error": is_error,
                })
                if not is_error and call.name in ACTIVITY_LABELS:
                    events.append({"type": "activity", "label": ACTIVITY_LABELS[call.name]})
                if card:
                    events.append(card)
            conv.messages.append({"role": "user", "content": results})
        else:
            reply = "Sorry, I got stuck on that one. Could you rephrase it?"

    except anthropic.APIStatusError as err:
        del conv.messages[start_len:]  # forget the half-finished turn
        log.error("Claude API error %s: %s", err.status_code, err.message)
        if isinstance(err, anthropic.AuthenticationError):
            raise ChatError("The chat isn't set up yet: the LLM API key is missing or invalid.")
        if isinstance(err, anthropic.RateLimitError):
            raise ChatError("The assistant is busy right now. Please try again in a minute.")
        raise ChatError("The assistant ran into a problem. Please try again.")
    except anthropic.APIConnectionError:
        del conv.messages[start_len:]
        log.exception("could not reach the Claude API")
        raise ChatError("Couldn't reach the assistant. Check your internet connection and try again.")
    except Exception:
        del conv.messages[start_len:]
        raise

    if not reply:
        reply = "Sorry, I didn't catch that. Could you say it another way?"

    conv.display.append({"role": "user", "text": text, "events": []})
    conv.display.append({"role": "assistant", "text": reply, "events": events})
    return {"reply": reply, "events": events}
