#!/usr/bin/env python3
"""Makes iPhone/Keyboard/words.txt, the keyboard's list of English words (SPEC.md 9.2).

Only needed to change the list itself; the finished file is committed. Give it three things,
downloaded and unpacked first (their licences are in iPhone/Keyboard/words-licence.txt):

  1. SCOWL, for which words are real: https://sourceforge.net/projects/wordlist/ (the folder "final")
  2. Tatoeba's English sentences, for how often people use each word:
     https://downloads.tatoeba.org/exports/per_language/eng/eng_sentences.tsv.bz2
  3. Google Books' commonest words: https://norvig.com/google-books-common-words.txt

  python3 -I scripts/make-word-list.py scowl/final eng_sentences.tsv.bz2 common.txt > iPhone/Keyboard/words.txt

One word a line, sorted: the letters typed, how often it's used (0: a real word, never offered),
then how to write it if that's different (dont: don't), and "us" or "uk" if only one spells it so.
"""
import bz2, collections, glob, os, re, sys

scowl, sentences, books = sys.argv[1:4]
PLAIN = re.compile(r"[a-z]+$")

# ---- Which words are real -------------------------------------------------------------------

level = {}  # a lower case word: the SCOWL level it first appears at (10 common, 70 rare)
names = {}  # the same for words written with a capital
spelt = {"us": set(), "uk": set()}
for path in glob.glob(os.path.join(scowl, "*")):
    kind, size = os.path.basename(path).rsplit(".", 1)
    place, what = kind.rsplit("-", 1) if not kind.endswith("proper-names") else (kind[:-13], "proper-names")
    size = int(size)
    if size > 70 or place.startswith(("australian", "canadian")) or what not in ("words", "upper", "names", "proper-names"):
        continue
    if place.startswith(("variant_2", "variant_3", "british_variant_2")) and size > 35:
        continue
    for word in open(path, encoding="latin1").read().split():
        key = word.lower()
        if not PLAIN.match(key):
            continue
        into = level if what == "words" else names
        into[key] = min(size, into.get(key, 99))
        if what == "words" and place == "american":
            spelt["us"].add(key)
        if what == "words" and place in ("british", "british_z"):
            spelt["uk"].add(key)

# ---- How often each is used -----------------------------------------------------------------

lower, capital, opening = collections.Counter(), collections.Counter(), collections.Counter()
word_like = re.compile(r"[A-Za-z]+(?:'[A-Za-z]+)*")
with bz2.open(sentences, "rt", encoding="utf-8", errors="ignore") as lines:
    for line in lines:
        parts = line.rstrip("\n").split("\t")
        if len(parts) == 3:
            for place, word in enumerate(word_like.findall(parts[2].replace("’", "'"))):
                (opening if place == 0 else capital if word[0].isupper() else lower)[word.lower()] += 1
spoken = collections.Counter()
for counts in (lower, capital, opening):
    spoken.update(counts)
spoken_total = sum(spoken.values())

written = {}
for line in open(books):
    word, count = line.split()
    written[word.lower()] = int(count)
written_total = sum(written.values())
# Google Books splits "don't" into DON and T.
for piece in "don ll ve re isn didn doesn wasn couldn wouldn hadn hasn haven shouldn aren weren t s m d".split():
    written.pop(piece, None)


def per_million(word, count_spoken=True):
    s = spoken[word] * 1e6 / spoken_total if count_spoken else 0
    w = written.get(word, 0) * 1e6 / written_total
    return 0.7 * s + 0.3 * w if count_spoken else w


# ---- Words written with an apostrophe or a capital ------------------------------------------

# Typed without the apostrophe. Left out where the plain letters are a word too (its, well, were,
# ill, id, wed, shed, hell, shell, lets); "cant" and "wont" are words, but hardly ever meant.
apostrophes = """aren't can't couldn't didn't doesn't don't hadn't hasn't haven't isn't mustn't needn't shouldn't
    wasn't weren't won't wouldn't ain't I'm I've you're you've you'll you'd they're they've they'll they'd we've
    he'd he's she's it'll it'd that's that'll there's here's what's where's who's how's when's could've should've
    would've might've o'clock y'all""".split()
# The only names of three letters kept: most of SCOWL's are initials or foreign words.
short_names = set("""abe amy ann ben dan eli eva ian jim joe jon ken kim len leo liz mia ned ron roy sam sid tim tom zoe
    usa rio""".split())

# Everyday words SCOWL's everyday lists leave out, and roughly how often they're used per million.
extras = {
    # Books and example sentences hardly say hello.
    200: "hello hi hey thanks yeah okay lol haha mum",
    60: "ok okay yeah tv",
    25: "hi hey hiya yep yup nope thanks cheers gonna wanna gotta kinda lol haha bye hello wow oh ah aw mum mummy app apps email emails wifi online website google iphone",
    8: """sam dan sorta dunno lemme gimme hahaha hahahaha omg omw idk tbh ngl imo btw brb ttyl thx pls plz ty np fyi asap eta rn tmrw hmm hmmm umm
        ugh aww yay phew whoa oops eh ooh mate mates lads lol lmao fave telly maths covid lockdown selfie selfies emoji emojis hashtag
        blog vlog podcast podcasts livestream playlist laptop laptops ipad macbook airpods whatsapp facebook instagram tiktok
        youtube snapchat twitter netflix spotify uber deliveroo ebay paypal amazon android bluetooth screenshot screenshots
        screenshotted login logins username reboot texted texting unfollow unsubscribe offline voicemail voicemails app's
        takeaway takeaways footie cuppa brekkie pjs loo bestie besties hun babe bro bruv tbf ffs innit lowkey vibe vibes vegan vegans
        tech etc vs km kg cm mm mph am pm uk usa us eu tvs dvd gp ai pdf url id ids ps""",
    3: """barbie bbq barista hangry brunch prosecco gluten hummus halloumi burrito avocado smoothie latte lattes cappuccino espresso
        autocorrect dropdown checkbox hotspot chatbot chatbots dm dms gif gifs meme memes influencer influencers crypto bitcoin
        ebike scooter airbnb satnav freelancer freelancing coworking upskill onboarding webinar webinars zoom
        countertop treehouse seatbelt seatbelts lightbulb grandkids millennials cybersecurity cyber meds fiancee fiance
        declutter nonbinary noob video videos videogame videogames homeschool homeschooled tho thru nite ur cya xmas
        xx xxx xoxo nah na meh duh yikes yippee woohoo hooray gosh damn dammit heck jeez blimey crikey
        childcare healthcare skincare homepage inbox spam paywall timestamp toolbar todo todos""",
}
capitals = {"i": "I", "iphone": "iPhone", "ipad": "iPad", "macbook": "MacBook", "airpods": "AirPods", "whatsapp": "WhatsApp",
            "facebook": "Facebook", "instagram": "Instagram", "tiktok": "TikTok", "youtube": "YouTube", "snapchat": "Snapchat",
            "netflix": "Netflix", "spotify": "Spotify", "ebay": "eBay", "paypal": "PayPal", "bluetooth": "Bluetooth",
            "tv": "TV", "tvs": "TVs", "uk": "UK", "usa": "USA", "dvd": "DVD", "pdf": "PDF", "covid": "Covid", "xmas": "Xmas",
            "halloumi": "halloumi", "airbnb": "Airbnb", "gp": "GP", "sam": "Sam", "dan": "Dan", "bbq": "BBQ", "wifi": "WiFi", "lol": "lol"}
# Never turned into a name, though they're names too.
never_capital = set("""will may mark bill rose grace hope faith art sue drew frank grant jack china turkey polish march august
    god job jobs brown black white green young long hall king cook page read rice price stone wood woods west north south east
    bush field fields ford hill hills lake moore nick pat rob ray guy gene dean earl duke chase chance chip dale glen heath
    cliff clay penny ruby amber pearl jade ivy lily daisy violet olive iris dawn eve june april summer autumn joy
    mercedes max miles rich randy dusty rusty sandy woody harmony melody carol robin jay jean jeans lee van ham bob don
    ed al cal hank harry dick peter john barb buffy mike lance wade skip spike ernie alma christian christians catholic
    congress doctor mister mercury mars earth sun moon web internet""".split()) - {"april", "june", "john", "peter", "harry", "jean", "mike", "china"}

# Real words nobody wants offered.
rude = set("""arse arsehole arses ass asses asshole assholes bastard bastards bitch bitches bitching bitchy bollocks boner boob boobs
    bugger bullshit bum clit cock cocks cocksucker coon crap cum cunt cunts dick dickhead dicks dildo dyke fag faggot faggots fags
    fuck fucked fucker fuckers fucking fucks goddamn gook homo horny jizz kike kinky knob knobhead motherfucker motherfuckers
    motherfucking nazi negro negroes nigga nigger niggers orgasm paki penis piss pissed pissing poof porn porno prick pricks pube
    pubes pussy queer rape raped rapes raping rapist retard retarded retards scrotum semen shag shagged shagging shit shite shits
    shitted shitting shitty slag slags slut sluts slutty spastic spic spunk tit tits titties titty tosser tossers tranny twat twats
    vagina wank wanker wankers wanking wetback whore whores dumbass dammit xxx dyke dykes turd turds""".split())

# ---- The list -------------------------------------------------------------------------------

rows = {}  # letters typed: [how often, how it's written]


def add(key, often, written_as=None):
    row = rows.setdefault(key, [0, None])
    row[0] += often
    row[1] = written_as or row[1]


for key, size in level.items():
    often = per_million(key)
    if len(key) == 1 and key not in "ai":
        continue
    if len(key) == 2 and (size > 35 or often < 20):
        continue
    if len(key) == 3 and (size > 50 or often < 0.5):
        continue
    if len(key) == 4 and size > 60:
        continue
    if len(key) > 18 or (size > 60 and often < 0.15) or (size > 50 and often < 0.005):
        continue
    add(key, often)

for key, size in names.items():
    # Words that start with a capital: written so if they nearly always are, and aren't words too.
    if len(key) < 3 or len(key) > 18 or key in never_capital or size > 60 or (len(key) == 3 and key not in short_names):
        continue
    often = per_million(key, count_spoken=key in ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "january", "february", "april", "june", "july", "september", "october", "november", "december", "christmas", "english", "british"))
    seen, capitalised = lower[key] + capital[key], capital[key]
    if key in level and level[key] <= 60:
        if seen >= 50 and capitalised / seen > 0.97:
            rows.setdefault(key, [often, None])[1] = key.capitalize()
            rows[key][0] = min(rows[key][0], max(often, 1))
        continue
    if often >= 0.4:
        add(key, min(often, 60), key.capitalize())

for word in apostrophes:
    key = word.lower().replace("'", "")
    rows[key] = [per_million(word.lower()) + 1, word]
for often, words in extras.items():
    for key in words.split():
        if PLAIN.match(key):
            rows.setdefault(key, [0, None])
            rows[key][0] = max(rows[key][0], often)
for key, written_as in capitals.items():
    if written_as != key:
        rows.setdefault(key, [1, None])[1] = written_as
for key in rude:
    rows.setdefault(key, [0, None])[0] = 0
    rows[key][1] = None

only_us, only_uk = spelt["us"] - spelt["uk"], spelt["uk"] - spelt["us"]
for key in sorted(rows):
    often, written_as = rows[key]
    count = 0 if key in rude else max(1, round(often * 10))  # per ten million
    line = f"{key} {count}"
    if written_as:
        line += f" {written_as}"
    if key in only_us:
        line += " us"
    elif key in only_uk:
        line += " uk"
    print(line)
