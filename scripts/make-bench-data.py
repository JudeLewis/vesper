#!/usr/bin/env python3
"""Makes the files KeyboardBench types and swipes (SPEC.md 9.2), from Tatoeba's English sentences
(eng_sentences.tsv.bz2) and FUTO's held-out swipes (swipe.futo.org's dev.jsonl, MIT licence).
Run by scripts/keyboard-bench.sh:
  python3 -I scripts/make-bench-data.py eng_sentences.tsv.bz2 dev.jsonl out-folder
Writes sentences.txt (30,000 sentences, lower case, letters only) and swipes.tsv (every 8th swipe
held upright: the word before it, the word, and t,x,y points in FUTO's keyboard's proportions).
"""
import bz2, json, os, random, re, sys

sentences_file, swipes_file, out = sys.argv[1:4]

lines = bz2.open(sentences_file, "rt", encoding="utf-8").read().splitlines()
random.seed(11)
random.shuffle(lines)
kept = 0
with open(os.path.join(out, "sentences.txt"), "w") as f:
    for line in lines:
        text = line.split("\t")[-1].lower().replace("'", "").replace("’", "")
        if re.search(r"[^\x00-\x7f]", text):
            continue
        words = re.findall(r"[a-z]+", text)
        if words:
            f.write(" ".join(words) + "\n")
            kept += 1
        if kept >= 30000:
            break

before = {}
with open(swipes_file) as f, open(os.path.join(out, "swipes.tsv"), "w") as o:
    for number, line in enumerate(f, 1):
        swipe = json.loads(line)
        word, session, time = swipe.get("word", ""), swipe.get("session"), swipe.get("timestamp", 0)
        last = before.get(session)
        before[session] = (word.lower(), time)
        points = swipe.get("data", [])
        if number % 8 or swipe.get("orientation") != "portrait-primary" or not re.fullmatch(r"[A-Za-z]+", word) or len(points) < 2:
            continue
        start = points[0]["t"]
        context = last[0] if last and 0 < time - last[1] < 60000 and re.fullmatch(r"[a-z']+", last[0]) else ""
        path = ";".join("%.4f,%.5f,%.5f" % ((p["t"] - start) / 1000, p["x"], p["y"]) for p in points)
        o.write("%s\t%s\t%s\n" % (context, word.lower(), path))
