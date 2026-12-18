import SwiftUI

/// Tafsir of one verse, with steps to its neighbours.
struct TafsirView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.palette) private var palette
    @State private var verse: VerseKey
    /// Long entries are split so the list only lays out what is on screen.
    @State private var paragraphs: [String]?

    private struct Request: Hashable {
        let verse: VerseKey
        let book: TafsirBook
    }

    init(start: VerseKey) { _verse = State(initialValue: start) }

    var body: some View {
        @Bindable var settings = settings
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    Text(ContentStore.shared.text(of: verse) ?? "")
                        .font(.quranic(21))
                        .lineSpacing(9)
                        .card()
                        .id("top")
                    if let paragraphs {
                        if paragraphs.isEmpty {
                            EmptyMessage(icon: "text.book.closed", title: "لا يوجد تفسير لهذه الآية في هذا الكتاب")
                        }
                        ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                            Text(paragraph)
                                .font(.tajawal(18 * settings.studyTextScale))
                                .lineSpacing(9)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(30)
                    }
                }
                .padding(20)
            }
            .onChange(of: verse) { proxy.scrollTo("top", anchor: .top) }
        }
        .safeAreaInset(edge: .top, spacing: 0) { books }
        .safeAreaInset(edge: .bottom, spacing: 0) { steps }
        .task(id: Request(verse: verse, book: settings.tafsirBook)) { await load() }
        .navigationTitle(VerseReference(verse: verse, page: 0).title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("حجم الخط", systemImage: "textformat.size") {
                    Picker("حجم الخط", selection: $settings.studyTextScale) {
                        Text("صغير").tag(0.88)
                        Text("متوسط").tag(1.0)
                        Text("كبير").tag(1.2)
                        Text("كبير جدًا").tag(1.45)
                    }
                }
            }
        }
        .screenStyle(palette)
    }

    private var books: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(TafsirBook.all) { book in
                    let isSelected = settings.tafsirBook == book
                    Button(book.name) { settings.tafsirBook = book }
                        .font(.tajawal(15, bold: isSelected))
                        .foregroundStyle(isSelected ? palette.onStrong : palette.text)
                        .padding(.horizontal, 15)
                        .frame(height: 36)
                        .background(isSelected ? palette.strong : palette.accentSoft, in: .capsule)
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
        }
        .scrollIndicators(.hidden)
        .background(palette.bar)
    }

    private var steps: some View {
        HStack {
            step("الآية السابقة", "chevron.backward", to: QuranIndex.verse(before: verse))
            Spacer()
            step("الآية التالية", "chevron.forward", to: QuranIndex.verse(after: verse), iconLast: true)
        }
        .font(.tajawal(16, bold: true))
        .padding(.horizontal, 20)
        .frame(height: 50)
        .background { palette.bar.ignoresSafeArea(edges: .bottom) }
    }

    private func step(_ title: String, _ icon: String, to target: VerseKey?, iconLast: Bool = false) -> some View {
        Button { if let target { verse = target } } label: {
            HStack(spacing: 6) {
                if !iconLast { Image(systemName: icon) }
                Text(title)
                if iconLast { Image(systemName: icon) }
            }
            .frame(minHeight: 44)
        }
        .disabled(target == nil)
    }

    private func load() async {
        let verse = verse
        let book = settings.tafsirBook
        let loaded = await Task.detached { () -> [String] in
            let text = ContentStore.shared.tafsir(book, for: verse) ?? ""
            return text.split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .flatMap(Self.chunks)
        }.value
        if !Task.isCancelled { paragraphs = loaded }
    }

    /// Splits very long paragraphs at sentence ends. Some entries run to tens of
    /// thousands of characters without a line break.
    private nonisolated static func chunks(_ paragraph: String) -> [String] {
        let limit = 900
        guard paragraph.count > limit else { return [paragraph] }
        var result: [String] = []
        var current = ""
        for sentence in paragraph.split(separator: ".", omittingEmptySubsequences: false) {
            if !current.isEmpty { current += "." }
            current += sentence
            if current.count >= limit {
                result.append(current + ".")
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { result.append(rest) }
        return result.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

struct TranslationView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.palette) private var palette
    let verse: VerseKey

    var body: some View {
        let translation = ContentStore.shared.translation(of: verse)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let translation {
                    Text(translation.text).font(.system(size: 19 * settings.studyTextScale, design: .serif)).lineSpacing(6)
                    if !translation.footnotes.isEmpty {
                        Divider()
                        Text("Footnotes").font(.headline).foregroundStyle(palette.accent)
                        Text(translation.footnotes).font(.system(size: 15 * settings.studyTextScale, design: .serif))
                            .foregroundStyle(palette.muted)
                            .lineSpacing(5)
                    }
                    Text("Hilali & Khan").font(.footnote).foregroundStyle(palette.muted)
                }
            }
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, .leftToRight)
            .padding(22)
        }
        .overlay {
            if translation == nil { EmptyMessage(icon: "character.bubble", title: "لا توجد ترجمة لهذه الآية") }
        }
        .navigationTitle("الترجمة الإنجليزية")
        .screenStyle(palette)
    }
}

struct RevelationReasonsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.palette) private var palette
    let verse: VerseKey

    var body: some View {
        let entries = ContentStore.shared.revelationReasons(for: verse)
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                    Text(entry)
                        .font(.tajawal(18 * settings.studyTextScale))
                        .lineSpacing(9)
                        .textSelection(.enabled)
                        .card()
                }
            }
            .padding(20)
        }
        .navigationTitle("أسباب النزول")
        .screenStyle(palette)
    }
}

struct SimilarVersesView: View {
    @Environment(\.palette) private var palette
    let verse: VerseKey
    let open: (VerseReference) -> Void

    var body: some View {
        let matches = ContentStore.shared.similarVerses(to: verse)
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(matches) { match in
                    Button { open(match.reference) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(match.text).font(.quranic(20)).lineSpacing(8).multilineTextAlignment(.leading)
                            HStack {
                                Text("\(match.reference.title) · ص \(match.reference.page.arabic)")
                                    .font(.tajawal(15, bold: true))
                                    .foregroundStyle(palette.accent)
                                Spacer()
                                Text("درجة التشابه: \(match.score.arabic)").font(.tajawal(13)).foregroundStyle(palette.muted)
                            }
                        }
                        .card()
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(20)
        }
        .navigationTitle("الآيات المتشابهة")
        .screenStyle(palette)
    }
}
