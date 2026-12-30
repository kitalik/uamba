#!/bin/bash
# Word lists for build_data.py, taken from the GNU Aspell dictionaries (brew install aspell).
set -euo pipefail; export LC_ALL=en_US.UTF-8
cd "$(dirname "$0")/.."; mkdir -p data/words
# LC_ALL=C matters: in a UTF-8 locale macOS `sort -u` treats different Cyrillic words as equal and drops them.
get() { aspell --encoding=utf-8 -d "$2" dump master | aspell --encoding=utf-8 -l "$1" expand | tr ' ' '\n' | LC_ALL=C sort -u > "data/words/$1.txt"; echo "$1: $(wc -l < "data/words/$1.txt")"; }
get en en_US & get ru ru & get uk uk & wait
