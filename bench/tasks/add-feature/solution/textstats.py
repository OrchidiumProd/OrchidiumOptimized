import argparse
import re
import sys
from collections import Counter

WORD = re.compile(r"[A-Za-zÀ-ÿ']+")


def words(text):
    return WORD.findall(text)


def stats(text):
    return len(text.splitlines()), len(words(text)), len(text)


def top_words(text, n):
    counts = Counter(w.lower() for w in words(text))
    return sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))[:n]


def main(argv=None):
    parser = argparse.ArgumentParser(description="Count lines, words and characters.")
    parser.add_argument("file")
    parser.add_argument("--top", type=int, metavar="N", help="print the N most frequent words")
    args = parser.parse_args(argv)
    with open(args.file, encoding="utf-8") as f:
        text = f.read()
    if args.top is not None:
        for word, count in top_words(text, args.top):
            print(f"{word} {count}")
        return 0
    lines, nwords, chars = stats(text)
    print(f"{lines} lines, {nwords} words, {chars} chars")
    return 0


if __name__ == "__main__":
    sys.exit(main())
