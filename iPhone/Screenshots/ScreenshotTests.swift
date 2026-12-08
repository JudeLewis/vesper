import UIKit
import XCTest

/// Takes the App Store pictures in the iPhone simulator (docs/app-store.md, Screenshots).
/// Not one of the everyday checks: scripts/app-store-pictures.sh runs these one at a time,
/// in order, after filling the app with sample dictations, and plays the app's part for
/// the keyboard while the Messages pictures are taken.
@MainActor
final class ScreenshotTests: XCTestCase {
    private let vesper = XCUIApplication(bundleIdentifier: "com.judelewis.murmur.iphone")
    private let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    private let messages = XCUIApplication(bundleIdentifier: "com.apple.MobileSMS")

    /// Saves a picture into the folder the script passes (SHOTS). Run from Xcode, without it,
    /// the pictures would vanish inside the simulator, so that stops the test instead.
    private func save(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else {
            return XCTFail("No folder for the pictures: run scripts/app-store-pictures.sh")
        }
        let data = withoutNumber(XCUIScreen.main.screenshot().image).pngData()
        XCTAssertNoThrow(try data?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")))
    }

    /// The simulator's Messages heads the conversation with the made-up contact's number. Their
    /// name goes there instead, as on a real iPhone.
    private func withoutNumber(_ picture: UIImage) -> UIImage {
        let title = messages.buttons["ConversationTitle"]
        guard messages.state == .runningForeground, title.exists else { return picture }
        let format = UIGraphicsImageRendererFormat()
        format.scale = picture.scale
        format.opaque = true // the App Store refuses pictures with see-through parts
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: picture.size, format: format).image { _ in
            picture.draw(at: .zero)
            let pill = title.frame.insetBy(dx: 3, dy: 3)
            UIColor.white.setFill()
            UIBezierPath(roundedRect: pill, cornerRadius: pill.height / 2).fill()
            let name = NSAttributedString(
                string: "Sam Taylor", attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: UIColor.black])
            let size = name.size()
            name.draw(at: CGPoint(x: pill.midX - size.width / 2, y: pill.midY - size.height / 2))
        }
    }

    /// Waits for an element's value, such as a switch turning on.
    private func waitFor(_ element: XCUIElement, value: String) {
        expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: element)
        waitForExpectations(timeout: 10)
    }

    /// Settings, Apps, Vesper, Keyboards: Vesper on, with Full Access, as a person would
    /// (SPEC.md 9.5). Does nothing to a switch that's already on.
    func test1TurnOnTheKeyboard() {
        continueAfterFailure = false
        settings.terminate()
        settings.launch()
        for row in ["Apps", "Vesper", "Keyboards"] { reveal(settings.staticTexts[row].firstMatch, in: settings).tap() }
        turnOn(settings.switches["Vesper"])
        turnOn(settings.switches["Allow Full Access"])
        let allow = settings.alerts.buttons["Allow"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        waitFor(settings.switches["Allow Full Access"], value: "1")
    }

    /// Scrolls down until the element is on screen. Long lists only make their rows as they
    /// scroll into view, so it may not exist until then.
    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        _ = element.waitForExistence(timeout: 5)
        for _ in 0..<15 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists && element.isHittable, app.debugDescription)
        return element
    }

    /// Opens an app from the Home Screen, so it doesn't show "◀ Settings" at the top left.
    private func launchFresh(_ app: XCUIApplication) {
        settings.terminate()
        app.terminate()
        XCUIDevice.shared.press(.home)
        app.launch()
    }

    private func turnOn(_ toggle: XCUIElement) {
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), settings.debugDescription)
        guard toggle.value as? String != "1" else { return }
        // The switch itself, at the row's right-hand end.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
    }

    /// The app's own screens: Ready with recent dictations, the word list, and Settings.
    func test2TheApp() {
        continueAfterFailure = false
        launchFresh(vesper)
        // A new simulator downloads the speech model and gets it ready first: minutes.
        XCTAssertTrue(vesper.staticTexts["Ready"].waitForExistence(timeout: 600), vesper.debugDescription)
        save("3-ready")

        reveal(vesper.buttons["Word list and snippets"], in: vesper).tap()
        XCTAssertTrue(vesper.navigationBars["Word list and snippets"].waitForExistence(timeout: 10))
        sleep(1)
        save("4-word-list")
        vesper.navigationBars.buttons.firstMatch.tap()

        // To the bottom: Settings, then Setting up the keyboard.
        reveal(vesper.buttons["Open Settings"], in: vesper)
        vesper.swipeUp()
        sleep(2) // until the scroll bar fades
        save("5-settings")
        vesper.terminate()
    }

    /// A message dictated with the keyboard, while the script answers for the app: listening,
    /// then the words typed in, with the letters page under them.
    func test3TheKeyboard() {
        continueAfterFailure = false
        settings.terminate()
        messages.terminate()
        XCUIDevice.shared.press(.home)
        // A message to Sam, the made-up contact the script adds. The simulator's New Message
        // sheet never finds the name, so close it and open the conversation it leaves behind.
        XCUIDevice.shared.system.open(URL(string: "sms:+18885551212")!)
        XCTAssertTrue(messages.wait(for: .runningForeground, timeout: 10))
        let close = messages.buttons["Cancel"]
        if close.waitForExistence(timeout: 5) { close.tap() }
        let chat = messages.cells.matching(NSPredicate(format: "label CONTAINS '555-1212' OR label BEGINSWITH 'Sam'")).firstMatch
        if chat.waitForExistence(timeout: 5) { chat.tap() }
        let field = messages.textFields["messageBodyField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), messages.debugDescription)
        field.tap()
        // The iPhone's own one-off tip about sliding to type covers the keyboard.
        let tip = messages.buttons["Continue"]
        if tip.waitForExistence(timeout: 2) { tip.tap() }

        // Round the keyboards with 🌐 until Vesper's shows.
        let talk = messages.buttons["Talk"]
        for _ in 0..<5 where !talk.waitForExistence(timeout: 3) {
            messages.buttons["Next keyboard"].firstMatch.tap()
        }
        XCTAssertTrue(talk.waitForExistence(timeout: 3), messages.debugDescription)

        XCTAssertFalse((field.value as? String ?? "").contains("table"), "Last run's words are still in the message")
        talk.tap()
        XCTAssertTrue(messages.buttons["Finish"].waitForExistence(timeout: 10), messages.debugDescription)
        sleep(5) // a few words, and the starlings spread out
        save("1-listening")

        messages.buttons["Finish"].tap()
        let typed = NSPredicate(format: "value CONTAINS 'table'")
        expectation(for: typed, evaluatedWith: field)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(talk.waitForExistence(timeout: 10))
        sleep(1)
        save("2-typed")
        // Take the words out again, or Messages keeps them as a draft for the next run.
        let undo = messages.buttons["Undo the last dictation"]
        if undo.exists { undo.tap() }
    }
}
