import names


def attendees(people):
    out = []
    for p in people:
        out.append(names.format_name(p[0], p[1]))
    return "\n".join(out)
