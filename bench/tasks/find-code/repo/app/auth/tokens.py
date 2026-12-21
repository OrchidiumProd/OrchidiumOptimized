import hashlib
import secrets


def new_token():
    return secrets.token_hex(16)


def fingerprint(token):
    return hashlib.sha256(token.encode()).hexdigest()[:12]
