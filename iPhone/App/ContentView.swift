import SwiftUI

/// The Vesper app's four pages (SPEC.md 9.1).
enum AppPage: Hashable { case home, dictionary, tone, settings }

struct ContentView: View {
    @Bindable var vesper: PhoneVesper
    let firstRun: FirstRunModel
    @State private var page = AppPage.home

    var body: some View {
        TabView(selection: $page) {
            Tab("Home", systemImage: "house", value: .home) { HomeView(vesper: vesper) { page = .dictionary } }
            Tab("Dictionary", systemImage: "character.book.closed", value: .dictionary) { DictionaryView(vesper: vesper, model: vesper.words) }
            Tab("Tone", systemImage: "sparkles", value: .tone) { ToneView(vesper: vesper) }
            Tab("Settings", systemImage: "slider.horizontal.3", value: .settings) { SettingsView(vesper: vesper, firstRun: firstRun) }
        }
        .tint(Look.on)
        // Home says how to go back, when it's ready, and what's wrong if it isn't.
        .onChange(of: vesper.timesOpenedByKeyboard) { page = .home }
    }
}
