#!/bin/zsh
# Checks the speech model end to end without anyone speaking: the Mac's own
# voice says a sentence into a file, Vesper's test mode transcribes it, and
# this prints OK if the key words came back (with British spelling and the
# fillers gone). The first run downloads the model, about 400 MB.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --product Vesper >/dev/null
CLIP="$(mktemp -d)/check.aiff"
say -v Daniel -o "$CLIP" "So, um, I realized that my favorite color is gray. Can you send the report by Tuesday?"
TEXT="$(.build/debug/Vesper --transcribe "$CLIP" 2>/dev/null)"
echo "Heard: $TEXT"

for word in realised favourite colour grey report Tuesday; do
  if [[ "$TEXT" != *"$word"* ]]; then echo "NOT OK: missing \"$word\""; exit 1; fi
done
if [[ "$TEXT" == *" um"* ]]; then echo "NOT OK: \"um\" was kept"; exit 1; fi

# Whisper mode's Automatic (SPEC.md 3.4): the Mac's whispering voice is a whisper, Daniel isn't.
WHISPER="$(dirname "$CLIP")/whisper.aiff"
say -v Whisper -o "$WHISPER" "Could you pick up some milk and bread on the way home tonight?"
if [[ "$(.build/debug/Vesper --whispering "$WHISPER" | tail -1)" != Whispering* ]]; then echo "NOT OK: a whisper wasn't heard as one"; exit 1; fi
if [[ "$(.build/debug/Vesper --whispering "$CLIP" | tail -1)" != Not\ whispering* ]]; then echo "NOT OK: a voice was heard as a whisper"; exit 1; fi
echo "OK"
