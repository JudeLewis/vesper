import SwiftUI
import UIKit
import VesperCore

/// The words above the keys (SPEC.md 9.2). In UIKit, like the keys, as it changes with every letter.
struct SuggestionBar: UIViewRepresentable {
    let talker: KeyboardTalker
    let suggestions: [Suggestion]

    func makeUIView(context: Context) -> SuggestionsView { SuggestionsView { [weak talker] in talker?.pick($0) } }

    func updateUIView(_ view: SuggestionsView, context: Context) { view.show(suggestions) }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: SuggestionsView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 200, height: 36)
    }
}

final class SuggestionsView: UIView {
    private let buttons: [SuggestionButton]
    private let dividers = [UIView(), UIView()]
    private var shown: [Suggestion] = []

    init(pick: @escaping (Suggestion) -> Void) {
        buttons = (0..<3).map { _ in SuggestionButton() }
        super.init(frame: .zero)
        for divider in dividers {
            divider.backgroundColor = .separator
            addSubview(divider)
        }
        for button in buttons {
            button.addAction(UIAction { [weak button] _ in if let suggestion = button?.suggestion { pick(suggestion) } }, for: .touchUpInside)
            addSubview(button)
        }
        for view in subviews { view.isHidden = true }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ suggestions: [Suggestion]) {
        guard suggestions != shown else { return }
        shown = suggestions
        for (place, button) in buttons.enumerated() {
            button.suggestion = place < suggestions.count ? suggestions[place] : nil
            button.isHidden = button.suggestion == nil
        }
        for (place, divider) in dividers.enumerated() { divider.isHidden = place + 1 >= suggestions.count }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !shown.isEmpty else { return }
        let wide = bounds.width / CGFloat(shown.count)
        for place in shown.indices { buttons[place].frame = CGRect(x: CGFloat(place) * wide, y: 0, width: wide, height: bounds.height) }
        for place in dividers.indices { dividers[place].frame = CGRect(x: CGFloat(place + 1) * wide - 0.25, y: (bounds.height - 22) / 2, width: 0.5, height: 22) }
    }
}

private final class SuggestionButton: UIControl {
    private let label = UILabel()

    var suggestion: Suggestion? {
        didSet {
            guard suggestion != oldValue, let suggestion else { return }
            let correction = suggestion.kind == .correction
            label.font = .systemFont(ofSize: 16, weight: correction ? .semibold : .regular)
            label.text = suggestion.kind == .asTyped ? "\u{201C}\(suggestion.text)\u{201D}" : suggestion.text
            backgroundColor = correction ? .systemBackground.withAlphaComponent(0.95) : .clear
            accessibilityLabel = suggestion.kind == .asTyped ? "Keep \(suggestion.text)" : suggestion.text
        }
    }

    init() {
        super.init(frame: .zero)
        layer.cornerRadius = 8
        label.textAlignment = .center
        label.textColor = .label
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
        label.frame = bounds.insetBy(dx: 6, dy: 0)
    }
}
