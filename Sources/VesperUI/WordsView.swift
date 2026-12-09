import VesperCore
import SwiftUI
#if os(macOS)
import AppKit
#endif

#if os(macOS)
/// The Mac's dictionary window (SPEC.md 4.2 and 4.5): a word added in one line, newest first, under
/// a sunset. The iPhone has its own page for them, with the same forms for changing one.
public struct WordsView: View {
    @Bindable var model: WordsModel
    /// Words Vesper learnt from corrections lately, which can be undone here.
    @State private var learnt: [WordEntry]
    let forget: (WordEntry) -> Void
    @State private var tab = Tab.words
    @State private var search = ""
    @State private var written = ""
    @State private var heard = ""
    @State private var trigger = ""
    @State private var saved = ""
    @State private var note: Note?
    @State private var hovered: UUID?
    @State private var editingWord: WordRow?
    @State private var editingSnippet: Snippet?
    @State private var fixing = false
    @FocusState private var focus: Box?

    enum Tab: String, CaseIterable {
        case words = "Words"
        case snippets = "Snippets"
    }

    enum Box: Hashable { case written, heard, trigger, saved }

    /// What the line under the boxes says after Add.
    struct Note: Equatable {
        let text: String
        let isGood: Bool
    }

    public init(model: WordsModel, learnt: [WordEntry] = [], forget: @escaping (WordEntry) -> Void = { _ in }) {
        self.model = model
        _learnt = State(initialValue: learnt)
        self.forget = forget
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            switch tab {
            case .words: wordsPage
            case .snippets: snippetsPage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
        .wordForms(model, word: $editingWord, snippet: $editingSnippet, fixing: $fixing)
        .onChange(of: tab) {
            search = ""
            note = nil
            focus = tab == .words ? .written : .trigger
        }
        .onAppear { focus = .written }
    }

    // MARK: The sunset at the top

    private var header: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(tab == .words ? "Your dictionary" : "Your snippets")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                Text(tab == .words
                     ? "Vesper writes these exactly as you type them. \(Self.count(model.rows.count, "word"))."
                     : "Say the phrase and Vesper writes the saved text. \(Self.count(model.snippets.count, "snippet")).")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.82))
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            Picker("Show", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .environment(\.colorScheme, .dark)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .background { Self.sunset.ignoresSafeArea(edges: .top) }
    }

    static func count(_ number: Int, _ thing: String) -> String { "\(number) \(thing)\(number == 1 ? "" : "s")" }

    // MARK: Words

    private var wordsPage: some View {
        let entry = WordEntry.fromForm(written: written, heard: heard)
        let canAdd = entry != nil && !written.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            addRow(
                first: box("Word or name", text: $written, at: .written, submit: addWord),
                second: box("Sounds like (optional)", text: $heard, at: .heard, symbol: "ear", submit: addWord),
                canAdd: canAdd, add: addWord,
                hint: "Type a word and press Return. The second box is optional: what Vesper hears when it gets it wrong.")
            listTop(count: model.rows.count, things: "words") {
                Button { fixing = true } label: { Label("Fix a word from a recent dictation", systemImage: "wand.and.stars") }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Self.accent)
            }
            let rows = model.rows.reversed().filter { matches($0.written, $0.heard) }
            listing(empty: rows.isEmpty ? (search.isEmpty ? "Nothing here yet. Add the names Vesper should always get right." : "Nothing found.") : nil) {
                ForEach(rows) { row in wordLine(row) }
            }
        }
        .onChange(of: written) { _, new in if !new.isEmpty { note = nil } }
        .onChange(of: heard) { _, new in if !new.isEmpty { note = nil } }
    }

    private func addWord() {
        guard !written.trimmingCharacters(in: .whitespaces).isEmpty, let entry = WordEntry.fromForm(written: written, heard: heard) else { return }
        if model.add(entry) {
            written = ""
            heard = ""
            search = ""
            note = Note(text: "Added \u{201C}\(entry.written)\u{201D}.", isGood: true)
        } else {
            note = Note(text: "\u{201C}\(entry.written)\u{201D} is in your dictionary already.", isGood: false)
        }
        focus = .written
    }

    private func wordLine(_ row: WordRow) -> some View {
        let title = row.written.isEmpty ? "Remove \u{201C}\(row.heard)\u{201D}" : row.written
        let wasLearnt = row.entry.map(learnt.contains) ?? false
        return line(id: row.id, title: title,
                    detail: row.heard.isEmpty || row.written.isEmpty ? nil : "when it hears \u{201C}\(row.heard)\u{201D}",
                    symbol: "ear", open: { editingWord = row }, delete: { model.delete(row) }) {
            if wasLearnt, let entry = row.entry {
                Text("Learnt from a correction")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .foregroundStyle(Self.accent)
                    .background(Self.accent.opacity(0.14), in: .capsule)
                Button("Undo") {
                    learnt.removeAll { $0 == entry }
                    forget(entry)
                }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Self.accent)
                    .accessibilityLabel("Undo learning \(entry.written)")
            }
        }
    }

    // MARK: Snippets

    private var snippetsPage: some View {
        let canAdd = !trigger.trimmingCharacters(in: .whitespaces).isEmpty && !saved.isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            addRow(
                first: box("When you say", text: $trigger, at: .trigger, submit: addSnippet),
                second: box("Write", text: $saved, at: .saved, submit: addSnippet),
                canAdd: canAdd, add: addSnippet,
                hint: "Say the phrase and Vesper writes the saved text instead. For longer text, click a snippet to change it.")
            listTop(count: model.snippets.count, things: "snippets") { EmptyView() }
            let found = model.snippets.reversed().filter { matches($0.trigger, $0.text) }
            listing(empty: found.isEmpty ? (search.isEmpty ? "No snippets yet. Try one for \u{201C}my email\u{201D}." : "Nothing found.") : nil) {
                ForEach(found) { item in
                    line(id: item.id, title: "\u{201C}\(item.trigger)\u{201D}", detail: item.text, symbol: nil,
                         open: { editingSnippet = item }, delete: { model.delete(item) }) { EmptyView() }
                }
            }
        }
        .onChange(of: trigger) { _, new in if !new.isEmpty { note = nil } }
        .onChange(of: saved) { _, new in if !new.isEmpty { note = nil } }
    }

    private func addSnippet() {
        let phrase = trigger.trimmingCharacters(in: .whitespaces)
        guard !phrase.isEmpty, !saved.isEmpty else { return }
        model.save(Snippet(trigger: phrase, text: saved))
        trigger = ""
        saved = ""
        search = ""
        note = Note(text: "Added \u{201C}\(phrase)\u{201D}.", isGood: true)
        focus = .trigger
    }

    // MARK: Parts

    private func addRow(first: some View, second: some View, canAdd: Bool, add: @escaping () -> Void, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                first.frame(maxWidth: .infinity)
                second.frame(maxWidth: .infinity)
                Button(action: add) {
                    Label("Add", systemImage: "plus")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Self.night)
                        .padding(.horizontal, 16)
                        .frame(height: 34)
                        .background(Self.coral, in: .rect(cornerRadius: 8))
                        .opacity(canAdd ? 1 : 0.45)
                }
                .buttonStyle(.plain)
                .disabled(!canAdd)
            }
            Text(note?.text ?? hint)
                .font(.caption)
                .fontWeight(note == nil ? .regular : .semibold)
                .foregroundStyle(note.map { $0.isGood ? Self.accent : Color.secondary } ?? .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private func box(_ name: String, text: Binding<String>, at place: Box, symbol: String? = nil, submit: @escaping () -> Void) -> some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).foregroundStyle(.secondary).accessibilityHidden(true) }
            TextField(name, text: text, prompt: Text(name))
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .focused($focus, equals: place)
                .onSubmit(submit)
        }
        .font(.body)
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(focus == place ? Self.glow : Color(nsColor: .separatorColor), lineWidth: focus == place ? 2 : 1)
        }
    }

    private func listTop(count: Int, things: String, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 12) {
            if count > 5 || !search.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Search", text: $search, prompt: Text("Search \(count) \(things)"))
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                }
                .font(.callout)
                .padding(.horizontal, 8)
                .frame(width: 190, height: 26)
                .background(Color.primary.opacity(0.06), in: .rect(cornerRadius: 7))
            } else {
                Text("Newest first").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    private func listing(empty: String?, @ViewBuilder rows: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                if let empty {
                    Text(empty).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(14)
                }
                rows()
            }
            .background(Color(nsColor: .controlBackgroundColor), in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(nsColor: .separatorColor).opacity(0.6)) }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }

    private func line(id: UUID, title: String, detail: String?, symbol: String?, open: @escaping () -> Void,
                      delete: @escaping () -> Void, @ViewBuilder extra: () -> some View) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                if let detail {
                    HStack(spacing: 4) {
                        if let symbol { Image(systemName: symbol).font(.caption).accessibilityHidden(true) }
                        Text(detail).lineLimit(2)
                    }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            extra()
            Button(action: delete) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .background(Color.primary.opacity(0.08), in: .circle)
            }
            .buttonStyle(.plain)
            .opacity(hovered == id ? 1 : 0)
            .allowsHitTesting(hovered == id)
            .accessibilityLabel("Delete \(title)")
            .help("Delete")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(hovered == id ? Color.primary.opacity(0.05) : .clear)
        .contentShape(.rect)
        .onTapGesture(perform: open)
        .onHover { inside in
            if inside { hovered = id } else if hovered == id { hovered = nil }
        }
        .contextMenu {
            Button("Change\u{2026}", action: open)
            Button("Delete", role: .destructive, action: delete)
        }
        .overlay(alignment: .top) { Divider().padding(.leading, 14) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Delete", delete)
    }

    private func matches(_ texts: String...) -> Bool { search.isEmpty || texts.contains { $0.localizedStandardContains(search) } }

    // MARK: Colours, as on the iPhone

    private static func colour(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let night = colour(0x1B2550)
    static let glow = colour(0xE9846B)
    static let coral = LinearGradient(colors: [colour(0xF6B197), glow], startPoint: .top, endPoint: .bottom)
    /// Links and good news: violet in the day, peach at night.
    static let accent = Color(nsColor: NSColor(name: nil) { look in
        look.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(red: 0xF2 / 255, green: 0xA4 / 255, blue: 0x8B / 255, alpha: 1)
            : NSColor(red: 0x4A / 255, green: 0x3C / 255, blue: 0x7A / 255, alpha: 1)
    })
    static let sunset = LinearGradient(
        stops: [
            .init(color: colour(0x141B42), location: 0),
            .init(color: colour(0x2C2C66), location: 0.34),
            .init(color: colour(0x5C427F), location: 0.64),
            .init(color: colour(0xA9607B), location: 1),
        ],
        startPoint: .top, endPoint: .bottom)
}
#endif

/// Adding or changing one word list entry.
struct WordForm: View {
    @State var row: WordRow
    let isNew: Bool
    let save: (WordRow) -> Void
    let delete: (WordRow) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        FormSheet(title: isNew ? "Add a word" : "Change a word", canSave: row.entry != nil, isNew: isNew,
                  save: { save(row) }, delete: { delete(row) }) {
            Section {
                TextField("Write it as", text: $row.written, prompt: Text("Siobhan"))
                    .plainTyping()
            } header: { Text("Write it as") }
            Section {
                TextField("Sounds like", text: $row.heard, prompt: Text("shiv on, optional"))
                    .plainTyping()
            } header: { Text("Sounds like") } footer: {
                Text("Optional: fill it in if Vesper keeps mishearing it. To stop a word being written, leave the top box empty and put the word here.")
            }
        }
    }
}

/// Adding or changing one snippet.
struct SnippetForm: View {
    @State var snippet: Snippet
    let isNew: Bool
    let save: (Snippet) -> Void
    let delete: (Snippet) -> Void

    var body: some View {
        FormSheet(title: isNew ? "Add a snippet" : "Change a snippet",
                  canSave: !snippet.trigger.trimmingCharacters(in: .whitespaces).isEmpty && !snippet.text.isEmpty,
                  isNew: isNew, save: { save(snippet) }, delete: { delete(snippet) }) {
            Section {
                TextField("When you say", text: $snippet.trigger, prompt: Text("my email"))
                    .plainTyping()
            } header: { Text("When you say") }
            Section {
                TextEditor(text: $snippet.text)
                    .frame(minHeight: 120)
                    .plainTyping()
            } header: { Text("Vesper writes") }
        }
    }
}

/// Pick a recent dictation, correct it, and add the words that changed.
struct FixFromRecent: View {
    let recent: [String]
    let add: ([WordEntry]) -> Void
    @State private var original: String?
    @State private var edited = ""
    @State private var suggestions: [WordEntry]?
    @State private var chosen: Set<Int> = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if let suggestions {
                    Section {
                        if suggestions.isEmpty { Text("Nothing changed yet. Correct a word or name first.") }
                        ForEach(Array(suggestions.enumerated()), id: \.offset) { index, entry in
                            Toggle(isOn: Binding(get: { chosen.contains(index) }, set: { on in
                                if on { chosen.insert(index) } else { chosen.remove(index) }
                            })) {
                                Text(entry.heard == entry.written ? "Always write \u{201C}\(entry.written)\u{201D}"
                                     : "\u{201C}\(entry.heard)\u{201D} becomes \u{201C}\(entry.written)\u{201D}")
                            }
                        }
                    } header: { Text("Add these") }
                } else if original != nil {
                    Section {
                        TextEditor(text: $edited).frame(minHeight: 140).plainTyping()
                    } header: { Text("Correct what Vesper got wrong") }
                } else {
                    Section {
                        if recent.isEmpty { Text("Nothing dictated yet.").foregroundStyle(.secondary) }
                        ForEach(Array(recent.prefix(20).enumerated()), id: \.offset) { _, text in
                            Button { original = text; edited = text } label: {
                                Text(text).lineLimit(3).foregroundStyle(.primary).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    } header: { Text("Pick a recent dictation") }
                }
            }
            .navigationTitle("Fix a word")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if let suggestions {
                        Button("Add") {
                            add(chosen.sorted().map { suggestions[$0] })
                            dismiss()
                        }
                        .disabled(chosen.isEmpty)
                    } else if let original {
                        Button("Next") {
                            let found = WordFix.suggest(original: original, edited: edited)
                            suggestions = found
                            chosen = Set(found.indices)
                        }
                    }
                }
            }
        }
        .sheetSize()
    }
}

/// A form in a sheet with Cancel, Save and (for an existing entry) Delete.
struct FormSheet<Content: View>: View {
    let title: String
    let canSave: Bool
    let isNew: Bool
    let save: () -> Void
    let delete: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                content
                if !isNew {
                    Section {
                        Button("Delete", role: .destructive) {
                            delete()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .sheetSize()
    }
}

extension View {
    /// The sheets for adding and changing words and snippets, and for a fix from a recent dictation.
    public func wordForms(_ model: WordsModel, word: Binding<WordRow?>, snippet: Binding<Snippet?>, fixing: Binding<Bool>) -> some View {
        sheet(item: word) { row in
            WordForm(row: row, isNew: !model.rows.contains { $0.id == row.id }, save: model.save, delete: model.delete)
        }
        .sheet(item: snippet) { snippet in
            SnippetForm(snippet: snippet, isNew: !model.snippets.contains { $0.id == snippet.id }, save: model.save, delete: model.delete)
        }
        .sheet(isPresented: fixing) {
            FixFromRecent(recent: model.recent(), add: model.add)
        }
    }

    /// Names and email addresses: no autocorrect or automatic capitals on iPhone.
    func plainTyping() -> some View {
        #if os(iOS)
        self.autocorrectionDisabled().textInputAutocapitalization(.never)
        #else
        self.autocorrectionDisabled()
        #endif
    }

    /// Mac sheets need a size; iPhone sheets fill the screen.
    func sheetSize() -> some View {
        #if os(macOS)
        self.frame(minWidth: 420, minHeight: 380)
        #else
        self
        #endif
    }
}
