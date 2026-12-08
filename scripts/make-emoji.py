#!/usr/bin/env python3
"""Makes iPhone/Keyboard/emoji.txt, the keyboard's emoji page (SPEC.md 9.2).

Only needed to change the list itself; the finished file is committed. Give it Unicode's list of
emoji, of a version that every iPhone Vesper runs on can show (the licence is in
iPhone/Keyboard/words-licence.txt): https://unicode.org/Public/emoji/15.1/emoji-test.txt

  python3 -I scripts/make-emoji.py emoji-test.txt > iPhone/Keyboard/emoji.txt

One line for each group: its name, a tab, and its emoji. Skin tones are left out.
"""
import re, sys

# As on the iPhone's own keyboard.
GROUPS = {
    "Smileys & People": ["Smileys & Emotion", "People & Body"],
    "Animals & Nature": ["Animals & Nature"],
    "Food & Drink": ["Food & Drink"],
    "Activity": ["Activities"],
    "Travel & Places": ["Travel & Places"],
    "Objects": ["Objects"],
    "Symbols": ["Symbols"],
    "Flags": ["Flags"],
}

found, group = {}, None
for line in open(sys.argv[1], encoding="utf-8"):
    if line.startswith("# group:"):
        group = line.split(":", 1)[1].strip()
    match = re.match(r"([0-9A-F ]+?)\s*; fully-qualified\s", line)
    if match:
        points = [int(point, 16) for point in match.group(1).split()]
        if not any(0x1F3FB <= point <= 0x1F3FF for point in points):
            found.setdefault(group, []).append("".join(map(chr, points)))

for name, parts in GROUPS.items():
    print(name + "\t" + " ".join(emoji for part in parts for emoji in found[part]))
