import Foundation
import Testing

/// Project rules a compiler can't check, read straight from the files.
@Suite("Project rules")
struct RulesTests {
    /// The project folder, found from this file's own path.
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // VesperCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()

    private static func files(in folder: String, ending: String) -> [URL] {
        let start = root.appending(path: folder)
        let found = FileManager.default.enumerator(at: start, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? []
        return found.filter { $0.lastPathComponent.hasSuffix(ending) }
    }

    private static func read(_ url: URL) -> String {
        (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    @Test func everySuiteNamesASectionThatIsInTheSpec() throws {
        let spec = Self.read(Self.root.appending(path: "SPEC.md"))
        let headings = Set(spec.split(separator: "\n").compactMap { line -> String? in
            guard line.hasPrefix("### ") else { return nil }
            return line.dropFirst(4).split(separator: " ").first.map(String.init)
        })
        #expect(!headings.isEmpty, "SPEC.md has no ### section headings")

        let suite = try Regex(#"@Suite\("(\d+\.\d+)"#)
        for file in Self.files(in: "Tests", ending: ".swift") {
            for match in Self.read(file).matches(of: suite) {
                let section = String(match.output[1].substring ?? "")
                #expect(headings.contains(section), "\(file.lastPathComponent) names section \(section), which isn't in SPEC.md")
            }
        }
    }

    @Test func noEmDashesAnywhere() {
        let emDash = "\u{2014}"
        let files = Self.files(in: "Sources", ending: ".swift")
            + Self.files(in: "Tests", ending: ".swift")
            + Self.files(in: "iPhone/App", ending: ".swift")
            + Self.files(in: "iPhone/Keyboard", ending: ".swift")
            + Self.files(in: "iPhone/Shared", ending: ".swift")
            + Self.files(in: "iPhone/Activity", ending: ".swift")
            + Self.files(in: "iPhone/Island", ending: ".swift")
            + Self.files(in: "iPhone/Screenshots", ending: ".swift")
            + Self.files(in: "docs", ending: ".md")
            + Self.files(in: "scripts", ending: ".sh")
            + Self.files(in: "scripts", ending: ".zsh")
            + ["CLAUDE.md", "SPEC.md", "TODO.md", "FUTURE_TEST.md", "README.md"].map { Self.root.appending(path: $0) }
        for file in files {
            #expect(!Self.read(file).contains(emDash), "\(file.lastPathComponent) has an em dash")
        }
    }

    /// Every file git keeps, from `git ls-files`, or nil where git can't be asked.
    private static func trackedFiles() -> [URL]? {
        let git = Process()
        git.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        git.arguments = ["git", "-C", root.path, "ls-files", "-z"]
        let out = Pipe()
        git.standardOutput = out
        git.standardError = FileHandle.nullDevice
        guard (try? git.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        git.waitUntilExit()
        guard git.terminationStatus == 0 else { return nil }
        let names = String(decoding: data, as: UTF8.self).split(separator: "\0").map(String.init)
        return names.isEmpty ? nil : names.map { root.appending(path: $0) }
    }

    /// The repository is public: no device ids, personal email or family, no addresses of the
    /// machines it's built on or keys, and notes say what was decided, not who asked (private
    /// notes go in the uncommitted CLAUDE.local.md). Every file git keeps is read, except
    /// pictures and sounds, and the keyboard's word lists of ordinary words.
    /// The patterns are split up so this file doesn't match itself.
    @Test func nothingPersonalInThePublicFiles() throws {
        let personal = [
            try Regex("[0-9A-F]{8}-[0-9A-F]{16}"),  // an iPhone's id (UDID)
            try Regex("lewis" + "jude"),
            try Regex(#"\b[Dd]a"# + #"d\b"#),
            try Regex("family" + " member"),
            try Regex("Jude" + "['’]s"),
            try Regex("Jude (" + "asked|chose|found|picked|wanted|said|tries|tried|agreed|liked)"),
            try Regex("not a " + "coder"),
            // Where the build Macs are: Tailscale names and addresses, home networks, home folders.
            try Regex(#"\.ts"# + #"\.net\b"#),
            try Regex(#"\btail"# + #"[0-9a-f]{4,6}\b"#),
            try Regex(#"\b10"# + #"0\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\.[0-9]{1,3}\.[0-9]{1,3}\b"#),
            try Regex("fd7a" + ":115c:a1e0").ignoresCase(),
            try Regex(#"\b10"# + #"\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\b"#),
            try Regex(#"\b172\."# + #"(1[6-9]|2[0-9]|3[01])\.[0-9]{1,3}\.[0-9]{1,3}\b"#),
            try Regex(#"\b192\."# + #"168\.[0-9]{1,3}\.[0-9]{1,3}\b"#),
            try Regex("/Users" + "/[A-Za-z]").ignoresCase(),
            // Keys: the update key, Apple's sign-in key and the like.
            try Regex("BEGIN [A-Z ]*" + "PRIVATE KEY"),
            try Regex("Auth" + "Key_[A-Z0-9]{10}"),
            // A key written out on its own (an update key is 32 or 64 bytes, or 96 in older Sparkle).
            try Regex(#"(^|[^A-Za-z0-9+/])([A-Za-z0-9+/]{43}=|[A-Za-z0-9+/]{86}==|[A-Za-z0-9+/]{128})"# + #"($|[^A-Za-z0-9+/=])"#),
        ]
        // The one key that is meant to be public: what updates are checked against.
        let publicKey = "JsCtcpbCaRqinN/6vF6PKsK2ZhDseTZmodCzkazRtGA="
        // The private addresses of the build Macs and the iPhone, where this copy has them.
        let privateValues = ["scripts/install-target", "scripts/phone-target"]
            .map { Self.read(Self.root.appending(path: $0)).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count >= 6 }

        let folders = [("Sources", ".swift"), ("Tests", ".swift"), ("iPhone/App", ".swift"), ("iPhone/Keyboard", ".swift"),
                       ("iPhone/Shared", ".swift"), ("iPhone/Activity", ".swift"), ("iPhone/Island", ".swift"), ("iPhone/Screenshots", ".swift"), ("iPhone/Config", ".plist"), ("docs", ".md"), ("archive", ".md"),
                       ("scripts", ".sh"), ("scripts", ".zsh"), ("scripts", ".py"), (".github", ".yml"), (".githooks", "pre-commit"),
                       ("Resources", ".plist"), ("Resources", ".entitlements"), ("iPhone/Vesper.xcodeproj", ".pbxproj"),
                       ("iPhone/Vesper.xcodeproj/xcshareddata", ".xcscheme")]
        let fallback = folders.flatMap { Self.files(in: $0.0, ending: $0.1) }
            + ["CLAUDE.md", "SPEC.md", "TODO.md", "FUTURE_TEST.md", "README.md", "PRIVACY.md", "CHANGELOG.md",
               "CONTRIBUTING.md", "SECURITY.md", "BRAND_GUIDE.md", ".env.local.example", "Package.swift"].map { Self.root.appending(path: $0) }
        let notText: Set<String> = ["png", "gif", "jpg", "icns", "wav", "caf", "mp4", "mov", "pdf", "dmg", "zip"]
        let files = (Self.trackedFiles() ?? fallback).filter {
            !notText.contains($0.pathExtension.lowercased()) && $0.pathExtension != "txt"
        }
        #expect(files.count > 50, "Too few files to check: \(files.count)")
        for file in files {
            let text = Self.read(file).replacingOccurrences(of: publicKey, with: "")
            for pattern in personal {
                #expect(text.firstMatch(of: pattern) == nil, "\(file.lastPathComponent) has something personal in it")
            }
            for value in privateValues {
                #expect(!text.contains(value), "\(file.lastPathComponent) has a private address in it")
            }
        }
    }

    /// Listening in the keyboard (SPEC.md 9.8) is a test. Apple could refuse an app that has it, so
    /// none of it may be in the build that goes to the App Store.
    @Test func theKeyboardOnlyListensInTheTestBuild() throws {
        // An Xcode project is a property list. Only the test targets may turn it on.
        let data = try Data(contentsOf: Self.root.appending(path: "iPhone/Vesper.xcodeproj/project.pbxproj"))
        let project = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let objects = try #require(project["objects"] as? [String: [String: Any]])
        let targets = objects.values.filter { $0["isa"] as? String == "PBXNativeTarget" }
        #expect(targets.count >= 4)
        for target in targets {
            let name = try #require(target["name"] as? String)
            let list = objects[target["buildConfigurationList"] as? String ?? ""]
            let ids = try #require(list?["buildConfigurations"] as? [String])
            for id in ids {
                let settings = "\(try #require(objects[id]?["buildSettings"]))"
                #expect(settings.contains("KEYBOARD_MIC") == name.hasSuffix("Test"), "\(name)")
                if name == "VesperKeyboard" {
                    #expect(!settings.contains("NSMicrophoneUsageDescription"), "the ordinary keyboard asks for the microphone")
                }
            }
        }
        let projectSettings = objects.values.filter { $0["isa"] as? String == "PBXProject" }
            .compactMap { objects[$0["buildConfigurationList"] as? String ?? ""]?["buildConfigurations"] as? [String] }.joined()
        #expect(!projectSettings.contains { "\(objects[$0] ?? [:])".contains("KEYBOARD_MIC") })

        let ear = Self.read(Self.root.appending(path: "iPhone/Keyboard/KeyboardEar.swift")).trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(ear.hasPrefix("#if KEYBOARD_MIC") && ear.hasSuffix("#endif"))
        for script in ["scripts/release-phone.sh", "scripts/app-store-pictures.sh"] {
            #expect(!Self.read(Self.root.appending(path: script)).contains("VesperPhoneTest"), "\(script)")
        }
        #expect(Self.read(Self.root.appending(path: "scripts/release-phone.sh")).contains("-scheme VesperPhone -configuration Release"))
    }

    @Test func everyDictationSaysItsLanguage() {
        // Its languages have a default, for the tests, so the compiler can't check them. Without them a
        // dictation in another language gets English rules: "color" becomes "colour" in Spanish (SPEC.md 4.14).
        for url in ["Sources/Vesper", "iPhone/App", "iPhone/Keyboard"].flatMap({ Self.files(in: $0, ending: ".swift") }) {
            var rest = Self.read(url)[...]
            while let start = rest.range(of: "Tidy.dictation(") {
                // The call, to its closing bracket.
                var depth = 1
                var end = start.upperBound
                while end < rest.endIndex, depth > 0 {
                    if rest[end] == "(" { depth += 1 } else if rest[end] == ")" { depth -= 1 }
                    end = rest.index(after: end)
                }
                let call = rest[start.lowerBound..<end]
                // The languages ticked, or English named outright where only English can be.
                #expect(call.contains("languages:") || call.contains("language: .english"), "\(url.lastPathComponent): \(call.prefix(80))")
                rest = rest[end...]
            }
        }
    }

    @Test func theKeysTakeTouchesBetweenThem() {
        // With a clear background, iOS passed by taps that landed between two keys, so they typed
        // nothing: a third of the keyboard, and many letters when typing fast (17 Dec 2026).
        let keys = Self.read(Self.root.appending(path: "iPhone/Keyboard/KeyTouchArea.swift"))
        #expect(!keys.contains("backgroundColor = .clear"))
        #expect(keys.contains("backgroundColor = UIColor(white: 0.5, alpha: 0.012)"))
    }
}
