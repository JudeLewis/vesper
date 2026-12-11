#!/bin/zsh
# Measures the iPhone keyboard (SPEC.md 9.2): wrong letters and words for pretend typists on 2,000
# real sentences, and how often real swipes give the right word. Downloads Tatoeba's sentences and
# FUTO's swipes (about 330 MB) into a temporary folder, deleted afterwards. Takes a few minutes.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/data"
echo "Downloading sentences and swipes…"
curl -sSfL -o "$work/data/eng_sentences.tsv.bz2" https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2
curl -sSfL -o "$work/data/dev.jsonl" https://huggingface.co/datasets/futo-org/swipe.futo.org/resolve/main/dev.jsonl
python3 -I scripts/make-bench-data.py "$work/data/eng_sentences.tsv.bz2" "$work/data/dev.jsonl" "$work"
if ! VESPER_BENCH="$work/sentences.txt" VESPER_BENCH_COUNT=2000 VESPER_SWIPES="$work/swipes.tsv" \
    swift test -c release -Xswiftc -enable-testing --filter KeyboardBench > "$work/log.txt" 2>&1; then
    tail -40 "$work/log.txt"
    echo "NOT OK: the measuring didn't run"
    exit 1
fi
grep -E "^==|^   [a-z]|^swipes" "$work/log.txt"
