import SwiftUI
import UIKit

/// Everything that can be done with one verse.
struct VerseActionsView: View {
    private enum Destination: Hashable { case tafsir, translation, reasons, similar, reciters }

    @Environment(AppSettings.self) private var settings
    @Environment(BookmarkStore.self) private var bookmarks
    @Environment(RecitationPlayer.self) private var player
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var path: [Destination] = []
    @State private var copied = false

    let reference: VerseReference
    let open: (VerseReference) -> Void
    let saved: (VerseReference) -> Void

    private var isCurrent: Bool { player.activeVerse == reference.verse }

    var body: some View {
        let store = ContentStore.shared
        let text = store.text(of: reference.verse) ?? ""
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    Text(text)
                        .font(.quranic(23))
                        .lineSpacing(10)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .card()
                    playback
                    VStack(spacing: 0) {
                        row("التفسير", settings.tafsirBook.name, "text.book.closed", to: .tafsir)
                        separator
                        row("الترجمة الإنجليزية", "Hilali & Khan", "character.bubble", to: .translation)
                        if !store.revelationReasons(for: reference.verse).isEmpty {
                            separator
                            row("أسباب النزول", nil, "clock.arrow.circlepath", to: .reasons)
                        }
                        if !store.similarVerses(to: reference.verse).isEmpty {
                            separator
                            row("الآيات المتشابهة", nil, "square.on.square", to: .similar)
                        }
                    }
                    .card(padding: 6)
                    quickActions
                }
                .padding(18)
            }
            .navigationTitle(reference.title)
            .toolbar { CloseToolbar { dismiss() } }
            .screenStyle(palette)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .tafsir: TafsirView(start: reference.verse)
                case .translation: TranslationView(verse: reference.verse)
                case .reasons: RevelationReasonsView(verse: reference.verse)
                case .similar: SimilarVersesView(verse: reference.verse, open: open)
                case .reciters: ReciterPicker()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var separator: some View { Divider().padding(.leading, 58) }

    // MARK: - Playback

    private var playback: some View {
        @Bindable var settings = settings
        return VStack(spacing: 14) {
            Button { player.toggle(reference.verse) } label: {
                if isCurrent, player.status == .loading {
                    ProgressView().tint(palette.onStrong)
                } else if isCurrent, player.status == .playing {
                    Label("إيقاف مؤقت", systemImage: "pause.fill")
                } else {
                    Label("استماع", systemImage: "play.fill")
                }
            }
            .buttonStyle(PrimaryButtonStyle())

            NavigationLink(value: Destination.reciters) {
                HStack {
                    Text("القارئ").foregroundStyle(palette.muted)
                    Spacer()
                    Text(settings.reciter.name).font(.tajawal(16, bold: true))
                    Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(palette.accent)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            HStack {
                Text("التكرار").foregroundStyle(palette.muted)
                Spacer()
                Picker("التكرار", selection: $settings.repeatMode) {
                    ForEach(RepeatMode.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
            }

            Toggle("متابعة الآيات التالية", isOn: $settings.continuousPlayback)
                .foregroundStyle(palette.muted)
                .tint(palette.strong)
        }
        .card()
        .onChange(of: settings.repeatMode) { player.repeatModeChanged() }
    }

    // MARK: - Other actions

    private func row(_ title: String, _ detail: String?, _ icon: String, to destination: Destination) -> some View {
        NavigationLink(value: destination) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 18)).foregroundStyle(palette.accent).frame(width: 32)
                Text(title).font(.tajawal(17, bold: true))
                Spacer()
                if let detail { Text(detail).font(.tajawal(14)).foregroundStyle(palette.muted) }
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(palette.accent)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
    }

    private var quickActions: some View {
        let shareText = ContentStore.shared.shareText(for: reference.verse) ?? ""
        return HStack(spacing: 10) {
            if bookmarks.contains(reference.verse) {
                Button { bookmarks.remove(reference.verse) } label: {
                    Label("إزالة الفاصل", systemImage: "bookmark.slash")
                }
            } else {
                Button {
                    dismiss()
                    saved(reference)
                } label: {
                    Label("حفظ فاصل", systemImage: "bookmark")
                }
            }
            Button {
                UIPasteboard.general.string = shareText
                withAnimation { copied = true }
            } label: {
                Label(copied ? "نُسخت" : "نسخ", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .sensoryFeedback(.success, trigger: copied)
            ShareLink(item: shareText) { Label("مشاركة", systemImage: "square.and.arrow.up") }
        }
        .labelStyle(StackedLabelStyle())
        .buttonStyle(SecondaryButtonStyle())
    }
}

private struct StackedLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 6) {
            configuration.icon.font(.system(size: 18))
            configuration.title.font(.tajawal(14, bold: true)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 10)
    }
}

private struct ReciterPicker: View {
    @Environment(AppSettings.self) private var settings
    @Environment(RecitationPlayer.self) private var player
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var reciters: [Reciter] {
        let wanted = ArabicSearch.normalize(query)
        return wanted.isEmpty ? Reciter.all : Reciter.all.filter { ArabicSearch.normalize($0.name).contains(wanted) }
    }

    var body: some View {
        List(reciters) { reciter in
            Button {
                settings.reciter = reciter
                player.reciterChanged()
                dismiss()
            } label: {
                HStack {
                    Text(reciter.name).font(.tajawal(17, bold: reciter == settings.reciter))
                    Spacer()
                    if reciter == settings.reciter {
                        Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(palette.accent)
                    }
                }
                .frame(minHeight: 36)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(reciter == settings.reciter ? .isSelected : [])
            .listRowBackground(palette.background)
            .listRowSeparatorTint(palette.border.opacity(0.7))
        }
        .listStyle(.plain)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "ابحث عن قارئ")
        .navigationTitle("اختر القارئ")
        .screenStyle(palette)
    }
}
