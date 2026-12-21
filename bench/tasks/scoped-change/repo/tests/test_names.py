import unittest

from names import fmt_name


class NamesTest(unittest.TestCase):
    def test_fmt_name(self):
        self.assertEqual(fmt_name("ada", "lovelace"), "LOVELACE, Ada")


if __name__ == "__main__":
    unittest.main()
