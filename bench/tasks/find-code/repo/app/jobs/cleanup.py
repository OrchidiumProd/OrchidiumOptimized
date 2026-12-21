from datetime import timedelta

KEEP_LOGS = timedelta(days=14)


def expired_logs(logs, now):
    """Log entries older than KEEP_LOGS."""
    return [log for log in logs if now - log["at"] > KEEP_LOGS]
