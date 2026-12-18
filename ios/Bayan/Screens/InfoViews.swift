import SwiftUI

struct WhatsNewView: View {
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    private let features = [
        ("hare", "أسرع من ذي قبل", "أُعيد بناء التطبيق بالكامل، فتظهر الصفحات فورًا أثناء التنقل."),
        ("hand.tap", "كل شيء عند الآية", "اضغط على الآية مطولًا للتلاوة والتفسير والترجمة والمشاركة."),
        ("headphones", "تلاوة في الخلفية", "تابع الاستماع من شاشة القفل، وكرّر الآية كما تشاء."),
        ("rectangle.landscape.rotate", "قراءة بالعرض", "أدر الهاتف لحروف أكبر وتمرير تلقائي هادئ.")
    ]

    var body: some View {
        VStack(spacing: 22) {
            ScrollView {
                VStack(spacing: 22) {
                    Text("ما الجديد في مصحف بيان")
                        .font(.tajawal(26, bold: true))
                        .multilineTextAlignment(.center)
                        .padding(.top, 36)
                    ForEach(features, id: \.1) { icon, title, detail in
                        HStack(alignment: .top, spacing: 16) {
                            Image(systemName: icon)
                                .font(.system(size: 22))
                                .foregroundStyle(palette.accent)
                                .frame(width: 48, height: 48)
                                .background(palette.accentSoft, in: .rect(cornerRadius: 15, style: .continuous))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(title).font(.tajawal(18, bold: true))
                                Text(detail).font(.tajawal(15)).foregroundStyle(palette.muted)
                            }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            Button("ابدأ القراءة") { dismiss() }.buttonStyle(PrimaryButtonStyle())
        }
        .padding(24)
        .foregroundStyle(palette.text)
        .background(palette.background.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }
}

struct AboutView: View {
    @Environment(\.palette) private var palette

    private var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "").arabicDigits
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image("Logo").resizable().scaledToFit().frame(maxWidth: 220).accessibilityHidden(true)

                Text("""
                هذا التطبيق وقفٌ لوجه الله تعالى، عن والديَّ، ابتغاء الأجر والثواب، ورجاء أن يكون عونًا للمسلمين على \
                قراءة كتاب الله تعالى وتدبّره والانتفاع به. نسأل الله تعالى أن يجعله صدقةً جارية، وأن يكتب أجره \
                لوالديَّ، ولمن ساهم في نشره والانتفاع به.
                """)
                .font(.tajawal(17))
                .lineSpacing(7)
                .card()

                section("المصادر") {
                    link(
                        "مجمع الملك فهد لطباعة المصحف الشريف", "محتوى المصحف الشريف والخط والرسم القرآني",
                        "https://qurancomplex.gov.sa"
                    )
                    Divider()
                    link("Every Ayah", "التلاوات الصوتية للآيات القرآنية", "https://everyayah.com/")
                }

                section("للتواصل") {
                    link("البريد الإلكتروني", "info@quranwaqf.org", "mailto:info@quranwaqf.org")
                    Divider()
                    link("الموقع الإلكتروني", "www.quranwaqf.org", "https://www.quranwaqf.org")
                }

                section("تطوير وبرمجة") {
                    Text("شايع محمد الشايع غفر الله له").font(.tajawal(16))
                }

                Text("الإصدار \(version)").font(.tajawal(14)).foregroundStyle(palette.muted)
            }
            .padding(20)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("عن التطبيق")
        .screenStyle(palette)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.tajawal(17, bold: true)).foregroundStyle(palette.accent)
            content()
        }
        .card()
    }

    @ViewBuilder
    private func link(_ title: String, _ detail: String, _ address: String) -> some View {
        if let url = URL(string: address) {
            Link(destination: url) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.tajawal(16, bold: true))
                        Text(detail).font(.tajawal(14)).foregroundStyle(palette.muted)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.forward").font(.footnote).foregroundStyle(palette.accent)
                }
                .contentShape(.rect)
            }
            .multilineTextAlignment(.leading)
        }
    }
}

struct KhatmahDuaView: View {
    @Environment(\.palette) private var palette

    private let paragraphs = [
        "اللهم لك الحمد حتى ترضى، ولك الحمد إذا رضيت، ولك الحمد بعد الرضا.",
        "اللهم اجعل القرآن العظيم ربيع قلوبنا، ونور صدورنا، وجلاء أحزاننا، وذهاب همومنا وغمومنا.",
        "اللهم علّمنا منه ما جهلنا، وذكّرنا منه ما نُسّينا، وارزقنا تلاوته آناء الليل وأطراف النهار على الوجه الذي يرضيك عنا.",
        "اللهم اجعلنا من أهل القرآن الذين هم أهلك وخاصتك، واجعل القرآن حجةً لنا لا علينا، وشفيعًا لنا يوم نلقاك.",
        "اللهم اجعلنا ممن يتلو كتابك حق تلاوته، ويعمل بمحكمه، ويؤمن بمتشابهه، ويقف عند حدوده، ويتدبّر آياته، ويهتدي بهداه.",
        "اللهم اجعل القرآن نورًا في قبورنا، وأنيسًا في وحشتنا، وشفيعًا لنا يوم القيامة.",
        "اللهم ارفعنا بالقرآن، وانفعنا بالقرآن، واهدنا بالقرآن، واجعله قائدًا لنا إلى جنات النعيم.",
        "اللهم اغفر لنا ولوالدينا، ولأهلينا، ولمن علّمنا، ولمن له حق علينا، ولجميع المسلمين والمسلمات، الأحياء منهم والأموات.",
        "اللهم اجعل هذا الختم خالصًا لوجهك الكريم، واجعله سببًا للرحمة والمغفرة والعتق من النار.",
        "ربنا تقبّل منا إنك أنت السميع العليم، وتب علينا إنك أنت التواب الرحيم.",
        "وصلى الله وسلم وبارك على نبينا محمد، وعلى آله وصحبه أجمعين."
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("دعاء مقترح بعد ختم القرآن، وليس دعاءً مخصوصًا ثابتًا بصيغة معيّنة.")
                    .font(.tajawal(14))
                    .foregroundStyle(palette.muted)
                    .multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(paragraphs, id: \.self) { paragraph in
                        Text(paragraph).font(.tajawal(20)).lineSpacing(9)
                    }
                }
                .textSelection(.enabled)
                .card(padding: 22)
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("دعاء ختم القرآن")
        .screenStyle(palette)
    }
}
