def with_vat(price, rate=0.2):
    """Price including VAT, rounded to the cent."""
    return round(price * (1 + rate), 2)
