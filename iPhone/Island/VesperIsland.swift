import ActivityKit
import SwiftUI
import VesperCore
import WidgetKit

@main
struct VesperIslandBundle: WidgetBundle {
    var body: some Widget { VesperIsland() }
}

/// The Dynamic Island and Lock Screen while the microphone is on (SPEC.md 9.3).
struct VesperIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IslandAttributes.self) { context in
            HStack(spacing: 14) {
                Stars().frame(width: 60, height: 40)
                Words(glance: context.state, isStale: context.isStale)
                Spacer(minLength: 0)
                if !context.isStale { Act(glance: context.state) }
            }
            .padding(16)
            .background(Dusk())
            .activityBackgroundTint(Dusk.night)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Stars().frame(width: 60, height: 44) }
                DynamicIslandExpandedRegion(.center) { Words(glance: context.state, isStale: context.isStale) }
                DynamicIslandExpandedRegion(.trailing) {
                    if !context.isStale { Act(glance: context.state) }
                }
            } compactLeading: {
                Stars().frame(width: 30, height: 20)
            } compactTrailing: {
                Status(glance: context.state, isStale: context.isStale)
            } minimal: {
                Image(systemName: context.isStale ? "mic.slash" : "mic.fill").foregroundStyle(Dusk.glow)
            }
            .keylineTint(Dusk.glow)
        }
    }
}

/// A little of the Milky Way, holding still.
private struct Stars: View {
    var body: some View {
        Canvas { canvas, size in
            for star in MilkyWay(stars: 34).stars {
                let radius = max(0.6, size.height / 26) * star.size
                let down = MilkyWay.down(star, time: 3, loudness: 1) * size.height
                canvas.fill(Path(ellipseIn: CGRect(x: star.across * size.width - radius, y: down - radius, width: radius * 2, height: radius * 2)),
                            with: .color(.white.opacity(max(0.5, MilkyWay.opacity(star, time: 0)))))
            }
        }
        .accessibilityHidden(true)
    }
}

/// How long it's been listening, or a picture of what it's doing.
private struct Status: View {
    let glance: IslandGlance
    let isStale: Bool

    var body: some View {
        if isStale {
            Image(systemName: "mic.slash").foregroundStyle(.secondary).accessibilityLabel("Vesper is off")
        } else if let since = glance.since {
            Timer(since: since).foregroundStyle(Dusk.glow).frame(maxWidth: 46)
        } else if glance.phase == .transcribing {
            Image(systemName: "ellipsis").foregroundStyle(Dusk.glow).accessibilityLabel("Writing")
        } else {
            Image(systemName: "mic.fill").foregroundStyle(Dusk.glow).accessibilityLabel("Vesper is on")
        }
    }
}

private struct Timer: View {
    let since: Date

    var body: some View {
        Text(timerInterval: since...since.addingTimeInterval(PhoneSession.longestRecording), countsDown: false)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}

private struct Words: View {
    let glance: IslandGlance
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline).foregroundStyle(.white)
            if !isStale {
                Group {
                    if let since = glance.since {
                        Timer(since: since).multilineTextAlignment(.leading)
                    } else if glance.phase == .idle, let endsAt = glance.endsAt {
                        Text("Goes off by itself at \(Text(endsAt, style: .time))")
                    } else if glance.phase == .idle {
                        Text("On until you turn it off")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
            }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.8)
    }

    private var title: String {
        if isStale { return "Vesper is off" }
        switch glance.phase {
        case .idle: return "Vesper is on"
        case .recording: return "Listening"
        case .transcribing: return "Writing"
        }
    }
}

/// Finish, while it's listening; otherwise the microphone off.
private struct Act: View {
    let glance: IslandGlance

    var body: some View {
        switch glance.phase {
        case .recording:
            Button(intent: IslandFinish()) { Image(systemName: "checkmark").font(.headline.weight(.bold)).frame(width: 32, height: 32) }
                .tint(.white)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Finish")
        case .idle:
            Button(intent: IslandTurnOff()) { Image(systemName: "mic.slash.fill").font(.headline).frame(width: 32, height: 32) }
                .tint(.white)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Turn the microphone off")
        case .transcribing:
            EmptyView()
        }
    }
}
