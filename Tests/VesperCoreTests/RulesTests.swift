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

    /// The repository is public: no device ids, personal email or family, and notes say what
    /// was decided, not who asked (private notes go in the uncommitted CLAUDE.local.md).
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
        ]
        let folders = [("Sources", ".swift"), ("Tests", ".swift"), ("iPhone/App", ".swift"), ("iPhone/Keyboard", ".swift"),
                       ("iPhone/Shared", ".swift"), ("iPhone/Activity", ".swift"), ("iPhone/Island", ".swift"), ("iPhone/Screenshots", ".swift"), ("iPhone/Config", ".plist"), ("docs", ".md"), ("archive", ".md"),
                       ("scripts", ".sh"), ("scripts", ".zsh"), (".github", ".yml")]
        let files = folders.flatMap { Self.files(in: $0.0, ending: $0.1) }
            + ["CLAUDE.md", "SPEC.md", "TODO.md", "FUTURE_TEST.md", "README.md", "PRIVACY.md", "CHANGELOG.md",
               "CONTRIBUTING.md", "SECURITY.md", "Package.swift", "Resources/Info.plist"].map { Self.root.appending(path: $0) }
        for file in files {
            let text = Self.read(file)
            for pattern in personal {
                #expect(text.firstMatch(of: pattern) == nil, "\(file.lastPathComponent) has something personal in it")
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
}
