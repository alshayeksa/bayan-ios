import SwiftUI
import UIKit

/// Callbacks shared by both ways of showing the mushaf.
struct MushafActions {
    var pageChanged: (Int) -> Void
    var tapped: (VerseReference) -> Void
    var longPressed: (VerseReference) -> Void
    var doubleTapped: () -> Void
}

/// One page per screen, turned like a printed mushaf: the next page is on the left.
struct MushafPager: UIViewControllerRepresentable {
    let page: Int
    let colors: Palette.PageColors
    let highlightedVerse: VerseKey?
    let actions: MushafActions

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let pager = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal)
        pager.dataSource = context.coordinator
        pager.delegate = context.coordinator
        // The direction is handled by the data source, whatever the interface language.
        pager.view.semanticContentAttribute = .forceLeftToRight
        pager.view.backgroundColor = UIColor(hex: colors.background)
        pager.setViewControllers([context.coordinator.controller(for: page)], direction: .forward, animated: false)
        return pager
    }

    func updateUIViewController(_ pager: UIPageViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        pager.view.backgroundColor = UIColor(hex: colors.background)
        coordinator.refreshVisiblePages()

        guard let current = (pager.viewControllers?.first as? PageController)?.page,
              current != page, !coordinator.isTurning else { return }
        let isNeighbour = abs(page - current) == 1
        coordinator.isTurning = isNeighbour
        pager.setViewControllers(
            [coordinator.controller(for: page)],
            // Later pages live on the left, which the pager calls "reverse".
            direction: page > current ? .reverse : .forward,
            animated: isNeighbour
        ) { _ in coordinator.turnEnded(pager) }
    }

    final class PageController: UIViewController {
        let page: Int
        let pageView: MushafPageView

        init(page: Int, appearance: MushafPageView.Appearance) {
            self.page = page
            pageView = MushafPageView(appearance: appearance)
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func loadView() { view = pageView }

        override func viewDidLoad() {
            super.viewDidLoad()
            pageView.show(page: page)
        }
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: MushafPager
        var isTurning = false
        /// Pages handed to the pager that may be on screen or next to it.
        private let controllers = NSHashTable<PageController>.weakObjects()

        init(_ parent: MushafPager) { self.parent = parent }

        func controller(for page: Int) -> PageController {
            let controller = PageController(page: page, appearance: .init(colors: parent.colors))
            configure(controller.pageView)
            controllers.add(controller)
            return controller
        }

        private func configure(_ view: MushafPageView) {
            view.update(appearance: .init(colors: parent.colors), highlightedVerse: parent.highlightedVerse)
            view.onTap = { [weak self] in self?.parent.actions.tapped($0) }
            view.onLongPress = { [weak self] in self?.parent.actions.longPressed($0) }
            view.onDoubleTap = { [weak self] in self?.parent.actions.doubleTapped() }
        }

        func refreshVisiblePages() { controllers.allObjects.forEach { configure($0.pageView) } }

        /// A page requested while another was still turning is applied now.
        func turnEnded(_ pager: UIPageViewController) {
            isTurning = false
            guard let shown = (pager.viewControllers?.first as? PageController)?.page, shown != parent.page else { return }
            DispatchQueue.main.async { [weak self, weak pager] in
                guard let self, let pager, !self.isTurning else { return }
                pager.setViewControllers([self.controller(for: self.parent.page)], direction: .forward, animated: false)
            }
        }

        private func neighbour(of controller: UIViewController, offset: Int) -> UIViewController? {
            guard let page = (controller as? PageController)?.page,
                  (1...QuranIndex.pageCount).contains(page + offset) else { return nil }
            return self.controller(for: page + offset)
        }

        func pageViewController(
            _ pager: UIPageViewController, viewControllerBefore controller: UIViewController
        ) -> UIViewController? { neighbour(of: controller, offset: 1) }

        func pageViewController(
            _ pager: UIPageViewController, viewControllerAfter controller: UIViewController
        ) -> UIViewController? { neighbour(of: controller, offset: -1) }

        func pageViewController(
            _ pager: UIPageViewController, willTransitionTo pending: [UIViewController]
        ) { isTurning = true }

        func pageViewController(
            _ pager: UIPageViewController, didFinishAnimating finished: Bool,
            previousViewControllers: [UIViewController], transitionCompleted completed: Bool
        ) {
            isTurning = false
            guard completed, let page = (pager.viewControllers?.first as? PageController)?.page else { return }
            parent.actions.pageChanged(page)
        }
    }
}
