import SwiftUI
import UIKit
import VesperCore

/// The words above the keys (SPEC.md 9.2), in three places as on the iPhone's own keyboard. In
/// UIKit, like the keys, as it changes with every letter.
struct SuggestionBar: UIViewRepresentable {
    static let height: CGFloat = 38

    let talker: KeyboardTalker
    let suggestions: [Suggestion]
    let canUndo: Bool

    func makeUIView(context: Context) -> SuggestionsView {
        SuggestionsView { [weak talker] choice in
            switch choice {
            case .word(let suggestion): talker?.pick(suggestion)
            case .undo: talker?.undo()
            }
        }
    }

    func updateUIView(_ view: SuggestionsView, context: Context) { view.show(BarChoice.places(suggestions, canUndo: canUndo)) }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SuggestionsView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 200, height: Self.height)
    }
}

final class SuggestionsView: UIView {
    private let buttons: [BarButton]
    private let dividers = [UIView(), UIView()]
    private var shown: [BarChoice?] = [nil, nil, nil]

    init(pick: @escaping (BarChoice) -> Void) {
        buttons = (0..<3).map { _ in BarButton() }
        super.init(frame: .zero)
        for divider in dividers {
            divider.backgroundColor = KeyColours.divider
            addSubview(divider)
        }
        for button in buttons {
            button.addAction(UIAction { [weak button] _ in if let choice = button?.choice { pick(choice) } }, for: .touchUpInside)
            addSubview(button)
        }
        for view in subviews { view.isHidden = true }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ choices: [BarChoice?]) {
        guard choices != shown else { return }
        shown = choices
        for (button, choice) in zip(buttons, choices) {
            button.choice = choice
            button.isHidden = choice == nil
        }
        for divider in dividers { divider.isHidden = choices.allSatisfy { $0 == nil } }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let wide = bounds.width / 3
        for (place, button) in buttons.enumerated() { button.frame = CGRect(x: CGFloat(place) * wide, y: 0, width: wide, height: bounds.height).insetBy(dx: 3, dy: 0) }
        for (place, divider) in dividers.enumerated() { divider.frame = CGRect(x: CGFloat(place + 1) * wide - 0.5, y: (bounds.height - 24) / 2, width: 1, height: 24) }
    }
}

private final class BarButton: UIControl {
    private let label = UILabel()

    var choice: BarChoice? {
        didSet {
            guard choice != oldValue, let choice else { return }
            var highlighted = false
            switch choice {
            case .word(let suggestion):
                highlighted = suggestion.kind == .correction
                label.attributedText = nil
                label.font = .systemFont(ofSize: 17)
                label.textColor = .label
                label.text = suggestion.kind == .asTyped ? "\u{201C}\(suggestion.text)\u{201D}" : suggestion.text
                accessibilityLabel = suggestion.kind == .asTyped ? "Keep \(suggestion.text)" : suggestion.text
            case .undo:
                let words = NSMutableAttributedString()
                if let image = UIImage(systemName: "arrow.uturn.backward", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium))?.withTintColor(.label) {
                    words.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
                }
                words.append(NSAttributedString(string: " Undo", attributes: [.font: UIFont.systemFont(ofSize: 16), .foregroundColor: UIColor.label]))
                label.attributedText = words
                accessibilityLabel = "Undo the last dictation"
            }
            backgroundColor = highlighted ? KeyColours.key : .clear
        }
    }

    init() {
        super.init(frame: .zero)
        layer.cornerRadius = 8.5
        layer.cornerCurve = .continuous
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isHighlighted: Bool { didSet { label.alpha = isHighlighted ? 0.4 : 1 } }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 4, dy: 0)
    }
}
