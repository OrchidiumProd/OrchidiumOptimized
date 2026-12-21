import unittest

from shop.pagination import paginate
from shop.pricing import with_vat


class BasicTest(unittest.TestCase):
    def test_first_page(self):
        self.assertEqual(paginate(list(range(5)), 1, 2)[0], [0, 1])

    def test_vat(self):
        self.assertEqual(with_vat(10), 12.0)


if __name__ == "__main__":
    unittest.main()
