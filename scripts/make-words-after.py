#!/usr/bin/env python3
"""Makes iPhone/Keyboard/words-after.txt: which words follow which, with counts, so the keyboard
can tell which letter, and which word, is likely after the words before (SPEC.md 9.2).

Only needed to change the list itself; the finished file is committed. Give it the keyboard's word
list, Tatoeba's English sentences (the licence is in iPhone/Keyboard/words-licence.txt) and the
sentences KeyboardBench types (sentences.txt, made by scripts/make-bench-data.py), which are left
out, with any other line of the same words, so the bench isn't typing sentences the list has seen.
The bench picks its sentences from whichever export it downloads, so a list made from one export
only leaves out that export's (the committed list: Tatoeba's export of 12 Dec 2026):
https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2

  python3 -I scripts/make-words-after.py iPhone/Keyboard/words.txt eng_sentences.tsv.bz2 sentences.txt > iPhone/Keyboard/words-after.txt

Lines, sorted by their bytes: what came before, a tab, how many words followed it and how many
different ones, then the commonest words after it, each with its count. What came before is a word,
two words, "^" (the start of a sentence), "^ word", "," (after a comma) or "#" (after a number).
Words are in lower case, letters only, as they're typed on the keys. Names are left out, as
Tatoeba's are mostly Tom and Mary. Only counts, never sentences.
"""
import bz2, collections, re, sys

word_list, sentences, bench = sys.argv[1:4]
# The commonest words after a word, and after two; two words only when they're common.
AFTER_ONE, AFTER_TWO, TWO_SEEN, LEAST = 50, 10, 200, 3

# Written with a capital, but not anybody's name.
KEEP_CAPITAL = set("""i monday tuesday wednesday thursday friday saturday sunday january february april june july september
    october november december christmas easter english british london tv uk ok""".split())

known = set()
for line in open(word_list):
    parts = line.split()
    letters, count, more = parts[0], int(parts[1]), parts[2:]
    written = next((part for part in more if part not in ("us", "uk")), letters)
    if count and (not written[0].isupper() or letters in KEEP_CAPITAL):
        known.add(letters)

left_out = {line.strip() for line in open(bench)}

pieces = re.compile(r"[A-Za-z]+(?:['’][A-Za-z]+)*|[.?!]+|,|[0-9]+|\S")
one, two = collections.defaultdict(collections.Counter), collections.defaultdict(collections.Counter)
with bz2.open(sentences, "rt", encoding="utf-8", errors="ignore") as lines:
    for line in lines:
        parts = line.rstrip("\n").split("\t")
        if len(parts) != 3:
            continue
        text = parts[2]
        # As make-bench-data.py writes the bench's sentences.
        if " ".join(re.findall(r"[a-z]+", text.lower().replace("'", "").replace("’", ""))) in left_out:
            continue
        before, last = None, "^"
        for token in pieces.findall(text):
            if token[0].isalpha():
                word = token.lower().replace("'", "").replace("’", "")
                if not word.isascii():
                    before, last = None, None
                    continue
                if last is not None:
                    one[last][word] += 1
                    if before is not None:
                        two[before + " " + last][word] += 1
                # What the next word comes after: only words on the list, not names.
                before = last if last is not None and last not in (",", "#") else None
                last = word if word in known else None
                if last is None:
                    before = None
            else:
                before = None
                last = "^" if token[0] in ".?!" else "," if token == "," else "#" if token[0].isdigit() else None

rows = {}
for counts, most, seen in ((one, AFTER_ONE, 5), (two, AFTER_TWO, TWO_SEEN)):
    for before, after in counts.items():
        total = sum(after.values())
        top = [(word, count) for word, count in after.most_common() if count >= LEAST and word in known][:most]
        if total >= seen and top:
            rows[before] = (total, len(after), top)
for before in sorted(rows, key=lambda row: row.encode()):
    total, different, top = rows[before]
    print(before + "\t" + f"{total} {different} " + " ".join(f"{word} {count}" for word, count in top))
