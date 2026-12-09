import SwiftUI
import VesperCore
import VesperUI

/// The dictionary (SPEC.md 4.2) and snippets (4.5).
struct DictionaryView: View {
    let vesper: PhoneVesper
    let model: WordsModel
    @State private var list = Kind.words
    @State private var search = ""
    @State private var word: WordRow?
    @State private var snippet: Snippet?
    @State private var fixing = false

    private enum Kind: String, CaseIterable {
        case words = "Words"
        case snippets = "Snippets"
    }

    var body: some View {
        SkyPage(sky: 104) {
            Sunset()
        } header: {
            SkyTitle(title: "Dictionary") {
                Button { add() } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Dusk.night)
                        .frame(width: 46, height: 46)
                        .background(Dusk.coral, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(list == .words ? "Add a word" : "Add a snippet")
            }
        } content: {
            VStack(spacing: 14) {
                Picker("Show", selection: $list) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .controlSize(.large)
                if count > 5 || !search.isEmpty { searchBox }
                switch list {
                case .words: words
                case .snippets: snippets
                }
            }
            .padding(.top, 18)
        }
        .wordForms(model, word: $word, snippet: $snippet, fixing: $fixing)
        .onChange(of: list) { search = "" }
    }

    private func add() {
        switch list {
        case .words: word = WordRow()
        case .snippets: snippet = Snippet(trigger: "", text: "")
        }
    }

    private var count: Int { list == .words ? model.rows.count : model.snippets.count }

    private var searchBox: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Look.soft)
            TextField("Search", text: $search, prompt: Text("Search \(count) \(list.rawValue.lowercased())").foregroundStyle(Look.soft))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !search.isEmpty {
                Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Look.soft) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .background(Look.card, in: .capsule)
    }

    private func matches(_ texts: String...) -> Bool { search.isEmpty || texts.contains { $0.localizedStandardContains(search) } }

    // MARK: Words

    @ViewBuilder private var words: some View {
        let rows = model.rows.filter { matches($0.written, $0.heard) }.sorted { name($0).localizedStandardCompare(name($1)) == .orderedAscending }
        if rows.isEmpty {
            empty(search.isEmpty ? "Nothing here yet. Add the names Vesper should always get right." : "Nothing found.")
        } else {
            Card {
                ForEach(rows) { row in
                    line(title(row), row.heard.isEmpty || row.written.isEmpty ? nil : "when it hears \u{201C}\(row.heard)\u{201D}",
                         new: vesper.wasAddedToday(row.written)) { word = row }
                }
            }
        }
        Card {
            Button { fixing = true } label: {
                Label("Fix a word from a recent dictation", systemImage: "wand.and.stars").foregroundStyle(Look.on).row()
            }
            .buttonStyle(.plain)
        }
        foot("Vesper always spells these your way.")
    }

    private func name(_ row: WordRow) -> String { row.written.isEmpty ? row.heard : row.written }
    private func title(_ row: WordRow) -> String { row.written.isEmpty ? "Remove \u{201C}\(row.heard)\u{201D}" : row.written }

    // MARK: Snippets

    @ViewBuilder private var snippets: some View {
        let found = model.snippets.filter { matches($0.trigger, $0.text) }
        if found.isEmpty {
            empty(search.isEmpty ? "No snippets yet. Try one for \u{201C}my email\u{201D}." : "Nothing found.")
        } else {
            Card {
                ForEach(found) { item in line("\u{201C}\(item.trigger)\u{201D}", item.text) { snippet = item } }
            }
        }
        foot("Say the phrase, get the whole text. Handy for addresses and sign-offs.")
    }

    // MARK: Rows

    private func line(_ title: String, _ detail: String?, new: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.medium)
                    if let detail { Text(detail).font(.subheadline).foregroundStyle(Look.soft).lineLimit(2) }
                    if new { Text("New: learnt from your fix").font(.subheadline.weight(.medium)).foregroundStyle(Look.on) }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft)
            }
            .row()
        }
        .buttonStyle(.plain)
    }

    private func empty(_ text: String) -> some View { Card { Text(text).foregroundStyle(Look.soft).row() } }

    private func foot(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(Look.soft).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10)
    }
}
