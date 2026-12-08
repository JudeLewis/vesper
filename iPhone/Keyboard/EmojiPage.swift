import SwiftUI
import UIKit
import VesperCore

/// The emoji page (SPEC.md 9.2). Keyboards can't open the iPhone's own, so this is Vesper's.
struct EmojiPage: UIViewRepresentable {
    let talker: KeyboardTalker

    func makeUIView(context: Context) -> EmojiView { EmojiView(talker: talker) }
    func updateUIView(_ view: EmojiView, context: Context) {}

    static func dismantleUIView(_ view: EmojiView, coordinator: ()) { view.letGo() }
}

final class EmojiView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    /// Read once: they don't change.
    private static let list = EmojiList((Bundle.main.url(forResource: "emoji", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }) ?? "")
    /// The emoji used lately, kept in the keyboard's own settings.
    private static let recentKey = "recentEmoji"

    private let talker: KeyboardTalker
    private let groups: [EmojiList.Group]
    private let grid: UICollectionView
    private let row = UIStackView()
    private var tabs: [UIButton] = []
    private static let rowHeight: CGFloat = 44

    init(talker: KeyboardTalker) {
        self.talker = talker
        groups = Self.list.with(recent: UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? [])
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        layout.sectionInset = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 10)
        grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: .zero)
        grid.backgroundColor = .clear
        grid.showsHorizontalScrollIndicator = false
        grid.delaysContentTouches = false
        grid.register(EmojiCell.self, forCellWithReuseIdentifier: "emoji")
        grid.dataSource = self
        grid.delegate = self
        addSubview(grid)
        addRow()
        choose(0)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// Back to the letters, a tab for each kind of emoji, and delete.
    private func addRow() {
        row.distribution = .fillEqually
        let letters = UIButton(type: .system)
        letters.setTitle("ABC", for: .normal)
        letters.titleLabel?.font = .systemFont(ofSize: 16)
        letters.tintColor = .label
        letters.accessibilityLabel = "Letters"
        letters.addAction(UIAction { [weak talker] _ in talker?.show(.letters) }, for: .touchUpInside)
        row.addArrangedSubview(letters)
        for (place, group) in groups.enumerated() {
            let tab = button(Self.symbol(group.name), says: group.name)
            tab.addAction(UIAction { [weak self] _ in self?.go(to: place) }, for: .touchUpInside)
            tabs.append(tab)
            row.addArrangedSubview(tab)
        }
        let delete = button("delete.left", says: "Delete")
        delete.tintColor = .label
        delete.addAction(UIAction { [weak talker] _ in talker?.pressDelete() }, for: .touchDown)
        delete.addAction(UIAction { [weak talker] _ in talker?.releaseDelete() }, for: [.touchUpInside, .touchUpOutside, .touchCancel])
        row.addArrangedSubview(delete)
        addSubview(row)
    }

    private func button(_ symbol: String, says: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 16)), for: .normal)
        button.accessibilityLabel = says
        return button
    }

    private static func symbol(_ group: String) -> String {
        switch group {
        case EmojiList.recentName: "clock"
        case "Animals & Nature": "pawprint"
        case "Food & Drink": "fork.knife"
        case "Activity": "soccerball"
        case "Travel & Places": "car"
        case "Objects": "lightbulb"
        case "Symbols": "heart"
        case "Flags": "flag"
        default: "face.smiling"
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let top = CGRect(x: 0, y: 0, width: bounds.width, height: max(0, bounds.height - Self.rowHeight))
        if grid.frame != top {
            grid.frame = top
            grid.collectionViewLayout.invalidateLayout()
        }
        row.frame = CGRect(x: 4, y: top.maxY, width: bounds.width - 8, height: Self.rowHeight)
    }

    /// The keyboard is closing, or going back to the keys.
    func letGo() { talker.releaseDelete() }

    // MARK: The grid

    func numberOfSections(in collectionView: UICollectionView) -> Int { groups.count }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { groups[section].emoji.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt place: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emoji", for: place)
        (cell as? EmojiCell)?.show(groups[place.section].emoji[place.item])
        return cell
    }

    /// As many rows as fit, each about as tall as a fingertip.
    func collectionView(_ collectionView: UICollectionView, layout: UICollectionViewLayout, sizeForItemAt place: IndexPath) -> CGSize {
        let rows = max(1, (collectionView.bounds.height / 42).rounded(.down))
        return CGSize(width: 45, height: (collectionView.bounds.height / rows).rounded(.down))
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt place: IndexPath) {
        collectionView.deselectItem(at: place, animated: false)
        let emoji = groups[place.section].emoji[place.item]
        talker.type(emoji: emoji)
        let recent = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
        UserDefaults.standard.set(EmojiList.recent(recent, adding: emoji), forKey: Self.recentKey)
    }

    private func go(to section: Int) {
        guard let first = grid.collectionViewLayout.layoutAttributesForItem(at: IndexPath(item: 0, section: section)) else { return }
        let furthest = max(0, grid.contentSize.width - grid.bounds.width)
        grid.setContentOffset(CGPoint(x: min(furthest, max(0, first.frame.minX - 8)), y: 0), animated: false)
        choose(section)
    }

    /// A finger moved it, so the tab follows.
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView.isTracking || scrollView.isDecelerating,
              let section = grid.indexPathForItem(at: CGPoint(x: grid.contentOffset.x + grid.bounds.width / 3, y: 10))?.section else { return }
        choose(section)
    }

    private func choose(_ section: Int) {
        for (place, tab) in tabs.enumerated() {
            let chosen = place == section
            tab.tintColor = chosen ? .label : .secondaryLabel
            tab.accessibilityTraits = chosen ? [.button, .selected] : .button
        }
    }
}

private final class EmojiCell: UICollectionViewCell {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.font = .systemFont(ofSize: 31)
        label.textAlignment = .center
        contentView.addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ emoji: String) {
        label.text = emoji
        accessibilityLabel = emoji
    }

    override var isHighlighted: Bool { didSet { label.alpha = isHighlighted ? 0.4 : 1 } }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = contentView.bounds
    }
}
