#!/usr/bin/env python3
"""Makes iPhone/Keyboard/twins.txt: words that are also a contraction typed without its apostrophe
("ill" and I'll, "its" and it's), and how often each is meant next to the words around it
(SPEC.md 9.2). The keyboard changes one only when the words either side make it clear.

Only needed to change the list itself; the finished file is committed. Give it Tatoeba's English
sentences (the licence is in iPhone/Keyboard/words-licence.txt):
https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2

  python3 -I scripts/make-twins.py eng_sentences.tsv.bz2 > iPhone/Keyboard/twins.txt

Lines, sorted, of a kind, the word typed, a context, then how often the plain word and how often
the contraction:
  = ill I'll 1165 16169    the word, how the contraction is written, and both in all
  < ill ^ 3 5000           the word before ("^" a sentence's start, "," a comma)
  > ill be 2 3000          the word after ("." a full stop or other mark, or the end)
  ~ ill ^ be 0 2000        both
Only counts of words are kept, never sentences.
"""
import bz2, collections, re, sys

PAIRS = {"ill": "I'll", "id": "I'd", "lets": "let's", "were": "we're", "well": "we'll", "its": "it's",
         "hell": "he'll", "shell": "she'll", "wed": "we'd", "shed": "she'd"}
TWIN = {written.lower(): plain for plain, written in PAIRS.items()}
# Fewer times than this and a context says nothing.
LEAST, LEAST_BOTH = 5, 10

token = re.compile(r"[a-z']+|[^\sa-z']")
total, sides = collections.Counter(), collections.Counter()
with bz2.open(sys.argv[1], "rt", encoding="utf-8", errors="ignore") as lines:
    for line in lines:
        found = token.findall(line.rstrip("\n").split("\t")[-1].lower().replace("’", "'"))
        for at, word in enumerate(found):
            plain = word if word in PAIRS else TWIN.get(word)
            if not plain:
                continue
            meant = int(word in TWIN)
            before = found[at - 1] if at else "^"
            if not re.match(r"[a-z]", before):
                before = "," if before in ",;:" else "^"
            after = found[at + 1] if at + 1 < len(found) else "."
            if not re.match(r"[a-z]", after):
                after = "."
            total[plain, meant] += 1
            sides["<", plain, before, meant] += 1
            sides[">", plain, after, meant] += 1
            sides["~", plain, before + " " + after, meant] += 1

out = []
for plain, written in PAIRS.items():
    out.append(f"= {plain} {written} {total[plain, 0]} {total[plain, 1]}")
contexts = {key[:3] for key in sides}
for kind, plain, context in contexts:
    counts = sides[kind, plain, context, 0], sides[kind, plain, context, 1]
    if sum(counts) >= (LEAST_BOTH if kind == "~" else LEAST):
        out.append(f"{kind} {plain} {context} {counts[0]} {counts[1]}")
print("\n".join(sorted(out)))
