# Contributing to Vesper

Thanks for helping. Bug reports, ideas and pull requests are all welcome.

## Reporting a problem

Use the [issue form](https://github.com/JudeLewis/vesper/issues/new/choose). Say what you did, what happened, what you expected, and your Mac and macOS version (or iPhone and iOS version). Please never paste dictations that contain anything private.

## Before a pull request

For anything bigger than a small fix, open an issue first, so we can agree on the behaviour before you spend time on it. [SPEC.md](SPEC.md) is the reference for how Vesper should behave, screen by screen.

## Building and testing

Needs a Mac with Apple silicon and Xcode 26 (Swift 6.2).

```sh
git clone https://github.com/JudeLewis/vesper.git
cd vesper
git config core.hooksPath .githooks   # runs the build and tests before each commit
swift build && swift test
./scripts/install.sh                  # builds Vesper.app, signs it and puts it in Applications
```

- `./scripts/check-speech.sh` checks the speech model end to end, and `./scripts/check-tidy.sh` checks the AI tidy-up (needs Apple Intelligence).
- `.build/debug/Vesper --transcribe file.wav` and `--tidy "some text"` try the text rules without dictating.
- [docs/architecture.md](docs/architecture.md) explains how a dictation works and why the code is laid out as it is.

## How the code is organised

- `Sources/VesperCore`: the rules (text tidying, double tap timing, keyboard logic) as plain, tested Swift, with no AppKit or audio.
- `Sources/VesperSpeech`: the speech model, the microphone's sound and Apple's on-device AI, shared by Mac and iPhone.
- `Sources/Vesper`: the Mac app, which connects the rules to AppKit.
- `iPhone/`: the iPhone app and keyboard.

Logic belongs in VesperCore, with tests. If something is hard to test, it's probably in the wrong place.

## House style

- Every change to behaviour updates [SPEC.md](SPEC.md) and adds or changes tests. Test suites are named after the SPEC section they cover, such as "2.1 Double tap Fn".
- British English in everything Vesper shows (the app can write US English for you, but its own wording is British). Plain words that make sense to someone who doesn't code.
- No em dashes, in text or code comments. A test checks.
- The pre-commit hook must pass: never commit over a failing build or test.

By contributing, you agree that your work is released under the [MIT licence](LICENSE).
