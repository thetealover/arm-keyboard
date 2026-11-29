import KeyboardCore
import UIKit

@MainActor
protocol EmojiViewDelegate: AnyObject {
    func emojiView(_ view: EmojiView, didPick text: String, base: String)
    func emojiView(_ view: EmojiView, didChooseTone tone: SkinTone, for base: String)
    func emojiViewDidPress(_ view: EmojiView)  // touch-down and each delete repeat, for feedback
    func emojiViewDidTapABC(_ view: EmojiView)
    func emojiViewDidDelete(_ view: EmojiView)  // once on touch-down, then on each repeat
    func emojiViewDidTapDismiss(_ view: EmojiView)
    func emojiView(_ view: EmojiView, forwardSystemSwitchTouch event: UIEvent)  // the globe, when shown
}

/// Apple-style emoji page: a horizontally scrolling grid and a bottom bar with ABC, the category symbols
/// (the current one highlighted) and delete. Long press on an emoji with skin tones shows the tone strip.
final class EmojiView: UIView, UICollectionViewDataSource, UICollectionViewDelegate, UIGestureRecognizerDelegate {
    weak var delegate: EmojiViewDelegate?

    private struct Section {
        let category: EmojiCategory
        let items: [Emoji]
    }
    private static let cellSize: CGFloat = 40
    /// Space above the grid. The owner had the category title removed, so the grid starts near the top.
    private static let gridTop: CGFloat = 10

    private var sections: [Section] = []
    private var memory = EmojiMemory()
    private var metrics = KeyboardMetrics.standard(device: .phone, isLandscape: false)
    private var rows = 5
    private var rowHeight: CGFloat = 40
    private let bar = EmojiBottomBar()
    private lazy var collection = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    private let toneStrip = ToneStripView()
    private lazy var longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
    private var deleteTimer: Timer?
    private var deleteStart: CFTimeInterval = 0
    private var currentCategory: EmojiCategory?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        collection.backgroundColor = .clear
        collection.showsHorizontalScrollIndicator = false
        if #available(iOS 26.0, *) {
            // The default soft edge fade covered the top row of emoji.
            for effect in [
                collection.topEdgeEffect, collection.bottomEdgeEffect,
                collection.leftEdgeEffect, collection.rightEdgeEffect,
            ] { effect.isHidden = true }
        }
        collection.dataSource = self
        collection.delegate = self
        collection.register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.id)
        addSubview(collection)

        longPress.minimumPressDuration = 0.4
        longPress.delegate = self
        collection.addGestureRecognizer(longPress)

        bar.onPress = { [weak self] in self.map { $0.delegate?.emojiViewDidPress($0) } }
        bar.onABC = { [weak self] in self.map { $0.delegate?.emojiViewDidTapABC($0) } }
        bar.onDismiss = { [weak self] in self.map { $0.delegate?.emojiViewDidTapDismiss($0) } }
        bar.onGlobe = { [weak self] event in self.map { $0.delegate?.emojiView($0, forwardSystemSwitchTouch: event) } }
        bar.onCategory = { [weak self] category in self?.scroll(to: category) }
        bar.onDeleteDown = { [weak self] in self?.deleteDown() }
        bar.onDeleteUp = { [weak self] in self?.stopDeleteRepeat() }
        addSubview(bar)

        toneStrip.isHidden = true
        addSubview(toneStrip)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: Configuration

    /// Rebuilds the sections. Call each time the page opens.
    func configure(
        memory: EmojiMemory, maxVersion: Double, showsGlobe: Bool, showsDismiss: Bool,
        isDark: Bool, metrics: KeyboardMetrics
    ) {
        overrideUserInterfaceStyle = isDark ? .dark : .light
        self.memory = memory
        self.metrics = metrics
        var byBase: [String: Emoji] = [:]
        var built: [Section] = []
        for category in EmojiCategory.allCases where category != .frequent {
            let items = EmojiCatalog.emoji(in: category, maxVersion: maxVersion)
            for emoji in items { byBase[emoji.base] = emoji }
            built.append(Section(category: category, items: items))
        }
        let frequent = memory.frequent.compactMap { byBase[$0] }
        if !frequent.isEmpty { built.insert(Section(category: .frequent, items: frequent), at: 0) }
        sections = built
        // The clock appears only when Frequently Used has emoji (never while remembering is off).
        bar.rebuild(
            categories: EmojiCategory.allCases.filter { c in sections.contains { $0.category == c && !$0.items.isEmpty }
            },
            showsGlobe: showsGlobe, showsDismiss: showsDismiss)
        setNeedsLayout()
        layoutIfNeeded()
        collection.reloadData()
        collection.setContentOffset(.zero, animated: false)
        updateCurrentCategory()
    }

    /// A pick or tone choice changed the memory: redraw visible emoji in their tones, keep the order until next open.
    func memoryDidChange(_ memory: EmojiMemory) {
        self.memory = memory
        collection.reconfigureItems(at: collection.indexPathsForVisibleItems)
    }

    /// Hides the tone strip and stops delete repeat. Nothing is inserted.
    func cancelInteraction() {
        hideToneStrip()
        longPress.isEnabled = false
        longPress.isEnabled = true
        stopDeleteRepeat()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil { cancelInteraction() }
    }

    // MARK: Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        let barHeight = metrics.rowPitch
        bar.frame = CGRect(
            x: 4, y: bounds.height - barHeight - metrics.bottomMargin,
            width: bounds.width - 8, height: barHeight)
        let gridHeight = max(bar.frame.minY - Self.gridTop, Self.cellSize)
        let newRows = max(1, Int(gridHeight / Self.cellSize))
        let newRowHeight = (gridHeight / CGFloat(newRows)).rounded(.down)
        collection.frame = CGRect(x: 0, y: Self.gridTop, width: bounds.width, height: CGFloat(newRows) * newRowHeight)
        if newRows != rows || newRowHeight != rowHeight {
            rows = newRows
            rowHeight = newRowHeight
            collection.setCollectionViewLayout(makeLayout(), animated: false)
        }
    }

    private func makeLayout() -> UICollectionViewLayout {
        let config = UICollectionViewCompositionalLayoutConfiguration()
        config.scrollDirection = .horizontal
        let width = Self.cellSize
        return UICollectionViewCompositionalLayout(
            sectionProvider: { [weak self] _, _ in
                let rows = self?.rows ?? 5
                let height = self?.rowHeight ?? width
                let item = NSCollectionLayoutItem(
                    layoutSize: .init(
                        widthDimension: .absolute(width),
                        heightDimension: .absolute(height)))
                let group = NSCollectionLayoutGroup.vertical(
                    layoutSize: .init(
                        widthDimension: .absolute(width), heightDimension: .absolute(height * CGFloat(rows))),
                    repeatingSubitem: item, count: rows)
                let section = NSCollectionLayoutSection(group: group)
                section.contentInsets = .init(top: 0, leading: 6, bottom: 0, trailing: 6)
                return section
            }, configuration: config)
    }

    // MARK: Bottom bar

    private func scroll(to category: EmojiCategory) {
        guard let index = sections.firstIndex(where: { $0.category == category }),
            !sections[index].items.isEmpty
        else { return }
        delegate?.emojiViewDidPress(self)
        collection.scrollToItem(at: IndexPath(item: 0, section: index), at: .left, animated: false)
        updateCurrentCategory()
    }

    private func deleteDown() {
        delegate?.emojiViewDidPress(self)
        delegate?.emojiViewDidDelete(self)
        deleteStart = CACurrentMediaTime()
        scheduleDelete(after: DeleteRepeat.initialDelay)
    }

    private func scheduleDelete(after delay: TimeInterval) {
        deleteTimer?.invalidate()
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            // Timers added to RunLoop.main fire on the main thread.
            MainActor.assumeIsolated {
                guard let self else { return }
                self.delegate?.emojiViewDidPress(self)
                self.delegate?.emojiViewDidDelete(self)
                self.scheduleDelete(after: DeleteRepeat.interval(heldFor: CACurrentMediaTime() - self.deleteStart))
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        deleteTimer = timer
    }

    private func stopDeleteRepeat() {
        deleteTimer?.invalidate()
        deleteTimer = nil
    }

    // MARK: Grid

    func numberOfSections(in collectionView: UICollectionView) -> Int { sections.count }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        sections[section].items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell
    {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EmojiCell.id, for: indexPath) as! EmojiCell
        let emoji = sections[indexPath.section].items[indexPath.item]
        cell.label.text = emoji.text(in: memory.tone(for: emoji.base))
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didHighlightItemAt indexPath: IndexPath) {
        delegate?.emojiViewDidPress(self)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        let emoji = sections[indexPath.section].items[indexPath.item]
        delegate?.emojiView(self, didPick: emoji.text(in: memory.tone(for: emoji.base)), base: emoji.base)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { updateCurrentCategory() }

    /// The highlighted bar symbol follows the category under the leftmost visible column.
    private func updateCurrentCategory() {
        let probe = CGPoint(x: collection.contentOffset.x + 10, y: rowHeight / 2)
        let section =
            collection.indexPathForItem(at: probe)?.section
            ?? collection.indexPathsForVisibleItems.min()?.section
        guard let section, sections.indices.contains(section) else { return }
        let category = sections[section].category
        guard category != currentCategory else { return }
        currentCategory = category
        bar.highlight(category)
    }

    // MARK: Skin tones

    /// Also serves as the long press's delegate method: it begins only on emoji that have skin tones,
    /// so a press on any other emoji stays a plain tap.
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === longPress else { return super.gestureRecognizerShouldBegin(gestureRecognizer) }
        return emojiAt(longPress.location(in: collection))?.emoji.tones != nil
    }

    private func emojiAt(_ point: CGPoint) -> (emoji: Emoji, frame: CGRect)? {
        guard let indexPath = collection.indexPathForItem(at: point),
            let attributes = collection.layoutAttributesForItem(at: indexPath)
        else { return nil }
        return (sections[indexPath.section].items[indexPath.item], collection.convert(attributes.frame, to: self))
    }

    @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            guard let hit = emojiAt(recognizer.location(in: collection)), hit.emoji.tones != nil else { return }
            delegate?.emojiViewDidPress(self)
            let cells = KeyGeometry.menuCells(count: SkinTone.allCases.count, above: hit.frame, in: bounds)
            toneStrip.show(emoji: hit.emoji, cells: cells)
        case .changed:
            toneStrip.select(at: recognizer.location(in: self))
        case .ended:
            if let (emoji, tone) = toneStrip.selection {
                delegate?.emojiView(self, didChooseTone: tone, for: emoji.base)
                delegate?.emojiView(self, didPick: emoji.text(in: tone), base: emoji.base)
            }
            hideToneStrip()
        default:
            hideToneStrip()
        }
    }

    private func hideToneStrip() { toneStrip.hide() }
}
