from app.settings import CURRENCY


def total(lines):
    return sum(q * p for q, p in lines), CURRENCY
