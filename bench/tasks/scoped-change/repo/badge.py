from names import fmt_name, initials


def badge(person):
    l = fmt_name(person["first"], person["last"])
    return "[" + initials(person["first"], person["last"]) + "] " + l
