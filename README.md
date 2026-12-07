<p align="center"><img src="Resources/Logo/vesper.svg" width="112" alt="Vesper's logo: starlings at dusk"></p>

<h1 align="center">Vesper</h1>

<p align="center"><b>Free, private dictation for your Mac.</b><br>Double-tap Fn, speak, double-tap Fn again, and your words appear wherever you're typing, in any app.</p>

<p align="center"><a href="https://github.com/JudeLewis/vesper/releases/latest/download/Vesper.dmg"><img src="https://img.shields.io/github/v/release/JudeLewis/vesper?style=for-the-badge&logo=apple&label=Download%20for%20Mac&color=2f5fd0" alt="Download Vesper for Mac"></a></p>
<p align="center">Apple silicon Mac, macOS 15 or later. Free and open source (MIT).</p>

<p align="center"><img src="docs/demo.gif" width="720" alt="Vesper in Notes: double-tap Fn, speak, double-tap Fn again, and the sentence appears: Can we change the meeting to 3:30 pm, please? I'll bring the budget, it's about £150."></p>

A free, open-source alternative to Wispr Flow. Speech turns into text on your Mac itself, with NVIDIA's Parakeet speech model running on the Neural Engine: your voice never leaves the Mac, there's no account, and there's nothing to pay.

## Why I made it

I'm Jude. Apple's dictation kept missing what I said, and I wanted something as good as Wispr Flow that was free and stayed on my Mac. So I built Vesper, with help from Claude Code. I use it all day, test every change by dictating into real apps, and I'm sharing it in case it's useful to you too.

## What it does

- **Works in any app.** Double-tap Fn to start and again to stop, or hold Fn while you talk. The text goes where the cursor is.
- **Tidied as you'd type it.** Punctuation and capitals, "um" and "er" taken out, numbers as digits ("£250", "3:30"). With Apple Intelligence on, an on-device AI tidy-up fixes the rest, and "Monday, no wait, I mean Tuesday" becomes "Tuesday".
- **UK or US English**, from your Mac's region to start with.
- **Your words, spelt right.** A word list for names and jargon, and snippets: say "my email" and get your address.
- **Spoken commands.** "New line", "new paragraph", "question mark", and numbered lists from "one, ... two, ... three, ...".
- **Command Mode.** Select some text, hold Fn and Control, and say "make this friendlier".
- **A style for each app**, such as casual in Messages.
- **Type as I speak**, if you'd rather watch the words appear as you talk.
- **iPhone too**: an app and a keyboard, which you build yourself (below).

## Download

1. Download [**Vesper.dmg**](https://github.com/JudeLewis/vesper/releases/latest/download/Vesper.dmg) (the [latest release](https://github.com/JudeLewis/vesper/releases/latest)).
2. Open it and drag **Vesper** into **Applications**, then open Vesper from Applications.
3. Allow the **microphone** and **Accessibility** when asked (Accessibility lets Vesper see the Fn key and paste).
4. In **System Settings > Keyboard**, set **"Press 🌐 key to"** to **Do Nothing**. Until then, Vesper's menu (the wave icon in the menu bar) shows a ⚠️ line that opens the setting for you.
5. The speech model downloads once (about 600 MB); Vesper's menu shows how far it has got. Then double-tap Fn and talk.

Needs a Mac with Apple silicon (M1 or later) and macOS 15 or later. The AI tidy-up and Command Mode need macOS 26 or later with Apple Intelligence on; without it, dictation still works with Vesper's own rules. To update, download the new version the same way: your settings and word list are kept.

## Privacy

- Audio stays in memory and is never sent anywhere.
- The internet is used only to download the speech model, once.
- The AI tidy-up uses Apple's on-device model, not a cloud service.
- Vesper's log holds timings and what it did ("Wrote 84 characters"), never your words.

The full privacy policy is in [PRIVACY.md](PRIVACY.md).

## Building it yourself

Needs Xcode 26 (Swift 6.2).

```sh
git clone https://github.com/JudeLewis/vesper.git
cd vesper
git config core.hooksPath .githooks   # checks the build and tests before each commit
swift build && swift test
./scripts/install.sh                  # builds Vesper.app, signs it, puts it in Applications
```

`install.sh` signs with your Developer ID certificate if you have one, or else your Apple Development certificate. Without either it signs ad hoc (without the hardened runtime, which needs a certificate), and macOS asks for the microphone and Accessibility again after each build.

**iPhone:** open `iPhone/Vesper.xcodeproj` in Xcode, choose your own team for both targets, and change the bundle ids and the App Group (`group.com.judelewis.murmur`, in `iPhone/Config/*.entitlements` and `iPhone/Shared/Shared.swift`) to your own. Then put your iPhone's id in `scripts/phone-target` (`xcrun devicectl list devices` shows it) and run `./scripts/install-phone.sh`. For another iPhone, run `./scripts/install-phone.sh <its id>`: the first time, tap Trust on that phone and turn on Developer Mode (Settings, Privacy & Security).

The app was first called Murmur, and a few hidden ids still use that name (the bundle ids and the iPhone's App Group). [SPEC.md](SPEC.md) says what Vesper does, screen by screen, and [docs/architecture.md](docs/architecture.md) says how it works and why.

### Making a release

Once, on the Mac that builds releases:

1. In Xcode, **Settings > Accounts > Manage Certificates**, add a **Developer ID Application** certificate (needs a paid Apple Developer account, and only its Account Holder can make one). If Xcode refuses, make it at [developer.apple.com](https://developer.apple.com/account/resources/certificates/add) instead, with a request from Keychain Access (**Certificate Assistant > Request a Certificate From a Certificate Authority**, saved to disk), and double-click the certificate it gives you.
2. Make an app-specific password at [account.apple.com](https://account.apple.com) (Sign-In and Security), then run `xcrun notarytool store-credentials vesper-notary --apple-id <your Apple ID> --team-id <your team id>` and paste the password when asked.
3. Make the update key that signs automatic updates (Sparkle's): after `swift build`, run `.build/artifacts/sparkle/Sparkle/bin/generate_keys`. It keeps the key in your keychain and prints a public key: put that in `Resources/Info.plist` as `SUPublicEDKey`. Back the key up somewhere safe with `generate_keys -x <file>`: without it, copies already out there can't be updated.

Then raise `CFBundleShortVersionString` in `Resources/Info.plist`, move "Unreleased" in `CHANGELOG.md` under the new version, commit, and run `./scripts/release.sh`. It builds Vesper, signs it, has Apple check it (notarisation), and puts the disk image on GitHub as a release, with the `appcast.xml` that copies of Vesper check for updates. `./scripts/release.sh --check` makes the disk image without sending it anywhere.

## Problems and ideas

Please [open an issue](https://github.com/JudeLewis/vesper/issues/new/choose), or see [CONTRIBUTING.md](CONTRIBUTING.md) to help. Security problems: [SECURITY.md](SECURITY.md). Vesper is made by one person and shared as is, so fixes and replies aren't promised, but every report is read.

## Thanks

- [FluidAudio](https://github.com/FluidInference/FluidAudio) by FluidInference (Apache 2.0), which runs the speech models on the Neural Engine.
- The speech models, downloaded from Hugging Face on first use: [Parakeet Ultra](https://huggingface.co/moondream/parakeet-ultra) by Moondream and [Bark 3.0](https://huggingface.co/ConwayResearch/Underdog-Bark-3.0) by Conway Research, both built on NVIDIA's Parakeet. See each model's page for its licence (CC BY 4.0 at the time of writing).
- The iPhone keyboard's word list, from [SCOWL](http://wordlist.aspell.net) by Kevin Atkinson, [Tatoeba](https://tatoeba.org) and Google Books ([credits](iPhone/Keyboard/words-licence.txt)).
- Apple Intelligence (the Foundation Models framework) for the AI tidy-up and Command Mode.
- Ideas from Wispr Flow, VoiceInk, FluidVoice and Handy (putting the clipboard back only once the app has taken the text).

## Licence

[MIT](LICENSE). Use it, change it, share it; keep the copyright notice.
