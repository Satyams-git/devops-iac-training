"""Small Flask app for the capstone project.

Every page shows WHICH server answered, so you can watch the load balancer
switch between the two web servers and see a rolling update happen.
"""
import hashlib
import os
import socket
from datetime import datetime, timezone

from flask import Flask, jsonify, render_template

app = Flask(__name__)

APP_VERSION = os.environ.get("APP_VERSION", "dev")
APP_ENV = os.environ.get("APP_ENV", "local")
APP_COLOR = os.environ.get("APP_COLOR", "#2563eb")
APP_SECRET = os.environ.get("APP_SECRET", "")
STARTED_AT = datetime.now(timezone.utc)


def secret_fingerprint() -> str:
    """Prove the secret arrived without ever showing it."""
    if not APP_SECRET:
        return "not set"
    return hashlib.sha256(APP_SECRET.encode()).hexdigest()[:8]


def server_info() -> dict:
    hostname = socket.gethostname()
    try:
        ip = socket.gethostbyname(hostname)
    except OSError:
        ip = "unknown"
    return {
        "hostname": hostname,
        "private_ip": ip,
        "version": APP_VERSION,
        "environment": APP_ENV,
        "secret_fingerprint": secret_fingerprint(),
        "started_at": STARTED_AT.isoformat(timespec="seconds"),
    }


@app.route("/")
def index():
    return render_template("index.html", info=server_info(), color=APP_COLOR)


@app.route("/api/info")
def api_info():
    return jsonify(server_info())


@app.route("/health")
def health():
    # Used by the AWS load balancer and by Ansible's health checks
    return jsonify(status="ok", version=APP_VERSION), 200


if __name__ == "__main__":
    # Only for local testing. On the servers gunicorn runs the app.
    app.run(host="127.0.0.1", port=8000, debug=False)
