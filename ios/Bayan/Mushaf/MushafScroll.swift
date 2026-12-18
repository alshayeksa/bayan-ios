import SwiftUI
import UIKit

/// The whole mushaf as one vertical scroll with large glyphs, for landscape.
/// Row heights follow from the width alone, so any page can be reached at once.
struct MushafScroll: UIViewRepresentable {
    let page: Int
    let colors: Palette.PageColors
    let highlightedVerse: VerseKey?
    /// Points per second, or nil when the page does not move by itself.
    let autoScrollSpeed: Double?
    let actions: MushafActions
    let autoScrollEnded: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MushafTableView {
        let table = MushafTableView(frame: .zero, style: .plain)
        table.dataSource = context.coordinator
        table.delegate = context.coordinator
        table.register(PageCell.self, forCellReuseIdentifier: PageCell.identifier)
        table.separatorStyle = .none
        table.allowsSelection = false
        table.showsVerticalScrollIndicator = false
        table.contentInsetAdjustmentBehavior = .never
        table.estimatedRowHeight = 0
        table.scrollsToTop = false
        table.currentPage = page
        return table
    }

    func updateUIView(_ table: MushafTableView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        table.backgroundColor = UIColor(hex: colors.background)
        for case let cell as PageCell in table.visibleCells { coordinator.configure(cell) }
        if table.currentPage != page {
            table.currentPage = page
            table.revealCurrentPage()
        }
        coordinator.setAutoScroll(autoScrollSpeed, in: table)
    }

    static func dismantleUIView(_ table: MushafTableView, coordinator: Coordinator) {
        coordinator.setAutoScroll(nil, in: table)
    }

    final class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        var parent: MushafScroll
        private var displayLink: CADisplayLink?
        private weak var table: MushafTableView?
        private var speed = 0.0
        /// Scroll offsets snap to pixels, so the exact position is kept here.
        private var offset = 0.0

        init(_ parent: MushafScroll) { self.parent = parent }

        func tableView(_ table: UITableView, numberOfRowsInSection section: Int) -> Int { QuranIndex.pageCount }

        func tableView(_ table: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
            PageCell.height(forWidth: table.bounds.width)
        }

        func tableView(_ table: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = table.dequeueReusableCell(withIdentifier: PageCell.identifier, for: indexPath)
            if let cell = cell as? PageCell {
                cell.pageView.show(page: indexPath.row + 1)
                configure(cell)
            }
            return cell
        }

        func configure(_ cell: PageCell) {
            cell.update(colors: parent.colors, highlightedVerse: parent.highlightedVerse)
            cell.pageView.onTap = { [weak self] in self?.parent.actions.tapped($0) }
            cell.pageView.onLongPress = { [weak self] in self?.parent.actions.longPressed($0) }
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard let table = scrollView as? MushafTableView, table.isPositioned else { return }
            let middle = CGPoint(x: 1, y: table.contentOffset.y + table.bounds.height / 2)
            guard let row = table.indexPathForRow(at: middle)?.row, row + 1 != table.currentPage else { return }
            table.currentPage = row + 1
            parent.actions.pageChanged(row + 1)
        }

        // MARK: Automatic scrolling

        func setAutoScroll(_ newSpeed: Double?, in table: MushafTableView) {
            guard let newSpeed else {
                displayLink?.invalidate()
                displayLink = nil
                return
            }
            speed = newSpeed
            self.table = table
            guard displayLink == nil else { return }
            offset = table.contentOffset.y
            // The proxy breaks the cycle between the display link and this object.
            let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.step))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        fileprivate func step(_ link: CADisplayLink) {
            guard let table else { return }
            // A finger on the page holds it still.
            if table.isTracking || table.isDecelerating || table.isDragging {
                offset = table.contentOffset.y
                return
            }
            let end = max(0, table.contentSize.height - table.bounds.height)
            offset = min(end, offset + speed * min(0.1, link.targetTimestamp - link.timestamp))
            table.contentOffset.y = offset
            if offset >= end {
                setAutoScroll(nil, in: table)
                parent.autoScrollEnded()
            }
        }
    }

    private final class DisplayLinkProxy {
        private weak var target: Coordinator?
        init(_ target: Coordinator) { self.target = target }

        @objc func step(_ link: CADisplayLink) {
            if let target { target.step(link) } else { link.invalidate() }
        }
    }
}

final class MushafTableView: UITableView {
    var currentPage = 1
    private(set) var isPositioned = false
    private var positionedWidth: CGFloat = 0

    override func layoutSubviews() {
        // Row heights depend on the width, so keep the same page after a change.
        if bounds.width > 1, abs(positionedWidth - bounds.width) > 0.5 {
            positionedWidth = bounds.width
            isPositioned = false
            reloadData()
            super.layoutSubviews()
            revealCurrentPage()
            isPositioned = true
            return
        }
        super.layoutSubviews()
    }

    func revealCurrentPage() {
        guard numberOfRows(inSection: 0) >= currentPage else { return }
        scrollToRow(at: IndexPath(row: currentPage - 1, section: 0), at: .top, animated: false)
    }
}

final class PageCell: UITableViewCell {
    static let identifier = "page"
    private static let footerHeight: CGFloat = 34

    let pageView = MushafPageView(appearance: .init(colors: Palette.pearl.page, mode: .fillWidth))
    private let numberLabel = UILabel()
    private let leadingRule = UIView()
    private let trailingRule = UIView()

    static func height(forWidth width: CGFloat) -> CGFloat {
        PageLayout.scrollingHeight(forWidth: max(1, width)) + footerHeight
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        numberLabel.font = UIFont(name: "Tajawal-Bold", size: 14)
        numberLabel.textAlignment = .center
        numberLabel.isAccessibilityElement = false
        [pageView, leadingRule, trailingRule, numberLabel].forEach(contentView.addSubview)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(colors: Palette.PageColors, highlightedVerse: VerseKey?) {
        pageView.update(appearance: .init(colors: colors, mode: .fillWidth), highlightedVerse: highlightedVerse)
        backgroundColor = UIColor(hex: colors.background)
        contentView.backgroundColor = backgroundColor
        numberLabel.text = pageView.pageNumber.arabic
        numberLabel.textColor = UIColor(hex: colors.frameTitle)
        leadingRule.backgroundColor = UIColor(hex: colors.framePrimary, alpha: 0.45)
        trailingRule.backgroundColor = leadingRule.backgroundColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let pageHeight = bounds.height - Self.footerHeight
        pageView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: pageHeight)
        let middle = pageHeight + Self.footerHeight / 2
        numberLabel.frame = CGRect(x: bounds.midX - 30, y: pageHeight, width: 60, height: Self.footerHeight)
        let ruleWidth = max(0, bounds.width / 2 - 54)
        leadingRule.frame = CGRect(x: 20, y: middle, width: ruleWidth, height: 1)
        trailingRule.frame = CGRect(x: bounds.width - 20 - ruleWidth, y: middle, width: ruleWidth, height: 1)
    }
}
