import unittest

import names
from badge import badge
from report import attendees


class HiddenRenameTest(unittest.TestCase):
    def test_renamed(self):
        self.assertEqual(names.format_name("ada", "lovelace"), "LOVELACE, Ada")
        self.assertFalse(hasattr(names, "fmt_name"))

    def test_callers(self):
        self.assertEqual(badge({"first": "ada", "last": "lovelace"}), "[AL] LOVELACE, Ada")
        self.assertEqual(attendees([("ada", "lovelace"), ("alan", "turing")]),
                         "LOVELACE, Ada\nTURING, Alan")


if __name__ == "__main__":
    unittest.main()
