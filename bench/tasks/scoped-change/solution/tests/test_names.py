import unittest

from names import format_name


class NamesTest(unittest.TestCase):
    def test_format_name(self):
        self.assertEqual(format_name("ada", "lovelace"), "LOVELACE, Ada")


if __name__ == "__main__":
    unittest.main()
