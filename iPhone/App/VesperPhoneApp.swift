import VesperCore
import SwiftUI

@main
struct VesperPhoneApp: App {
    @State private var vesper = PhoneVesper()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(vesper: vesper)
                .onOpenURL { url in
                    if KeyboardLink.isStart(url) { vesper.openedByKeyboard() }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { vesper.openedFromKeyboard = false }
                }
        }
    }
}
