"""Vita Health Flask app.

Run from the repo root:

    pip install -r requirements.txt
    cp .env.example .env      # then fill in the values
    flask --app backend.app run

Other parts of the app add their own blueprints in create_app() below.
"""
import os
from datetime import timedelta

from dotenv import load_dotenv
from flask import Flask, redirect, url_for

from backend import db, security
from backend.auth import bp as auth_bp
from backend.chat import chat_bp
from backend.patient import bp as patient_bp
from backend.doctor import doctor_bp
from backend.security import current_user, home_for

load_dotenv()


def create_app():
    app = Flask(__name__)

    secret = os.environ.get('SECRET_KEY')
    if not secret:
        raise RuntimeError('SECRET_KEY must be set in .env (see .env.example)')

    app.config.update(
        SECRET_KEY=secret,
        # Session cookie: not readable by JavaScript, not sent on cross-site requests,
        # and only sent over HTTPS when SESSION_COOKIE_SECURE=1 (set it once hosted on HTTPS).
        SESSION_COOKIE_HTTPONLY=True,
        SESSION_COOKIE_SAMESITE='Lax',
        SESSION_COOKIE_SECURE=os.environ.get('SESSION_COOKIE_SECURE') == '1',
        PERMANENT_SESSION_LIFETIME=timedelta(hours=2),
        # Where each role lands after logging in. Change these to match the real pages.
        PATIENT_HOME=os.environ.get('PATIENT_HOME', '/patient/appointments'),
        DOCTOR_HOME=os.environ.get('DOCTOR_HOME', '/dashboard'),
    )

    db.init_app(app)
    security.init_app(app)
    app.register_blueprint(auth_bp)
    app.register_blueprint(chat_bp)
    app.register_blueprint(doctor_bp)    
    app.register_blueprint(patient_bp)

    @app.get('/')
    def index():
        user = current_user()
        if user is None:
            return redirect(url_for('auth.login'))
        return redirect(home_for(user['role']))

    return app


app = create_app()
