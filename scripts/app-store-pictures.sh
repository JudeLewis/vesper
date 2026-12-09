#!/bin/zsh
# Makes the iPhone app's App Store pictures in the simulator (docs/app-store.md, Screenshots):
# 6.9 inch, 1320 x 2868, into build/app-store-pictures. Fills the app with sample dictations,
# runs iPhone/Screenshots one test at a time, and answers for the app while the keyboard
# dictates into Messages, so no microphone or speech model is needed for those.
#
#   ./scripts/app-store-pictures.sh              on an iPhone 17 Pro Max simulator
#   PICTURES_DEVICE="iPhone 18 Pro Max" ./scripts/app-store-pictures.sh
#
# The app's own screens wait for the real speech model, which the first time in a new
# simulator takes some minutes to get ready.
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICE="${PICTURES_DEVICE:-iPhone 17 Pro Max}"
SIM="$(xcrun simctl list devices available -j | python3 -I -c '
import json, sys
name = sys.argv[1]
found = [d for ds in json.load(sys.stdin)["devices"].values() for d in ds if d["name"] == name]
booted = [d for d in found if d["state"] == "Booted"]
print((booted or found or [{"udid": ""}])[0]["udid"])' "$DEVICE")"
[[ -n "$SIM" ]] || { echo "No $DEVICE simulator. Make one in Xcode (Window, Devices and Simulators)."; exit 1; }
xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" -b >/dev/null

# Into a new folder, which replaces the last set only once every picture is taken.
FINAL="$PWD/build/app-store-pictures"
OUT="$FINAL.new"
DERIVED="$PWD/build/pictures-DerivedData"
rm -rf "$OUT" && mkdir -p "$OUT"

# However the script ends: the simulator's real status bar back, and the stand-in app stopped.
APP_PART=""
cleanup() {
  [[ -n "$APP_PART" ]] && kill "$APP_PART" 2>/dev/null
  xcrun simctl status_bar "$SIM" clear 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
xcrun simctl status_bar "$SIM" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState discharging --batteryLevel 100

echo "Building…"
xcodebuild build-for-testing -project iPhone/Vesper.xcodeproj -scheme VesperScreenshots \
  -destination "id=$SIM" -derivedDataPath "$DERIVED" -quiet
# Each install in the simulator leaves the last one's prepared speech model behind, over 1 GB.
OLD="$(xcrun simctl get_app_container "$SIM" com.judelewis.murmur.iphone data 2>/dev/null || true)"
[[ -n "$OLD" ]] && rm -rf "$OLD/Library/Caches/com.judelewis.murmur.iphone/com.apple.e5rt.e5bundlecache"
xcrun simctl install "$SIM" "$DERIVED/Build/Products/Debug-iphonesimulator/VesperPhone.app"

picture_test() {
  echo "Taking pictures: $1…"
  TEST_RUNNER_SHOTS="$OUT" xcodebuild test-without-building -project iPhone/Vesper.xcodeproj \
    -scheme VesperScreenshots -destination "id=$SIM" -derivedDataPath "$DERIVED" \
    -only-testing:"VesperScreenshots/ScreenshotTests/$1" -quiet
}

picture_test test1TurnOnTheKeyboard

# A made-up contact for the Messages pictures, added once.
CONTACTS="$HOME/Library/Developer/CoreSimulator/Devices/$SIM/data/Library/AddressBook/AddressBook.sqlitedb"
SAMS="$(sqlite3 "file:$CONTACTS?mode=ro" "select count(*) from ABPerson where First = 'Sam' and Last = 'Taylor'" 2>/dev/null || true)"
if [[ "${SAMS:-0}" == 0 ]]; then
  CARD="$(mktemp -d)/sam.vcf"
  printf 'BEGIN:VCARD\r\nVERSION:3.0\r\nN:Taylor;Sam;;;\r\nFN:Sam Taylor\r\nTEL;TYPE=CELL:+1 888 555 1212\r\nEND:VCARD\r\n' > "$CARD"
  xcrun simctl addmedia "$SIM" "$CARD"
fi

# Sample dictations, statistics, word list and snippets, made up for the pictures.
APP=com.judelewis.murmur.iphone
xcrun simctl terminate "$SIM" "$APP" 2>/dev/null || true
GROUP="$(xcrun simctl get_app_container "$SIM" "$APP" groups | awk -F'\t' '$1 == "group.com.judelewis.murmur" {print $2}')"
[[ -d "$GROUP" ]] || { echo "Couldn't find the app's shared folder in the simulator."; exit 1; }
mkdir -p "$GROUP/Library/Murmur"
# The keyboard has opened with Full Access, as test1 sets up, so Home doesn't show
# "Finish setting up" (SPEC.md 9.5). Dates are saved as seconds since 2001.
echo "$(($(date +%s) - 978307200))" > "$GROUP/Library/Murmur/opened.json"
echo "{\"words\":12480,\"timedWords\":12480,\"timedSeconds\":5160,\"lastDay\":$(($(date +%s) / 86400)),\"daysInARow\":12}" > "$GROUP/Library/Murmur/stats.json"
xcrun simctl spawn "$SIM" defaults write "$APP" recent -array \
  "Running ten minutes late, save me a seat." \
  "Can we move Thursday's call to 3pm? The morning's packed." \
  "Remember to pick up milk, bread and something for the barbecue." \
  "Thanks so much for yesterday, it was lovely to catch up."
xcrun simctl spawn "$SIM" defaults write "$APP" words -string "$(printf '%s\n' 'Aoife' 'Ottolenghi' 'mac book -> MacBook' 'pay slip -> payslip')"
xcrun simctl spawn "$SIM" defaults write "$APP" snippets -data "$(printf '%s' \
  '[{"id":"5C6A3C1E-2B7D-4F0A-9E51-6D2B8A1C4F01","trigger":"my email","text":"sam@example.com"},{"id":"5C6A3C1E-2B7D-4F0A-9E51-6D2B8A1C4F02","trigger":"sign off","text":"Best wishes,\nSam"}]' \
  | xxd -p | tr -d '\n')"

picture_test test2TheApp

# The keyboard reads the app's status from the shared folder and writes its requests there
# (Sources/VesperCore/LinkStore.swift). While the Messages pictures are taken, this answers
# them as the app would: listening on Talk, then the finished text on Finish. The status it
# writes is PhoneStatus; the "9.6 The phone's trace" tests check this shape still reads.
xcrun simctl terminate "$SIM" "$APP" 2>/dev/null || true
rm -f "$GROUP/Library/Murmur/request.json" "$GROUP/Library/Murmur/status.json"
python3 -I - "$GROUP/Library/Murmur" <<'PYEOF' &
import json, math, os, struct, sys, time
folder = sys.argv[1]
text = "Running about ten minutes late, sorry! Grab us a table by the window and I'll be there by 7:30."
status = {"session": True, "phase": "idle", "recording": 0, "ai": True}
last, finish_at, began = 0, None, 0
parent = os.getppid()
while os.getppid() == parent:  # stops if the script is gone
    try:
        with open(os.path.join(folder, "request.json")) as f:
            request = json.load(f)
    except (OSError, ValueError):
        request = None
    if request and request["id"] > last:
        last = request["id"]
        if request["kind"] == "start":
            status.update(phase="recording", recording=last)
            began = time.time()
        elif request["kind"] == "stop":
            status.update(phase="transcribing")
            finish_at = time.time() + 1
    if finish_at and time.time() > finish_at:
        status.update(phase="idle", result={"id": status["recording"], "text": text})
        finish_at = None
    now = time.time()
    status["heartbeat"] = now - 978307200  # seconds since 2001, as Swift's JSONEncoder writes dates
    # How loud each fiftieth of a second was, in decibels, as SoundTail (VoiceBars.swift) reads it.
    # Written in place, as the keyboard keeps the file open.
    if status["phase"] == "recording":
        count = int((now - began) * 50)
        moments = [-24 + 12 * math.sin(n * 0.43) * math.sin(n * 0.117) if n > 0 else -70 for n in range(count - 64, count)]
        with open(os.path.join(folder, "sound.dat"), "r+b" if os.path.exists(os.path.join(folder, "sound.dat")) else "wb") as f:
            f.write(struct.pack("<qq64f", last, count, *moments))
    said = " ".join(text.split()[: int((now - began) * 3)][-12:])
    status["heard"] = said or None if status["phase"] != "idle" else None
    temp = os.path.join(folder, "status.tmp")
    with open(temp, "w") as f:
        json.dump({k: v for k, v in status.items() if v is not None}, f)
    os.replace(temp, os.path.join(folder, "status.json"))
    time.sleep(0.05 if status["phase"] == "recording" else 0.25)
PYEOF
APP_PART=$!

picture_test test3TheKeyboard

rm -rf "$FINAL" && mv "$OUT" "$FINAL"
echo "Done: $(ls "$FINAL" | wc -l | tr -d ' ') pictures in build/app-store-pictures"
ls "$FINAL"
