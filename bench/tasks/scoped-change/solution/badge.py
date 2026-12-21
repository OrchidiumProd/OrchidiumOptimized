from names import format_name, initials


def badge(person):
    l = format_name(person["first"], person["last"])
    return "[" + initials(person["first"], person["last"]) + "] " + l
