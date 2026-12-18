import SwiftUI

struct HomeView: View {
    private enum Destination: Hashable { case khatmah, about }
    private enum Sheet: String, Identifiable {
        case index, search, bookmarks, whatsNew
        var id: String { rawValue }
    }

    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(BookmarkStore.self) private var bookmarks
    @Environment(KhatmahStore.self) private var khatmah
    @Environment(\.palette) private var palette
    @State private var sheet: Sheet?
    @State private var showsKhatmah = false
    @State private var showsAbout = false

    static let whatsNewVersion = "2.0"

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 270)
                    .padding(.top, 22)
                    .accessibilityLabel("مصحف بيان")

                Text("رفيقك اليومي لقراءة القرآن الكريم بتدبر وطمأنينة")
                    .font(.tajawal(16))
                    .foregroundStyle(palette.muted)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 4)

                ContinueReadingCard(page: settings.lastPage) { model.openReader(page: settings.lastPage) }

                NavigationLink(value: Destination.khatmah) { KhatmahCard(store: khatmah) }
                    .buttonStyle(PressableStyle())

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                    tile("من البداية", "الفاتحة", icon: "book") { model.openReader(page: 1) }
                    tile("الفهرس", "السور والأجزاء", icon: "list.bullet") { sheet = .index }
                    tile("البحث", "في نص الآيات", icon: "magnifyingglass") { sheet = .search }
                    tile("الفواصل", bookmarkCount, icon: "bookmark") { sheet = .bookmarks }
                }

                NavigationLink(value: Destination.about) {
                    Text("عن التطبيق").font(.tajawal(15)).underline().padding(14)
                }
                .foregroundStyle(palette.muted)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background {
            ZStack {
                palette.background
                StarPattern().mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center))
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(palette.text)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Destination.self) { destination in
            switch destination {
            case .khatmah: KhatmahView()
            case .about: AboutView()
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .index: IndexView { open($0) }
            case .search: SearchView { open($0.page, $0.verse) }
            case .bookmarks: BookmarksView { open($0.page, $0.verse) }
            case .whatsNew: WhatsNewView()
            }
        }
        .navigationDestination(isPresented: $showsKhatmah) { KhatmahView() }
        .navigationDestination(isPresented: $showsAbout) { AboutView() }
        .task {
            #if DEBUG
            if let screen = model.launchScreen {
                model.launchScreen = nil
                switch screen {
                case "index": sheet = .index
                case "search": sheet = .search
                case "bookmarks": sheet = .bookmarks
                case "khatmah": showsKhatmah = true
                case "about": showsAbout = true
                default: break
                }
                return
            }
            #endif
            // Presenting during the first layout pass is ignored, so wait a moment.
            try? await Task.sleep(for: .milliseconds(450))
            guard settings.seenVersion != Self.whatsNewVersion, model.readerPage == nil else { return }
            settings.seenVersion = Self.whatsNewVersion
            sheet = .whatsNew
        }
    }

    private var bookmarkCount: String {
        bookmarks.items.isEmpty ? "لا فواصل بعد" : "المحفوظ: \(bookmarks.items.count.arabic)"
    }

    private func open(_ page: Int, _ verse: VerseKey? = nil) {
        sheet = nil
        model.openReader(page: page, verse: verse)
    }

    private func tile(_ title: String, _ detail: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(palette.accent)
                    .frame(width: 42, height: 42)
                    .background(palette.accentSoft, in: .rect(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.tajawal(17, bold: true))
                    Text(detail).font(.tajawal(13)).foregroundStyle(palette.muted)
                }
            }
            .card(padding: 15)
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct ContinueReadingCard: View {
    @Environment(\.palette) private var palette
    let page: Int
    let action: () -> Void

    var body: some View {
        let content = ContentStore.shared.page(page)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("متابعة القراءة", systemImage: "book.pages")
                    Spacer()
                    Text(content?.juzTitle ?? "").font(.quranic(14))
                }
                .font(.tajawal(15))
                .opacity(0.85)

                VStack(alignment: .leading, spacing: 4) {
                    Text(content?.headerTitle ?? "")
                        .font(.quranic(25))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("صفحة \(page.arabic) · \(ContentStore.shared.hizbLabel(forPage: page))")
                        .font(.tajawal(15))
                        .opacity(0.85)
                }

                ProgressView(value: Double(page), total: Double(QuranIndex.pageCount))
                    .tint(Color(hex: 0xD6B36A))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(palette.onStrong)
            .padding(20)
            .background {
                ZStack {
                    LinearGradient(
                        colors: [palette.strong, palette.strongEnd], startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    StarPattern().opacity(0.9)
                }
            }
            .clipShape(.rect(cornerRadius: 26, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Color(hex: 0xD6B36A, opacity: 0.55))
            }
            .shadow(color: palette.strongEnd.opacity(palette.isNight ? 0 : 0.25), radius: 16, y: 8)
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct KhatmahCard: View {
    @Environment(\.palette) private var palette
    let store: KhatmahStore

    var body: some View {
        let summary = store.summary
        HStack(spacing: 16) {
            ZStack {
                ProgressRing(progress: summary.progress)
                if store.state.isActive {
                    Text("\(summary.percent.arabic)٪").font(.tajawal(15, bold: true))
                } else {
                    Image(systemName: "plus").font(.system(size: 18, weight: .semibold)).foregroundStyle(palette.accent)
                }
            }
            .frame(width: 66, height: 66)

            VStack(alignment: .leading, spacing: 4) {
                Text(store.state.isActive ? "ختمتك الحالية" : "ابدأ ختمة").font(.tajawal(18, bold: true))
                Text(detail(summary)).font(.tajawal(14)).foregroundStyle(palette.muted)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(palette.accent)
        }
        .card(padding: 15)
        .accessibilityElement(children: .combine)
    }

    private func detail(_ summary: KhatmahSummary) -> String {
        guard store.state.isActive else { return "وردٌ يومي مع تذكير يناسبك" }
        if summary.isTodayComplete { return "أكملت ورد اليوم، تقبّل الله" }
        return "ورد اليوم: \(summary.todayPages.arabic) من \(summary.dailyGoal.arabic) صفحة"
    }
}
