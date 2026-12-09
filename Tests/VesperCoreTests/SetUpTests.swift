import Testing
@testable import VesperCore

@Suite("7.5 The set-up window")
struct SetUpTests {
    private let newMac = SetUp(microphone: .notAsked, watchingKeys: false, fnKeyDoesNothing: false, model: .loading)
    private let allSet = SetUp(microphone: .allowed, watchingKeys: true, fnKeyDoesNothing: true, model: .ready)

    @Test func aNewMacOpensTheWindowAtTheMicrophone() {
        #expect(newMac.opensAtLaunch)
        #expect(newMac.next == .microphone)
        #expect(!newMac.ready)
        #expect(newMac.headline == "Three things to set up, then double-tap Fn and talk.")
        #expect(newMac.action(for: .microphone) == .ask)
        #expect(newMac.action(for: .accessibility) == .ask)
        #expect(newMac.action(for: .fnKey) == .openSettings)
        #expect(newMac.action(for: .speechModel) == .none)
        #expect(newMac.buttonTitle(for: .microphone) == "Allow")
        #expect(newMac.buttonTitle(for: .fnKey) == "Open Keyboard Settings")
        #expect(newMac.buttonTitle(for: .speechModel) == nil)
    }

    @Test func aMacThatIsAlreadySetUpNeverSeesIt() {
        #expect(!allSet.opensAtLaunch)
        #expect(allSet.ready)
        #expect(allSet.next == nil)
        #expect(SetUpStep.allCases.allSatisfy { allSet.action(for: $0) == .none && allSet.buttonTitle(for: $0) == nil })
        #expect(allSet.headline == "You're in! Try it in the box below.")
    }

    @Test func theStepsGoInOrder() {
        var state = newMac
        state.microphone = .allowed
        #expect(state.next == .accessibility)
        state.watchingKeys = true
        #expect(state.next == .fnKey)
        #expect(state.headline == "One thing to set up, then double-tap Fn and talk.")
        state.fnKeyDoesNothing = true
        #expect(state.next == nil)
        #expect(!state.opensAtLaunch)
    }

    /// Some people keep 🌐 for something else: the window doesn't open over their work at every
    /// login for that; the menu still offers it.
    @Test func onlyTheFnSettingLeftDoesNotOpenItAtLaunch() {
        var state = allSet
        state.fnKeyDoesNothing = false
        #expect(state.needsYou)
        #expect(!state.opensAtLaunch)
    }

    @Test func withoutTheMicrophoneOrTheKeyboardItOpensAtLaunch() {
        var state = allSet
        state.microphone = .refused
        #expect(state.opensAtLaunch)
        state = allSet
        state.watchingKeys = false
        #expect(state.opensAtLaunch)
    }

    @Test func onlyTheDownloadLeftDoesNotOpenIt() {
        let state = SetUp(microphone: .allowed, watchingKeys: true, fnKeyDoesNothing: true, model: .loading)
        #expect(!state.opensAtLaunch)
        #expect(!state.ready)
        #expect(state.state(of: .speechModel) == .working)
        #expect(state.headline == "Almost there. Vesper is tuning in.")
        #expect(state.detail(of: .speechModel) == "Getting ready. A few minutes the first time, as it includes a download.")
    }

    /// After an update the model is already here and only gets ready for the chip, so the
    /// step never says it's downloading (and shows no number, which would jump back).
    @Test func gettingReadyNeverClaimsADownload() {
        let state = SetUp(microphone: .allowed, watchingKeys: true, fnKeyDoesNothing: true, model: .loading)
        #expect(!state.detail(of: .speechModel).localizedCaseInsensitiveContains("downloading"))
        #expect(!state.detail(of: .speechModel).contains("%"))
    }

    @Test func aFailedDownloadCanBeTriedAgain() {
        let state = SetUp(microphone: .allowed, watchingKeys: true, fnKeyDoesNothing: true, model: .failed)
        #expect(state.state(of: .speechModel) == .failed)
        #expect(state.action(for: .speechModel) == .tryAgain)
        #expect(state.buttonTitle(for: .speechModel) == "Try Again")
        #expect(state.next == .speechModel)
        #expect(state.headline.contains("The download stopped"))
        #expect(state.detail(of: .speechModel).contains("free space"))
    }

    @Test func aRefusedMicrophoneOpensSystemSettings() {
        var state = newMac
        state.microphone = .refused
        #expect(state.state(of: .microphone) == .needsYou)
        #expect(state.action(for: .microphone) == .openSettings)
        #expect(state.buttonTitle(for: .microphone) == "Open System Settings")
        #expect(state.detail(of: .microphone).contains("turn on Vesper under Microphone"))
    }

    @Test func accessibilityAsksOnceThenOpensSystemSettings() {
        var state = newMac
        #expect(state.action(for: .accessibility) == .ask)
        #expect(state.detail(of: .accessibility).hasPrefix("So Vesper can notice the Fn key"))
        state.askedForAccessibility = true
        #expect(state.action(for: .accessibility) == .openSettings)
        #expect(state.detail(of: .accessibility).contains("under Accessibility"))
    }

    /// Accessibility on, yet the keyboard can't be watched: the step says Input Monitoring,
    /// not to turn on a switch that's already on.
    @Test func inputMonitoringWhenAccessibilityIsAlreadyOn() {
        var state = newMac
        state.accessibilityAllowed = true
        #expect(state.needsInputMonitoring)
        #expect(state.state(of: .accessibility) == .needsYou)
        #expect(state.title(of: .accessibility) == "Input Monitoring")
        #expect(state.detail(of: .accessibility).contains("under Input Monitoring"))
        state.askedForAccessibility = true
        #expect(state.detail(of: .accessibility).contains("under Input Monitoring"))
        state.watchingKeys = true
        #expect(!state.needsInputMonitoring)
        #expect(state.title(of: .accessibility) == "Accessibility")
    }

    /// macOS 27 calls it Device Control and Data Access, so the window says what the Mac shows.
    @Test func accessibilityGoesByTheNameThisMacUses() {
        #expect(SetUp.accessibilityName(macOS: 26) == "Accessibility")
        #expect(SetUp.accessibilityName(macOS: 27) == "Device Control and Data Access")
        var state = newMac
        state.accessibilityName = SetUp.accessibilityName(macOS: 27)
        state.askedForAccessibility = true
        #expect(state.title(of: .accessibility) == "Device Control and Data Access")
        #expect(state.detail(of: .accessibility).contains("under Device Control and Data Access"))
        state.accessibilityAllowed = true
        #expect(state.detail(of: .accessibility).hasPrefix("Device Control and Data Access is on"))
    }
}
