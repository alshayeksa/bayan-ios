import SwiftUI

/// Surahs and juzs, with a page jump when the query is a number.
struct IndexView: View {
    private enum Section: String, CaseIterable, Identifiable {
        case surahs = "السور"
        case juzs = "الأجزاء"
        var id: String { rawValue }
    }

    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var section = Section.surahs
    @State private var query = ""
    let open: (Int) -> Void

    private var surahs: [QuranIndex.Surah] {
        let wanted = ArabicSearch.normalize(query)
        return wanted.isEmpty
            ? QuranIndex.surahs
            : QuranIndex.surahs.filter { ArabicSearch.normalize($0.name).contains(wanted) }
    }

    private var requestedPage: Int? {
        query.parsedNumber.flatMap { (1...QuranIndex.pageCount).contains($0) ? $0 : nil }
    }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if let requestedPage {
                        Button { open(requestedPage) } label: {
                            Label("الانتقال إلى الصفحة \(requestedPage.arabic)", systemImage: "arrow.turn.down.left")
                                .font(.tajawal(17, bold: true))
                        }
                    } else if section == .surahs {
                        ForEach(surahs) { surah in
                            row(
                                number: surah.number, title: "سورة \(surah.name)", font: .tajawal(18, bold: true),
                                detail: "الآيات: \(surah.verseCount.arabic)", page: surah.startPage
                            )
                        }
                    } else {
                        ForEach(QuranIndex.juzs) { juz in
                            row(
                                number: juz.number, title: juz.title, font: .quranic(18),
                                detail: VerseReference(verse: juz.start, page: juz.startPage).title, page: juz.startPage
                            )
                        }
                    }
                }
                .listRowBackground(palette.background)
                .listRowSeparatorTint(palette.border.opacity(0.7))
            }
            .listStyle(.plain)
            .overlay {
                if section == .surahs, surahs.isEmpty, requestedPage == nil {
                    EmptyMessage(icon: "text.magnifyingglass", title: "لا توجد سورة بهذا الاسم")
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                Picker("عرض", selection: $section) {
                    ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(palette.background)
            }
            .searchable(
                text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "اسم السورة أو رقم الصفحة"
            )
            .onChange(of: query) { if !query.isEmpty { section = .surahs } }
            .navigationTitle("الفهرس")
            .toolbar { CloseToolbar { dismiss() } }
            .screenStyle(palette)
        }
    }

    private func row(number: Int, title: String, font: Font, detail: String, page: Int) -> some View {
        Button { open(page) } label: {
            HStack(spacing: 14) {
                Text(number.arabic)
                    .font(.tajawal(14, bold: true))
                    .minimumScaleFactor(0.7)
                    .frame(width: 40, height: 40)
                    .background { VerseBadge().fill(palette.accentSoft) }
                    .overlay { VerseBadge().stroke(palette.accent.opacity(0.6), lineWidth: 1) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(font)
                    Text(detail).font(.tajawal(13)).foregroundStyle(palette.muted)
                }
                Spacer()
                Text("ص \(page.arabic)").font(.tajawal(15)).foregroundStyle(palette.accent)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The eight-pointed star that frames numbers in the index.
struct VerseBadge: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.82
        var path = Path()
        path.addLines((0..<16).map { index in
            let radius = index.isMultiple(of: 2) ? outer : inner
            let angle = CGFloat(index) * .pi / 8
            return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        })
        path.closeSubpath()
        return path
    }
}

struct SearchView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [VerseSearchResult] = []
    /// The query `results` belong to, so "no results" never flashes while typing.
    @State private var answered = ""
    @State private var failed = false
    let open: (VerseReference) -> Void

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            List(results) { result in
                Button { open(result.reference) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(result.text).font(.quranic(20)).lineSpacing(6).lineLimit(3)
                        Text("\(result.reference.title) · ص \(result.reference.page.arabic)")
                            .font(.tajawal(14))
                            .foregroundStyle(palette.accent)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .listRowBackground(palette.background)
                .listRowSeparatorTint(palette.border.opacity(0.7))
            }
            .listStyle(.plain)
            .overlay { placeholder }
            .searchable(
                text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "اكتب جزءًا من الآية"
            )
            .autocorrectionDisabled()
            .task(id: trimmed) { await search() }
            .navigationTitle("بحث الآيات")
            .toolbar { CloseToolbar { dismiss() } }
            .screenStyle(palette)
        }
    }

    @ViewBuilder private var placeholder: some View {
        if trimmed.isEmpty {
            EmptyMessage(icon: "magnifyingglass", title: "ابحث في المصحف", detail: "يمكنك الكتابة بلا تشكيل.")
        } else if failed {
            EmptyMessage(icon: "exclamationmark.triangle", title: "تعذر البحث الآن")
        } else if results.isEmpty, answered == trimmed {
            EmptyMessage(icon: "text.magnifyingglass", title: "لا توجد نتائج", detail: "جرّب كلمة واحدة أو صياغة أخرى.")
        }
    }

    private func search() async {
        let wanted = trimmed
        guard !wanted.isEmpty else {
            results = []
            answered = ""
            return
        }
        // Wait for a pause in typing; a newer query cancels this task.
        try? await Task.sleep(for: .milliseconds(220))
        guard !Task.isCancelled else { return }
        let found = await Task.detached { try? ContentStore.shared.search(wanted) }.value
        guard !Task.isCancelled else { return }
        failed = found == nil
        results = found ?? []
        answered = wanted
    }
}

struct BookmarksView: View {
    @Environment(BookmarkStore.self) private var bookmarks
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    let open: (VerseReference) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(bookmarks.items) { bookmark in
                    Button { open(bookmark.reference) } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "bookmark.fill").foregroundStyle(palette.accent).padding(.top, 4)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(bookmark.reference.title) · ص \(bookmark.page.arabic)")
                                    .font(.tajawal(16, bold: true))
                                Text(ContentStore.shared.text(of: bookmark.verse) ?? "")
                                    .font(.quranic(17))
                                    .lineLimit(2)
                                    .foregroundStyle(palette.muted)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 6)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button("حذف", systemImage: "trash", role: .destructive) { remove(bookmark) }
                    }
                    .contextMenu {
                        Button("حذف الفاصل", systemImage: "trash", role: .destructive) { remove(bookmark) }
                    }
                    .listRowBackground(palette.background)
                    .listRowSeparatorTint(palette.border.opacity(0.7))
                }
            }
            .listStyle(.plain)
            .overlay {
                if bookmarks.items.isEmpty {
                    EmptyMessage(
                        icon: "bookmark", title: "لا توجد فواصل محفوظة",
                        detail: "اضغط على آية مطولًا ثم اختر «حفظ فاصل»."
                    )
                }
            }
            .navigationTitle("الفواصل المحفوظة")
            .toolbar { CloseToolbar { dismiss() } }
            .screenStyle(palette)
        }
    }

    private func remove(_ bookmark: Bookmark) { withAnimation { bookmarks.remove(bookmark.verse) } }
}
