#!/usr/bin/env python3
"""Makes Sources/VesperCore/EmojiNames.swift, the names for emoji said out loud (SPEC.md 4.6).

Only needed to change the list itself; the finished file is committed. Give it the same Unicode
list as scripts/make-emoji.py (the licence is in iPhone/Keyboard/words-licence.txt):
https://unicode.org/Public/emoji/15.1/emoji-test.txt

  python3 -I scripts/make-emoji-names.py emoji-test.txt > Sources/VesperCore/EmojiNames.swift

Each emoji's Unicode name in small letters, without colons ("face with tears of joy", "flag united
kingdom"), and a flag's name the way people say it too ("united kingdom flag"). Skin tones are left
out, as on the keyboard's page, and so are names with brackets or commas, which nobody says.
"""
import re, sys

names = {}
for line in open(sys.argv[1], encoding="utf-8"):
    match = re.match(r"([0-9A-F ]+?)\s*; fully-qualified\s+# (\S+) E\d+\.\d+ (.+)$", line)
    if not match:
        continue
    points = [int(point, 16) for point in match.group(1).split()]
    if any(0x1F3FB <= point <= 0x1F3FF for point in points):
        continue
    emoji = "".join(map(chr, points))
    name = match.group(3).strip().lower().replace("’", "'")
    if any(mark in name for mark in "(),"):
        continue
    plain = " ".join(name.replace(":", " ").replace("&", "and").split())
    said = [plain]
    if name.startswith("flag:"):
        said.append(plain[len("flag "):] + " flag")
    for each in said:
        names.setdefault(each, emoji)

print("// Made by scripts/make-emoji-names.py from Unicode's emoji-test.txt (15.1). Don't edit by hand.")
print()
print("extension Emoji {")
print("    /// Each line: a name, a tab, the emoji.")
print('    static let unicodeList = """')
for name, emoji in names.items():
    print(f"        {name}\t{emoji}")
print('        """')
print("}")
