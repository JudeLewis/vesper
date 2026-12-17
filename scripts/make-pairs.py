#!/usr/bin/env python3
"""Makes iPhone/Keyboard/pairs.txt: how often each of the commonest words follows another, for
putting the space back between two run together ("thisis": this is) (SPEC.md 9.2). Only pairs
people really write are split, so a slip in one word ("theit" for their) isn't made two.

Only needed to change the list itself; the finished file is committed. Give it the keyboard's word
list and Tatoeba's English sentences (the licence is in iPhone/Keyboard/words-licence.txt):
https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2

  python3 -I scripts/make-pairs.py iPhone/Keyboard/words.txt eng_sentences.tsv.bz2 > iPhone/Keyboard/pairs.txt

Lines, sorted: two words as typed (letters only) and how often the second follows the first;
"word *" is how often the first is followed by any word. Only counts, never sentences.
"""
import bz2, collections, re, sys

word_list, sentences = sys.argv[1:3]
# The words that can be run together: the ones the keyboard counts as everyday (TypingWords.everyday).
EVERYDAY = 20000
LEAST = 20
everyday = {line.split()[0] for line in open(word_list) if int(line.split()[1]) >= EVERYDAY}

token = re.compile(r"[a-z']+|[^\sa-z']")
pairs, firsts = collections.Counter(), collections.Counter()
with bz2.open(sentences, "rt", encoding="utf-8", errors="ignore") as lines:
    for line in lines:
        found = [t.replace("'", "") for t in token.findall(line.rstrip("\n").split("\t")[-1].lower().replace("’", "'"))]
        for first, second in zip(found, found[1:]):
            if first in everyday and re.match(r"[a-z]", second):
                firsts[first] += 1
                if second in everyday:
                    pairs[first, second] += 1

out = [f"{first} * {count}" for first, count in firsts.items()]
out += [f"{first} {second} {count}" for (first, second), count in pairs.items() if count >= LEAST]
print("\n".join(sorted(out)))
