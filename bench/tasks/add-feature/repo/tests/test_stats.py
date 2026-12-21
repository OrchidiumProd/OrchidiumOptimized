import unittest

from textstats import stats


class StatsTest(unittest.TestCase):
    def test_stats(self):
        self.assertEqual(stats("a b\nc\n"), (2, 3, 6))


if __name__ == "__main__":
    unittest.main()
