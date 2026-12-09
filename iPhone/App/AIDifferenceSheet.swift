import SwiftUI
import VesperCore

/// What works on an iPhone that can't run Apple Intelligence, and what needs it (SPEC.md 9.1).
struct AIDifferenceSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(AppleIntelligence.differenceIntro)
                        .foregroundStyle(Look.soft)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 4)
                    Heading("Works on this iPhone")
                    list(AppleIntelligence.works, symbol: "checkmark", colour: Look.on)
                    Heading("Needs Apple Intelligence").padding(.top, 8)
                    list(AppleIntelligence.needsIt, symbol: "minus", colour: Look.soft)
                    Text(AppleIntelligence.differenceNote)
                        .font(.footnote)
                        .foregroundStyle(Look.soft)
                        .padding(.horizontal, 8)
                        .padding(.top, 4)
                }
                .padding(16)
            }
            .background(Look.back.ignoresSafeArea())
            .foregroundStyle(Look.ink)
            .navigationTitle("What works here")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.bold).tint(Look.on)
                }
            }
        }
    }

    private func list(_ items: [String], symbol: String, colour: Color) -> some View {
        Card {
            ForEach(items, id: \.self) { item in
                Label {
                    Text(item)
                } icon: {
                    Image(systemName: symbol).fontWeight(.semibold).foregroundStyle(colour)
                }
                .row()
            }
        }
    }
}
