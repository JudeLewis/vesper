import SwiftUI
import VesperCore

/// The languages you speak (SPEC.md 4.14): a tick for each, with UK or US English (4.1). Vesper
/// hears which of them each sentence is in, so nothing needs choosing before you talk.
struct LanguagesSheet: View {
    @Bindable var vesper: PhoneVesper
    @Environment(\.dismiss) private var dismiss

    /// Under Languages in Settings.
    static let line = "Vesper hears which one you\u{2019}re speaking"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(DictationLanguage.othersLine + ".")
                        .foregroundStyle(Look.soft)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 4)
                    Card {
                        ForEach([true, false], id: \.self) { british in
                            row(DictationLanguage.english.title(british: british), line: british ? "colour, 30 November 2026" : "color, November 30, 2026",
                                choice: DictationLanguage.choice(.english, british: british),
                                on: vesper.languages.hasEnglish && vesper.british == british)
                        }
                    }
                    Card {
                        ForEach(DictationLanguage.others) { other in
                            row(other.name, line: other.inEnglish, choice: other.id, on: vesper.languages.contains(other))
                        }
                    }
                    Text(LanguagesSheet.note)
                        .font(.footnote)
                        .foregroundStyle(Look.soft)
                        .padding(.horizontal, 8)
                        .padding(.top, 4)
                }
                .padding(16)
            }
            .background(Look.back.ignoresSafeArea())
            .foregroundStyle(Look.ink)
            .navigationTitle("Languages")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.bold).tint(Look.on)
                }
            }
        }
    }

    /// Under the list: what changes with more than English.
    static let note = "Apple Intelligence tidies English, French, German, Spanish, Italian, Portuguese, Dutch, Swedish and Danish. Hebrew downloads its own model, about 900 MB, the first time."

    private func row(_ name: String, line: String, choice: String, on: Bool) -> some View {
        Button {
            // The last one can't be unticked.
            let (languages, british) = vesper.languages.choosing(choice, british: vesper.british)
            vesper.british = british
            vesper.languages = languages
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                    Text(line).font(.footnote).foregroundStyle(Look.soft)
                }
                Spacer()
                Image(systemName: "checkmark")
                    .fontWeight(.semibold)
                    .foregroundStyle(Look.on)
                    .opacity(on ? 1 : 0)
            }
            .contentShape(Rectangle())
            .row()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
