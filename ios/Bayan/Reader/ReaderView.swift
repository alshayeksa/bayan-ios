import SwiftUI

struct ReaderView: View {
    private enum Sheet: Identifiable {
        case index, search, bookmarks, appearance
        case verse(VerseReference)

        var id: String {
            switch self {
            case .index: return "index"
            case .search: return "search"
            case .bookmarks: return "bookmarks"
            case .appearance: return "appearance"
            case .verse(let reference): return "verse-" + reference.verse.text
            }
        }
    }

    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(BookmarkStore.self) private var bookmarks
    @Environment(RecitationPlayer.self) private var player
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page: Int
    @State private var selectedVerse: VerseKey?
    @State private var isImmersive = false
    @State private var isAutoScrolling = false
    @State private var sheet: Sheet?
    @State private var toast: String?
    @State private var showsHint = false

    private static let hintLimit = 5

    init(destination: AppModel.ReaderDestination) {
        _page = State(initialValue: destination.page)
        _selectedVerse = State(initialValue: destination.verse)
        if destination.showsActions, let verse = destination.verse {
            _sheet = State(initialValue: .verse(VerseReference(verse: verse, page: destination.page)))
        }
    }

    private var content: MushafPage? { MushafLibrary.shared.page(page)?.page }
    private var highlightedVerse: VerseKey? { player.activeVerse ?? selectedVerse }

    private var actions: MushafActions {
        MushafActions(
            pageChanged: { page = $0 },
            tapped: { reference in
                showsHint = false
                selectedVerse = selectedVerse == reference.verse ? nil : reference.verse
            },
            longPressed: { reference in
                showsHint = false
                selectedVerse = reference.verse
                sheet = .verse(reference)
            },
            doubleTapped: { withAnimation(.easeInOut(duration: 0.25)) { isImmersive.toggle() } }
        )
    }

    var body: some View {
        GeometryReader { geometry in
            let isLandscape = geometry.size.width > geometry.size.height
            ZStack {
                Color(uiColor: UIColor(hex: palette.page.background)).ignoresSafeArea()
                if isLandscape { landscape } else { portrait }
            }
            .overlay(alignment: playerIsAtTop && !isLandscape ? .top : .bottom) {
                playerBar(isLandscape: isLandscape)
            }
            .overlay(alignment: .top) { messages(isLandscape: isLandscape) }
            .statusBarHidden(isLandscape || isImmersive)
            .persistentSystemOverlays(isLandscape || isImmersive ? .hidden : .automatic)
            .onChange(of: isLandscape) { _, isLandscape in if !isLandscape { isAutoScrolling = false } }
        }
        .foregroundStyle(palette.text)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheet, content: sheetContent)
        .onAppear(perform: appeared)
        .onDisappear(perform: disappeared)
        .onChange(of: page) {
            settings.lastPage = page
            MushafLibrary.shared.preload(around: page)
        }
        .onChange(of: model.readerPage) { _, destination in
            // A link opened while reading moves this reader instead of stacking another.
            if let destination { go(to: destination.page, verse: destination.verse) }
        }
        .onChange(of: player.activeVerse) { _, verse in follow(verse) }
        .onChange(of: isAutoScrolling) { UIApplication.shared.isIdleTimerDisabled = isAutoScrolling }
        .alert(
            "تعذر التشغيل",
            isPresented: Binding(get: { player.errorMessage != nil }, set: { if !$0 { player.dismissError() } })
        ) {
            Button("حسنًا") {}
        } message: {
            Text(player.errorMessage ?? "")
        }
    }

    // MARK: - Layouts

    private var portrait: some View {
        VStack(spacing: 0) {
            if !isImmersive { topBar.transition(.move(edge: .top).combined(with: .opacity)) }
            MushafPager(page: page, colors: palette.page, highlightedVerse: highlightedVerse, actions: actions)
                // SwiftUI hands its right-to-left direction to UIKit, which would mirror the pager's
                // inner scroll view and put the next page on the right. The pager places pages itself.
                .environment(\.layoutDirection, .leftToRight)
            if !isImmersive { bottomBar.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
    }

    private var landscape: some View {
        MushafScroll(
            page: page, colors: palette.page, highlightedVerse: highlightedVerse,
            autoScrollSpeed: isAutoScrolling ? settings.scrollSpeed.pointsPerSecond : nil,
            actions: actions, autoScrollEnded: { isAutoScrolling = false }
        )
        .ignoresSafeArea(edges: .vertical)
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 8) {
                Button(settings.scrollSpeed.title) { settings.scrollSpeed = settings.scrollSpeed.next }
                    .accessibilityLabel("سرعة التمرير: \(settings.scrollSpeed.title)")
                Divider().frame(height: 20)
                Button { isAutoScrolling.toggle() } label: {
                    Label(
                        isAutoScrolling ? "إيقاف" : "تمرير", systemImage: isAutoScrolling ? "pause.fill" : "play.fill"
                    )
                }
                .accessibilityLabel(isAutoScrolling ? "إيقاف التمرير التلقائي" : "تشغيل التمرير التلقائي")
            }
            .font(.tajawal(15, bold: true))
            .padding(.horizontal, 16)
            .frame(height: 44)
            .background(.regularMaterial, in: .capsule)
            .overlay { Capsule().strokeBorder(palette.border) }
            .padding(12)
        }
    }

    private var topBar: some View {
        HStack(spacing: 4) {
            Button { dismiss() } label: { CircleIcon(systemName: "house", compact: true) }
                .accessibilityLabel("الرئيسية")
            HStack(spacing: 8) {
                Text(content?.headerTitle ?? "").font(.quranic(17)).lineLimit(1).minimumScaleFactor(0.55)
                Circle().fill(palette.muted.opacity(0.6)).frame(width: 3, height: 3)
                Text(content?.juzTitle ?? "").font(.quranic(13)).foregroundStyle(palette.muted)
                    .lineLimit(1).fixedSize()
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            Menu {
                Button("الفهرس والانتقال", systemImage: "list.bullet") { sheet = .index }
                Button("بحث الآيات", systemImage: "magnifyingglass") { sheet = .search }
                Button("الفواصل", systemImage: "bookmark") { sheet = .bookmarks }
                Divider()
                Button("حفظ فاصل لهذه الصفحة", systemImage: "bookmark.fill", action: bookmarkPage)
                Button("مظهر القراءة", systemImage: "paintpalette") { sheet = .appearance }
            } label: {
                CircleIcon(systemName: "line.3.horizontal", compact: true)
            }
            .accessibilityLabel("قائمة القارئ")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 1)
        .background { palette.bar.ignoresSafeArea(edges: .top) }
        .overlay(alignment: .bottom) { palette.border.frame(height: 1) }
    }

    private var bottomBar: some View {
        ZStack {
            OpenMushafIcon(page: page)
            HStack(spacing: 2) {
                Text(ContentStore.shared.hizbLabel(forPage: page))
                    .font(.quranic(13))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: 130, alignment: .leading)
                Spacer()
                Button(action: toggleNight) { CircleIcon(systemName: palette.isNight ? "sun.max" : "moon", compact: true) }
                    .accessibilityLabel(palette.isNight ? "الوضع النهاري" : "الوضع الليلي")
                Button { withAnimation(.easeInOut(duration: 0.25)) { isImmersive = true } } label: {
                    CircleIcon(systemName: "arrow.up.left.and.arrow.down.right", compact: true)
                }
                .accessibilityLabel("القراءة الكاملة")
                .accessibilityHint("للخروج انقر مرتين على الصفحة")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 1)
        .background { palette.bar.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { palette.border.frame(height: 1) }
    }

    // MARK: - Overlays

    /// The bar keeps to the half of the page that is not being recited.
    private var playerIsAtTop: Bool {
        guard let verse = player.activeVerse, let content, let line = content.firstLine(of: verse) else { return false }
        return line > (content.lines.count + 1) / 2
    }

    @ViewBuilder
    private func playerBar(isLandscape: Bool) -> some View {
        if player.status != .idle {
            PlayerBar { reference in sheet = .verse(reference) }
                .padding(.horizontal, 14)
                .padding(.vertical, isLandscape || isImmersive ? 12 : 62)
                .frame(maxWidth: isLandscape ? 420 : 560)
                .frame(maxWidth: .infinity, alignment: isLandscape ? .leading : .center)
                .transition(.opacity)
                .animation(reduceMotion ? nil : .spring(duration: 0.4), value: playerIsAtTop)
        }
    }

    @ViewBuilder
    private func messages(isLandscape: Bool) -> some View {
        let message = toast ?? (showsHint ? "اضغط على الآية مطولًا للتلاوة والتفسير، وانقر مرتين لملء الشاشة" : nil)
        if let message {
            Text(message)
                .font(.tajawal(15, bold: true))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.regularMaterial, in: .rect(cornerRadius: 18, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(palette.border) }
                .padding(.horizontal, 24)
                .padding(.top, isLandscape || isImmersive ? 14 : 64)
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .index: IndexView { go(to: $0) }
        case .search: SearchView { go(to: $0.page, verse: $0.verse) }
        case .bookmarks: BookmarksView { go(to: $0.page, verse: $0.verse) }
        case .appearance: ReadingAppearanceView()
        case .verse(let reference):
            VerseActionsView(reference: reference, open: { go(to: $0.page, verse: $0.verse) }, saved: bookmark)
        }
    }

    // MARK: - Actions

    private func appeared() {
        AppDelegate.allowsLandscape = true
        settings.lastPage = page
        MushafLibrary.shared.preload(around: page)
        guard settings.verseHintCount < Self.hintLimit else { return }
        settings.verseHintCount += 1
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation { showsHint = true }
            UIAccessibility.post(notification: .announcement, argument: "اضغط على الآية مطولًا للتلاوة والتفسير")
            try? await Task.sleep(for: .seconds(4))
            withAnimation { showsHint = false }
        }
    }

    private func disappeared() {
        AppDelegate.allowsLandscape = false
        UIApplication.shared.isIdleTimerDisabled = false
        player.stop()
    }

    private func go(to page: Int, verse: VerseKey? = nil) {
        sheet = nil
        self.page = QuranIndex.clampPage(page)
        selectedVerse = verse
    }

    /// Turns the page when the recitation leaves it.
    private func follow(_ verse: VerseKey?) {
        guard let verse else { return }
        selectedVerse = verse
        guard content?.firstLine(of: verse) == nil, let target = ContentStore.shared.pageNumber(of: verse) else { return }
        page = target
    }

    private func toggleNight() {
        withAnimation { settings.appearance = palette.isNight ? .light : .dark }
    }

    private func bookmarkPage() {
        guard let verse = content?.firstVerse else { return }
        bookmark(VerseReference(verse: verse, page: page))
    }

    private func bookmark(_ reference: VerseReference) {
        bookmarks.add(reference)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let message = "حُفظ الفاصل عند \(reference.title)"
        withAnimation(.spring(duration: 0.35)) { toast = message }
        UIAccessibility.post(notification: .announcement, argument: message)
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            withAnimation { if toast == message { toast = nil } }
        }
    }
}

private struct PlayerBar: View {
    @Environment(AppSettings.self) private var settings
    @Environment(RecitationPlayer.self) private var player
    @Environment(\.palette) private var palette
    let showActions: (VerseReference) -> Void

    var body: some View {
        HStack(spacing: 2) {
            if let verse = player.verse {
                let reference = VerseReference(
                    verse: verse, page: ContentStore.shared.pageNumber(of: verse) ?? settings.lastPage
                )
                Button { showActions(reference) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(reference.title).font(.tajawal(16, bold: true)).lineLimit(1)
                        Text(settings.reciter.name).font(.tajawal(13)).foregroundStyle(palette.muted).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .accessibilityHint("خيارات الآية")
            }
            // Transport symbols point the way media controls do in every language.
            control("backward.fill", "الآية السابقة") { player.previous() }
            control(player.status == .paused ? "play.fill" : "pause.fill", player.status == .paused ? "متابعة" : "إيقاف مؤقت") {
                player.togglePause()
            }
            .overlay {
                if player.status == .loading { ProgressView().allowsHitTesting(false) }
            }
            control("forward.fill", "الآية التالية") { player.next() }
            control("xmark", "إنهاء التلاوة") { withAnimation { player.stop() } }
        }
        .buttonStyle(.plain)
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 7)
        .background(.regularMaterial, in: .rect(cornerRadius: 22, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.accent.opacity(0.6)) }
        .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
    }

    private func control(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .opacity(player.status == .loading && icon == "pause.fill" ? 0 : 1)
                .frame(width: 42, height: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(label)
    }
}

struct ReadingAppearanceView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.palette) private var palette

    var body: some View {
        @Bindable var settings = settings
        VStack(alignment: .leading, spacing: 22) {
            Text("مظهر القراءة").font(.tajawal(21, bold: true)).frame(maxWidth: .infinity)
            Picker("الإضاءة", selection: $settings.appearance) {
                ForEach(Appearance.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack(spacing: 12) {
                ForEach(ReadingTheme.allCases) { theme in swatch(theme) }
            }
            if palette.isNight {
                Text("يظهر لون الصفحة في الوضع النهاري.").font(.tajawal(14)).foregroundStyle(palette.muted)
            }
        }
        .padding(24)
        .frame(maxHeight: .infinity, alignment: .top)
        .foregroundStyle(palette.text)
        .presentationDetents([.height(320)])
        .presentationBackground(palette.background)
        .presentationDragIndicator(.visible)
    }

    private func swatch(_ theme: ReadingTheme) -> some View {
        let colors = Palette.make(theme: theme, isNight: false)
        let isSelected = settings.theme == theme
        return Button { withAnimation { settings.theme = theme } } label: {
            VStack(spacing: 10) {
                VStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(Color(hex: colors.page.ink).opacity(0.65)).frame(height: 3)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 72)
                .background(
                    Color(hex: colors.page.background), in: .rect(cornerRadius: 16, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(isSelected ? palette.accent : palette.border, lineWidth: isSelected ? 2.5 : 1)
                }
                Text(theme.title).font(.tajawal(15, bold: isSelected))
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
