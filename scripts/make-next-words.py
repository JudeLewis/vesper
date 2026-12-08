#!/usr/bin/env python3
"""Makes iPhone/Keyboard/next-words.txt, the words the keyboard offers next (SPEC.md 9.2).

Only needed to change the list itself; the finished file is committed. Give it the keyboard's word
list and Tatoeba's English sentences (the licence is in iPhone/Keyboard/words-licence.txt):
https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2

  python3 -I scripts/make-next-words.py iPhone/Keyboard/words.txt eng_sentences.tsv.bz2 > iPhone/Keyboard/next-words.txt

One line for each word, or two words, that can come before: those, a tab, and the likeliest words
next, best first. Sorted. "^" is the start of a sentence, "," a comma, "#" a number and "*" any word.
"""
import bz2, collections, re, sys

word_list, sentences = sys.argv[1:3]

# ---- Which words can be offered -------------------------------------------------------------

# Written with a capital, but not anybody's name.
KEEP_CAPITAL = set("""i monday tuesday wednesday thursday friday saturday sunday january february april june july september
    october november december christmas easter english british london tv uk ok""".split())
# Names, and things these sentences go on about more than people do.
LEAVE_OUT = set("""tom mary john boston australia french esperanto japanese japan kill killed murder murdered suicide gun
    died dead die kills killer killers kiss sex sexy drunk prison jail hate stupid fat ugly idiot hell damn naked gay bomb
    weapon weapons blood war god cancer""".split())
CONTRACTIONS = set("""i'm i've i'll i'd it's let's we're we'll we'd we've he'll he's he'd she'll she's she'd you're you've
    you'll you'd they're they've they'll they'd that's there's here's what's where's who's how's don't doesn't didn't can't
    couldn't won't wouldn't isn't aren't wasn't weren't hasn't haven't hadn't shouldn't""".split())

written = {}
known = set(CONTRACTIONS)
for line in open(word_list):
    parts = line.split()
    letters, count, more = parts[0], int(parts[1]), parts[2:]
    if count:
        known.add(letters)
    # British spellings come from the app's own rules, so only one of each pair is needed.
    if count == 0 or "uk" in more or letters in LEAVE_OUT:
        continue
    as_written = next((part for part in more if part != "us"), letters)
    if as_written[0].isupper() and letters not in KEEP_CAPITAL or "'" in as_written:
        continue
    written[letters] = as_written


def offer(token):
    """How a word is written if it can be offered, or None."""
    key = token.lower()
    if key in CONTRACTIONS:
        return "I" + key[1:] if key.startswith("i'") else key
    if key == "a" or len(key) > 1 or key == "i":
        return written.get(key)
    return None


# ---- What comes after what ------------------------------------------------------------------

pieces = re.compile(r"[A-Za-z]+(?:'[A-Za-z]+)*|[.?!]+|,|[0-9]+|\S")
ME = set("i i'm i've i'll i'd you you're you'll my your we we're we'll let's me us please thanks".split())
one, two = collections.defaultdict(collections.Counter), collections.defaultdict(collections.Counter)
with bz2.open(sentences, "rt", encoding="utf-8", errors="ignore") as lines:
    for line in lines:
        parts = line.rstrip("\n").split("\t")
        if len(parts) != 3:
            continue
        found = pieces.findall(parts[2].replace("’", "'"))
        # People write messages about themselves and each other, not about Tom.
        weight = 3 if any(token.lower() in ME for token in found) else 1
        before, last = None, "^"
        for token in found:
            if token[0].isalpha():
                can = offer(token)
                if can and last:
                    one[last][can] += weight
                    if before and last not in "^,#":
                        two[before + " " + last][can] += weight
                before, last = last if last and last not in ",#" else None, token.lower() if token[0].islower() or can else None
            else:
                before, last = None, "^" if token[0] in ".?!" else "," if token == "," else "#" if token[0].isdigit() else None

# ---- What people say in messages, which the sentences have too little of -----------------------

MESSAGES = """
^: I The I'm
*: and is to
#: pm minutes people
hi: there how I
hey: how are I'm
hello: there how I
^ thank: you
thank you: so for very
thanks: so for I
thanks so: much
see you: soon there later
on my: way own phone
let me: know see
good: morning luck idea
good morning: how I hope
good night: love see sleep
happy: birthday to with
happy birthday: to hope have
sounds: good great like
sounds good: to I'll see
how are: you things we
how are you: doing today getting
are you: free okay coming
what time: are is do
be there: in soon at
running: late out a
i'm running: late a out
on the: way phone train
love: you it to
my: phone house way
love you: too so lots
miss you: too so lots
can you: please send get
could you: please send let
would you: like mind be
i'll be: there back home
hope you: are have had
hope you're: well okay doing
i'm on: my the it
i'm so: sorry happy tired
good luck: with today for
no worries: at I'll if
no: worries problem I
sorry: for I about
so sorry: for to I
looking: forward for at
looking forward: to
forward to: seeing it hearing
speak: soon to
talk: to soon about
catch up: soon with on
next: week time year
last: night week year
right: now here
at the: moment same end
as soon: as
soon as: possible I you
a bit: of late more
a lot: of more
to be: honest a there
just got: home back a
on way: home back to
what are: you we the
are: you we they
are you up: to
you up: to
let's: go do get
kind: of regards
best: wishes of for
i can't: wait believe come
can't wait: to for
wait to: see hear get
"""
chosen = {}
for line in MESSAGES.strip().splitlines():
    before, words = line.split(": ")
    if len(before.split()) <= 2:
        chosen[before] = words.split()

# ---- The list -------------------------------------------------------------------------------

rows = {}
for before, counts in one.items():
    if sum(counts.values()) >= 40 and (before in "^,#" or before in known):
        rows[before] = [word for word, count in counts.most_common(8) if count >= 3][:4]
for before, counts in two.items():
    first, last = before.split(" ")
    top = [word for word, count in counts.most_common(3) if count >= 5]
    # Not worth the room if it's what the last word gives by itself.
    if sum(counts.values()) >= 160 and top and top != rows.get(last, [])[: len(top)]:
        rows[before] = top
for before, words in chosen.items():
    rows[before] = words + [word for word in rows.get(before, []) if word not in words][: max(0, 4 - len(words))]
for before in sorted(rows, key=lambda row: row.encode()):
    if rows[before]:
        print(before + "\t" + " ".join(rows[before]))
