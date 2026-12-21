from app.auth.session_policy import is_stale


def require_session(request, now):
    session = request.get("session")
    if session is None or is_stale(session, now):
        return {"status": 401}
    session["last_seen"] = now
    return None
