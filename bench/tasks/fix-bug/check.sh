#!/usr/bin/env bash
# Pass: the hidden pagination tests and the project's own tests pass.
# Usage: check.sh <workdir> <answer-file>
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$1" || exit 1
cp "$here/hidden/test_hidden.py" tests/ || exit 1
python3 -m unittest discover -s tests >/dev/null 2>&1
