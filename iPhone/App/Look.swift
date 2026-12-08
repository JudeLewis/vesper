import SwiftUI

/// The app's colours, by day and by night.
enum Look {
    static let back = both(day: 0xF5F3FA, night: 0x0F142D)
    static let ink = both(day: 0x1B2550, night: 0xFFFFFF)
    static let soft = both(day: 0x5A5F7E, night: 0xB4B9D8)
    static let card = both(day: 0xFFFFFF, night: 0x1B2248)
    static let line = both(day: 0x1B2550, night: 0xFFFFFF).opacity(0.09)
    /// Links, ticks and the page you're on.
    static let on = both(day: 0x4A3C7A, night: 0xF2A48B)
    static let disc = both(day: 0xE9E4F6, night: 0x2E3468)
    static let icon = both(day: 0x4A3C7A, night: 0xF2B7A2)
    /// The top of the sky.
    static let night = Color(colour(0x141B42))
    static let sun = LinearGradient(colors: [Color(colour(0xFFD3B4)), Color(colour(0xEC8668))], startPoint: .top, endPoint: .bottom)

    private static func both(day: UInt32, night: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? colour(night) : colour(day) })
    }

    private static func colour(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// One of the app's pages: a sunset at the top, and the rest below it.
struct SkyPage<Behind: View, Header: View, Content: View>: View {
    /// How much sky there is below the clock.
    let sky: CGFloat
    /// The sky itself, which goes up behind the clock too.
    @ViewBuilder let behind: Behind
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content
    /// Scrolled past the sky, so the clock needs some behind it.
    @State private var isPast = false

    var body: some View {
        GeometryReader { page in
            let clock = page.safeAreaInsets.top
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .padding(.top, clock)
                        .frame(height: sky + clock)
                        .frame(maxWidth: .infinity)
                        .background { behind }
                        // Pulled down, there's more sky.
                        .background(alignment: .top) { Look.night.frame(height: 600).offset(y: -600) }
                    content
                        .frame(maxWidth: 560)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                }
                .frame(maxWidth: .infinity)
            }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > sky - 24 } action: { _, past in isPast = past }
            .ignoresSafeArea(edges: .top)
            .overlay(alignment: .top) {
                Look.night
                    .frame(height: clock)
                    .offset(y: -clock)
                    .opacity(isPast ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: isPast)
                    .accessibilityHidden(true)
            }
        }
        .background(Look.back.ignoresSafeArea())
        .foregroundStyle(Look.ink)
    }
}

/// A page's title on a little sky, with room for a button.
struct SkyTitle<Trailing: View>: View {
    let title: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack {
            Text(title)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .frame(maxHeight: .infinity)
    }
}

/// The sunset behind the top of a page.
struct Sunset: View {
    var stars = 0

    var body: some View {
        ZStack {
            Dusk.sunset
            MilkyWayView(moves: .breathing, count: stars)
        }
        .clipShape(.rect(bottomLeadingRadius: 32, bottomTrailingRadius: 32))
        .accessibilityHidden(true)
    }
}

/// Rows on a rounded card, with a line between each and the next.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Look.line.frame(height: 1) }
                    row
                }
            }
        }
        .background(Look.card, in: .rect(cornerRadius: 22))
    }
}

struct Heading: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(.title3, design: .rounded, weight: .bold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// The space round a card's row, all of which can be tapped.
    func row() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .contentShape(.rect)
    }
}
