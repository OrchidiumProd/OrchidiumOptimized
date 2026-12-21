def page_count(total, per_page):
    """Number of pages needed to show `total` items, `per_page` at a time."""
    if per_page <= 0:
        raise ValueError("per_page must be positive")
    return total // per_page


def paginate(items, page, per_page):
    """Return (items of `page`, number of pages). Pages start at 1."""
    pages = page_count(len(items), per_page)
    if page < 1:
        raise ValueError("page starts at 1")
    start = (page - 1) * per_page - 1 if page > 1 else 0
    return items[start:start + per_page], pages
