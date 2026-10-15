"""A tiny API built to make container and Kubernetes behaviour visible.

Every response says which pod answered and which version is running, so you can watch
load balancing, rolling updates and self-healing happen.
"""

import os
import socket
import threading
import time

from fastapi import FastAPI

app = FastAPI()
STARTED = time.time()


@app.get("/")
def hello():
    return {
        "message": os.getenv("GREETING", "hello"),  # from a ConfigMap in Kubernetes
        "version": os.getenv("APP_VERSION", "dev"),  # changes during a rolling update
        "pod": socket.gethostname(),  # container id in Docker, pod name in Kubernetes
        "api_key_set": bool(os.getenv("API_KEY")),  # from a Secret; never echo the value
        "uptime_s": round(time.time() - STARTED, 1),
    }


@app.get("/healthz")
def healthz():
    """Liveness: is the process alive? Kubernetes restarts the container if not."""
    return {"ok": True}


@app.get("/readyz")
def readyz():
    """Readiness: can this pod take traffic? Kubernetes only routes to ready pods."""
    return {"ready": True}


@app.post("/crash")
def crash():
    """Kill the process (after replying) to watch Kubernetes restart it."""
    threading.Timer(0.5, lambda: os._exit(1)).start()
    return {"crashing": socket.gethostname()}
