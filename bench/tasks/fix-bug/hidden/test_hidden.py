import unittest

from shop.catalog import list_products
from shop.pagination import paginate


class HiddenPaginationTest(unittest.TestCase):
    def test_pages_cover_every_item_once(self):
        items = list(range(23))
        _, pages = paginate(items, 1, 10)
        self.assertEqual(pages, 3)
        seen = []
        for p in range(1, pages + 1):
            seen += paginate(items, p, 10)[0]
        self.assertEqual(seen, items)

    def test_second_page(self):
        self.assertEqual(paginate(list(range(5)), 2, 2)[0], [2, 3])

    def test_exact_multiple(self):
        self.assertEqual(paginate(list(range(20)), 2, 10), (list(range(10, 20)), 2))

    def test_empty(self):
        self.assertEqual(paginate([], 1, 10)[0], [])

    def test_catalog_last_page(self):
        products, pages = list_products(3)
        self.assertEqual(pages, 3)
        self.assertEqual(products, ["product-21", "product-22", "product-23"])

    def test_invalid_arguments_still_rejected(self):
        with self.assertRaises(ValueError):
            paginate([1], 0, 10)
        with self.assertRaises(ValueError):
            paginate([1], 1, 0)


if __name__ == "__main__":
    unittest.main()
