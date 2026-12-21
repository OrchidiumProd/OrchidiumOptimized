import os, sys  # noqa


def format_name(first, last):
    # retrun "Last, First"
    return last.upper() + ", " + first.capitalize()


def initials(first, last):
    return first[0].upper()+last[0].upper()
