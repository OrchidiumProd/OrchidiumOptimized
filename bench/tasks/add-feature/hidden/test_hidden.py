import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def run(*args, text="Le chat et le chien. Le Chat dort!\nUn chien, un chat.\n"):
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as f:
        f.write(text)
    try:
        out = subprocess.run([sys.executable, os.path.join(HERE, "textstats.py"), f.name, *args],
                             capture_output=True, text=True, timeout=30)
    finally:
        os.unlink(f.name)
    return out


class HiddenTopTest(unittest.TestCase):
    def test_default_unchanged(self):
        out = run()
        self.assertEqual(out.returncode, 0)
        self.assertEqual(out.stdout, "2 lines, 12 words, 54 chars\n")

    def test_top_three(self):
        out = run("--top", "3")
        self.assertEqual(out.returncode, 0)
        self.assertEqual(out.stdout.strip().splitlines(), ["chat 3", "le 3", "chien 2"])

    def test_top_more_than_words(self):
        out = run("--top", "50", text="b a b\n")
        self.assertEqual(out.stdout.strip().splitlines(), ["b 2", "a 1"])


if __name__ == "__main__":
    unittest.main()
