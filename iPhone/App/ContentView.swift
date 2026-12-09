import SwiftUI

/// The Vesper app's four pages (SPEC.md 9.1).
enum AppPage: Hashable { case home, dictionary, tone, settings }

struct ContentView: View {
    @Bindable var vesper: PhoneVesper
    let firstRun: FirstRunModel
    @State private var page = AppPage.home

    var body: some View {
        TabView(selection: $page) {
            Tab("Home", systemImage: "house", value: .home) { HomeView(vesper: vesper, firstRun: firstRun) { page = .dictionary } }
            Tab("Dictionary", systemImage: "character.book.closed", value: .dictionary) { DictionaryView(vesper: vesper, model: vesper.words) }
            Tab("Tone", systemImage: "sparkles", value: .tone) { ToneView(vesper: vesper) }
            Tab("Settings", systemImage: "slider.horizontal.3", value: .settings) { SettingsView(vesper: vesper, firstRun: firstRun) }
        }
        .tint(Look.on)
        // Home says how to go back, when it's ready, and what's wrong if it isn't.
        .onChange(of: vesper.timesOpenedByKeyboard) { page = .home }
        .task(id: vesper.aiState) {
            // Apple Intelligence downloading: look again now and then, so Home's card goes
            // and Settings' switches come back by themselves (SPEC.md 9.1).
            guard vesper.aiState == .gettingReady else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                vesper.recheckAI()
            }
        }
    }
}
