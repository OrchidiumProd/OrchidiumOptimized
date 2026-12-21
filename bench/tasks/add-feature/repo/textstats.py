import argparse
import re
import sys

WORD = re.compile(r"[A-Za-zÀ-ÿ']+")


def words(text):
    return WORD.findall(text)


def stats(text):
    return len(text.splitlines()), len(words(text)), len(text)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Count lines, words and characters.")
    parser.add_argument("file")
    args = parser.parse_args(argv)
    with open(args.file, encoding="utf-8") as f:
        text = f.read()
    lines, nwords, chars = stats(text)
    print(f"{lines} lines, {nwords} words, {chars} chars")
    return 0


if __name__ == "__main__":
    sys.exit(main())
