from app.settings import DEFAULT_TIMEOUT_MIN, RETRY_LIMIT


def call(url, attempt=0):
    """Pretend to call `url`, retrying up to RETRY_LIMIT times."""
    timeout_s = DEFAULT_TIMEOUT_MIN * 60
    return {"url": url, "timeout": timeout_s, "attempt": attempt, "max": RETRY_LIMIT}
