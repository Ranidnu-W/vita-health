# Chat

The AI assistant page (`/chat`). Patients describe their symptoms, the assistant picks a specialty, finds an in-network doctor, books the appointment and saves a care packet for the doctor. It only reaches the database through the five stored procedures in `database/chat_procedures.sql` (see `docs/ai_procedures_contract.md`), running as the `vita_chat` MySQL user, which can do nothing else.

## Files

- `routes.py`: the `/chat` page and the `/api/chat` endpoints (patients only)
- `agent.py`: the conversation loop with the model, and the system prompt
- `tools.py`: the tools the assistant can use, one per stored procedure, with input checks, plus `show_profile_link`, which only shows a button to the Patient Profile page (used when a patient mentions a new allergy)
- `procedures.py`: calls the procedures and turns `SIGNAL` errors into error codes
- `templates/chat/chat.html`, `static/chat/`: the page (extends `patient/base.html`)

## Setup

Besides the database settings from the main README, `.env` needs a model key:

```
LLM_API_KEY=<OpenRouter key from openrouter.ai/keys>
LLM_BASE_URL=https://openrouter.ai/api
LLM_MODEL=anthropic/claude-haiku-5.5
```

To use an Anthropic key instead, leave `LLM_BASE_URL` empty and set `LLM_MODEL=claude-opus-5-5`.

## Safety

- The patient id always comes from the login session, never from the model or the request.
- The model can only call the five procedures. It can't edit the patient's profile: new allergies go into the care packet and the patient is sent to the Patient Profile page to save them. Every tool input is checked before the call.
- Emergency symptoms get a "call 911" reply and nothing is booked. The 911 button on the page only shows a reminder and does not place calls.
- The assistant does not diagnose or recommend medications.
