import SwiftUI

struct KhatmahView: View {
    @Environment(KhatmahStore.self) private var store
    @Environment(\.palette) private var palette
    @State private var showsEditor = false
    @State private var showsProgress = false
    @State private var confirmsDeletion = false
    @State private var celebrates = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let settings = store.state.settings, settings.active {
                    progressCard(settings)
                    todayCard
                    statistics
                    if store.remindersBlocked { blockedReminders }
                    HStack(spacing: 12) {
                        Button("تعديل الخطة") { showsEditor = true }.buttonStyle(SecondaryButtonStyle())
                        Button("حذف الختمة") { confirmsDeletion = true }
                            .buttonStyle(SecondaryButtonStyle(isDestructive: true))
                    }
                } else {
                    EmptyMessage(
                        icon: "moon.stars", title: "رحلة ختمتك المباركة",
                        detail: "اختر خطة تناسبك، وسنذكّرك بوردك في الوقت الذي تحدده."
                    )
                    Button("ابدأ ختمة جديدة") { showsEditor = true }.buttonStyle(PrimaryButtonStyle())
                }
                NavigationLink { KhatmahDuaView() } label: {
                    HStack {
                        Label("دعاء ختم القرآن", systemImage: "hands.sparkles").font(.tajawal(17, bold: true))
                        Spacer()
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold))
                            .foregroundStyle(palette.accent)
                    }
                    .card()
                }
                .buttonStyle(PressableStyle())
            }
            .padding(20)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("ختمة القرآن")
        .screenStyle(palette)
        .sheet(isPresented: $showsEditor) { KhatmahEditor(current: store.state.settings) }
        .sheet(isPresented: $showsProgress) {
            TodayProgressEditor(pages: store.summary.todayPages) { record($0) }
        }
        .alert("حذف الختمة", isPresented: $confirmsDeletion) {
            Button("الاستمرار فيها", role: .cancel) {}
            Button("حذف", role: .destructive) { withAnimation { store.cancel() } }
        } message: {
            Text("سيُحذف ما سجلته من قراءة في هذه الختمة.")
        }
        .alert("أكملت ورد اليوم", isPresented: $celebrates) {
            Button("الحمد لله") {}
        } message: {
            Text("ثبّتك الله وبارك في ختمتك.")
        }
        .sensoryFeedback(.success, trigger: celebrates) { _, isShown in isShown }
    }

    private func record(_ pages: Int) {
        if store.recordToday(pages: pages) { celebrates = true }
    }

    private func progressCard(_ settings: KhatmahState.Settings) -> some View {
        let summary = store.summary
        return VStack(spacing: 18) {
            ZStack {
                ProgressRing(progress: summary.progress, lineWidth: 14)
                VStack(spacing: 2) {
                    Text("\(summary.percent.arabic)٪").font(.tajawal(38, bold: true))
                    Text("\(summary.totalPages.arabic) من \(QuranIndex.pageCount.arabic) صفحة")
                        .font(.tajawal(14))
                        .foregroundStyle(palette.muted)
                }
            }
            .frame(width: 180, height: 180)
            .accessibilityElement(children: .combine)

            VStack(spacing: 10) {
                fact("الخطة", settings.planId.title)
                fact("الورد اليومي", "\(settings.pagesPerDay.arabic) صفحة")
                fact("التذكير", settings.reminderTime.title)
                if let finish = summary.expectedFinish { fact("الختم المتوقع", Self.dateText(finish)) }
            }
        }
        .frame(maxWidth: .infinity)
        .card()
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(palette.muted)
            Spacer()
            Text(value).font(.tajawal(16, bold: true))
        }
        .accessibilityElement(children: .combine)
    }

    private var todayCard: some View {
        let summary = store.summary
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ورد اليوم").font(.tajawal(18, bold: true))
                Spacer()
                if summary.isTodayComplete {
                    Label("مكتمل", systemImage: "checkmark.seal.fill")
                        .font(.tajawal(15, bold: true))
                        .foregroundStyle(palette.accent)
                }
            }
            ProgressView(value: min(1, Double(summary.todayPages) / Double(max(1, summary.dailyGoal))))
            Text("قرأت \(summary.todayPages.arabic) من \(summary.dailyGoal.arabic) صفحة").foregroundStyle(palette.muted)
            HStack(spacing: 12) {
                Button("تسجيل صفحة") { record(summary.todayPages + 1) }.buttonStyle(SecondaryButtonStyle())
                Button("تحديد العدد") { showsProgress = true }.buttonStyle(SecondaryButtonStyle())
            }
        }
        .card()
    }

    private var statistics: some View {
        let summary = store.summary
        let items = [
            ("أيام القراءة", summary.readingDays), ("الأيام المكتملة", summary.completedDays),
            ("السلسلة الحالية", summary.currentStreak), ("أطول سلسلة", summary.longestStreak)
        ]
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
            ForEach(items, id: \.0) { title, value in
                VStack(alignment: .leading, spacing: 4) {
                    Text(value.arabic).font(.tajawal(28, bold: true)).foregroundStyle(palette.accent)
                    Text(title).font(.tajawal(14)).foregroundStyle(palette.muted)
                }
                .card(padding: 15)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var blockedReminders: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("التذكيرات متوقفة", systemImage: "bell.slash").font(.tajawal(16, bold: true))
            Text("اسمح بالإشعارات من إعدادات الجهاز ليصلك تذكير الورد.").font(.tajawal(15)).foregroundStyle(palette.muted)
            if let url = URL(string: UIApplication.openSettingsURLString) {
                Link("فتح الإعدادات", destination: url).font(.tajawal(16, bold: true)).foregroundStyle(palette.accent)
            }
        }
        .card()
    }

    private static func dateText(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(locale: Locale(identifier: "ar_SA"), calendar: Calendar(identifier: .islamicUmmAlQura))
                .day().month(.wide).year()
        )
    }
}

extension ReminderTime {
    var date: Date {
        Calendar.reading.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    init(date: Date) {
        let parts = Calendar.reading.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 20, minute: parts.minute ?? 0)
    }

    var title: String {
        date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "ar_SA")))
    }
}

private struct KhatmahEditor: View {
    @Environment(KhatmahStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State private var plan: KhatmahPlan
    @State private var customPages: Int
    @State private var reminder: Date

    init(current: KhatmahState.Settings?) {
        _plan = State(initialValue: current?.planId ?? .month)
        _customPages = State(initialValue: current?.pagesPerDay ?? 10)
        _reminder = State(initialValue: (current?.reminderTime ?? .standard).date)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(KhatmahPlan.allCases) { option in planRow(option) }
                    if plan == .custom {
                        Stepper(value: $customPages, in: 1...QuranIndex.pageCount) {
                            Text("\(customPages.arabic) صفحة يوميًا").font(.tajawal(17, bold: true))
                        }
                        .card(padding: 15)
                    }
                    DatePicker("التذكير اليومي", selection: $reminder, displayedComponents: .hourAndMinute)
                        .font(.tajawal(17, bold: true))
                        .card(padding: 15)
                    Text("يصلك تذكير واحد في اليوم، ولا يصلك إن أكملت وردك قبله.")
                        .font(.tajawal(14))
                        .foregroundStyle(palette.muted)
                        .multilineTextAlignment(.center)
                    Button("حفظ") {
                        store.save(
                            plan: plan, pagesPerDay: plan.pagesPerDay ?? customPages, reminder: ReminderTime(date: reminder)
                        )
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 6)
                }
                .padding(20)
            }
            .navigationTitle("خطة الختمة")
            .toolbar { CloseToolbar { dismiss() } }
            .screenStyle(palette)
        }
    }

    private func planRow(_ option: KhatmahPlan) -> some View {
        let isSelected = plan == option
        return Button { plan = option } label: {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isSelected ? palette.accent : palette.border)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title).font(.tajawal(17, bold: true))
                    Text(option.subtitle).font(.tajawal(14)).foregroundStyle(palette.muted)
                }
                Spacer()
                if let pages = option.pagesPerDay {
                    Text("\(pages.arabic) ص").font(.tajawal(15, bold: true)).foregroundStyle(palette.accent)
                }
            }
            .card(padding: 15)
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct TodayProgressEditor: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @State var pages: Int
    let save: (Int) -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("كم صفحة قرأت اليوم؟").font(.tajawal(20, bold: true)).padding(.top, 26)
            Picker("عدد الصفحات", selection: $pages) {
                ForEach(0...QuranIndex.pageCount, id: \.self) { Text($0.arabic).tag($0) }
            }
            .pickerStyle(.wheel)
            .frame(height: 150)
            Button("حفظ") {
                dismiss()
                save(pages)
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(20)
        .foregroundStyle(palette.text)
        .presentationDetents([.height(340)])
        .presentationBackground(palette.background)
        .presentationDragIndicator(.visible)
    }
}
