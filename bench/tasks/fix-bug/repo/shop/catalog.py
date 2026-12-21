from shop.pagination import paginate

PRODUCTS = [f"product-{i:02d}" for i in range(1, 24)]


def list_products(page=1, per_page=10):
    """Return one page of products and the total number of pages."""
    return paginate(PRODUCTS, page, per_page)
