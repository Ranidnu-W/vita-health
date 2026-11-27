"""Application-level security shared by every route.

- login_required / patient_required / doctor_required: decorators for routes
- current_user(): who is logged in, taken from the session only
- CSRF protection for HTML forms
- Safe response headers

How other routes use it:

    from backend.security import patient_required, current_user

    @bp.get('/api/patient/appointments')
    @patient_required
    def my_appointments():
        patient_id = current_user()['patient_id']   # from the session, never from the request
        ...
"""
import hmac
import secrets
from functools import wraps
from urllib.parse import urlparse

from flask import abort, current_app, jsonify, redirect, request, session, url_for

UNSAFE_METHODS = {'POST', 'PUT', 'PATCH', 'DELETE'}


# ---------------------------------------------------------------- who is logged in

def current_user():
    """The logged-in user, or None. Ids come from the server-side session the
    login route created, so a request can never choose whose data it gets."""
    if 'account_id' not in session:
        return None
    return {
        'account_id': session['account_id'],
        'role': session['role'],
        'patient_id': session.get('patient_id'),
        'doctor_id': session.get('doctor_id'),
        'name': session.get('name'),
    }


def home_for(role):
    """Where each role lands after logging in."""
    if role == 'doctor':
        return current_app.config['DOCTOR_HOME']
    return current_app.config['PATIENT_HOME']


def _wants_json():
    return request.path.startswith('/api/') or request.is_json


def login_required(role=None):
    """Require a logged-in user, optionally with a given role.

    Not logged in: pages redirect to the login page, API routes return 401.
    Wrong role: pages redirect to that user's own home, API routes return 403.
    """
    def decorator(view):
        @wraps(view)
        def wrapped(*args, **kwargs):
            user = current_user()
            if user is None:
                if _wants_json():
                    return jsonify(error='Please log in.'), 401
                return redirect(url_for('auth.login', next=request.full_path.rstrip('?')))
            if role is not None and user['role'] != role:
                if _wants_json():
                    return jsonify(error='You do not have access to this.'), 403
                return redirect(home_for(user['role']))
            return view(*args, **kwargs)
        return wrapped

    # Allows both @login_required and @login_required('doctor')
    if callable(role):
        view, role = role, None
        return decorator(view)
    return decorator


patient_required = login_required('patient')
doctor_required = login_required('doctor')


def safe_next(target, role):
    """Only follow ?next= links that stay on this site (blocks open redirects)."""
    if target:
        parts = urlparse(target)
        if not parts.scheme and not parts.netloc and target.startswith('/') and not target.startswith('//'):
            return target
    return home_for(role)


# ---------------------------------------------------------------- CSRF

def csrf_token():
    if 'csrf_token' not in session:
        session['csrf_token'] = secrets.token_urlsafe(32)
    return session['csrf_token']


def _check_csrf():
    """HTML forms must send the session's CSRF token.

    JSON requests from our own pages (fetch with Content-Type: application/json)
    are allowed without a token: a form on another site cannot send that content
    type without a CORS preflight, and the session cookie is SameSite=Lax, so it
    is not sent on cross-site POSTs anyway.
    """
    if request.method not in UNSAFE_METHODS:
        return
    if request.is_json:
        return
    sent = request.form.get('csrf_token') or request.headers.get('X-CSRF-Token', '')
    expected = session.get('csrf_token', '')
    if not expected or not hmac.compare_digest(sent, expected):
        abort(400, description='Your form expired. Please go back, reload the page and try again.')


# ---------------------------------------------------------------- setup

def _security_headers(response):
    response.headers.setdefault('X-Content-Type-Options', 'nosniff')
    response.headers.setdefault('X-Frame-Options', 'DENY')
    response.headers.setdefault('Referrer-Policy', 'same-origin')
    if 'account_id' in session:
        # Pages with patient data should not be cached by the browser.
        response.headers.setdefault('Cache-Control', 'no-store')
    return response


def init_app(app):
    app.before_request(_check_csrf)
    app.after_request(_security_headers)
    app.jinja_env.globals['csrf_token'] = csrf_token
