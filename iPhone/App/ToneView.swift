import SwiftUI
import VesperCore

/// The tone (SPEC.md 4.7): each one described the way it writes.
struct ToneView: View {
    @Bindable var vesper: PhoneVesper

    var body: some View {
        SkyPage(sky: 250) {
            Sunset()
        } header: {
            header
        } content: {
            VStack(spacing: 14) {
                Card { ForEach(Tone.allCases, id: \.self) { row($0) } }
                // Tones are written by English rules and Apple's model (SPEC.md 4.14).
                Text(vesper.language.isEnglish ? "Switch tone from the keyboard too, mid-chat."
                     : "Tones work only in English. In \(vesper.language.inEnglish), your words come out as you say them.")
                    .font(.footnote)
                    .foregroundStyle(Look.soft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
            }
            .padding(.top, 22)
        }
        .sensoryFeedback(.selection, trigger: vesper.tone)
        .onAppear { vesper.readTone() }
    }

    /// A message, as it would be written now.
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Tone")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Text("How your words come out").opacity(0.85)
            Spacer()
            Text(vesper.tone.sample)
                .font(.title3.weight(.medium))
                .foregroundStyle(Dusk.night)
                .contentTransition(.opacity)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(Color(red: 1, green: 0.96, blue: 0.94),
                            in: .rect(topLeadingRadius: 24, bottomLeadingRadius: 24, bottomTrailingRadius: 6, topTrailingRadius: 24))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .animation(.snappy, value: vesper.tone)
        }
        .foregroundStyle(.white)
        .padding(.leading, 24)
        .padding(.trailing, 18)
        .padding(.top, 14)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func row(_ tone: Tone) -> some View {
        let chosen = tone == vesper.tone
        return Button { vesper.tone = tone } label: {
            HStack(spacing: 14) {
                Image(systemName: tone.symbol)
                    .font(.title3)
                    .foregroundStyle(chosen ? .white : Look.icon)
                    .frame(width: 48, height: 48)
                    .background { if chosen { Dusk.button } else { Look.disc } }
                    .clipShape(.circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tone.styledName).font(.headline)
                    Text(tone.line).font(.subheadline).foregroundStyle(Look.soft)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Look.on).opacity(chosen ? 1 : 0)
            }
            .row()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
