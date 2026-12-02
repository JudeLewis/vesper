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
                       ("iPhone/Shared", ".swift"), ("iPhone/Screenshots", ".swift"), ("iPhone/Config", ".plist"), ("docs", ".md"), ("archive", ".md"),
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
}
