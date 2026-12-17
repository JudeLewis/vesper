import UIKit

/// The click each key makes, as on Apple's keyboard (SPEC.md 9.2). iOS only plays it in a view
/// that asks for clicks, and only when Keyboard Clicks is on in the iPhone's settings (Sounds &
/// Haptics, Keyboard Feedback), so it follows the same switch as Apple's own keys.
extension UIInputView: @retroactive UIInputViewAudioFeedback {
    public var enableInputClicksWhenVisible: Bool { true }
}
