from datetime import timedelta

_IDLE_LIMIT = timedelta(minutes=45)


def is_stale(session, now):
    """True when `session` has been idle longer than the idle limit."""
    return now - session["last_seen"] > _IDLE_LIMIT
