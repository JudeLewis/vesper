import VesperCore
import SwiftUI

@main
struct VesperPhoneApp: App {
    @State private var vesper: PhoneVesper
    @State private var firstRun: FirstRunModel
    /// Since the app last came on screen, or nil in the background.
    @State private var onScreenSince: Date?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let vesper = PhoneVesper()
        _vesper = State(initialValue: vesper)
        _firstRun = State(initialValue: FirstRunModel(vesper: vesper))
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if firstRun.isShowing {
                    FirstRunView(run: firstRun)
                } else {
                    ContentView(vesper: vesper, firstRun: firstRun)
                }
            }
            .animation(.default, value: firstRun.isShowing)
            .onOpenURL { url in
                guard KeyboardLink.isStart(url) else { return }
                // From another app, unless it's the first run's own practice and has been on screen a while.
                let practising = firstRun.isShowing && firstRun.step.hasTextBox
                let elsewhere = !practising || onScreenSince.map { Date.now.timeIntervalSince($0) < 1.5 } ?? true
                if elsewhere { firstRun.getOutOfTheWay() }
                vesper.openedByKeyboard(fromElsewhere: elsewhere)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    vesper.openedFromKeyboard = false
                    onScreenSince = nil
                } else if phase == .active, onScreenSince == nil {
                    onScreenSince = .now
                }
            }
        }
    }
}
