import Foundation

/// Fixed facts about the Madinah mushaf: surahs, juz boundaries and the titles
/// shown in the reader header.
enum QuranIndex {
    static let pageCount = 604
    static let verseCount = 6236

    struct Surah: Identifiable, Hashable {
        let number: Int
        let name: String
        let startPage: Int
        let verseCount: Int
        var id: Int { number }
    }

    struct Juz: Identifiable, Hashable {
        let number: Int
        let title: String
        let start: VerseKey
        let startPage: Int
        var id: Int { number }
    }

    static let surahs: [Surah] = (0..<114).map {
        Surah(number: $0 + 1, name: names[$0], startPage: startPages[$0], verseCount: verseCounts[$0])
    }

    static let juzs: [Juz] = (0..<30).map {
        Juz(number: $0 + 1, title: juzTitles[$0], start: juzStarts[$0], startPage: juzStartPages[$0])
    }

    static func surahName(_ number: Int) -> String {
        names.indices.contains(number - 1) ? names[number - 1] : "سورة \(number)"
    }

    static func verseCount(inSurah number: Int) -> Int {
        verseCounts.indices.contains(number - 1) ? verseCounts[number - 1] : 0
    }

    static func clampPage(_ page: Int) -> Int { min(pageCount, max(1, page)) }

    /// "سُورَةُ الْعَصْرِ، الْهُمَزَةِ، الْفِيلِ" for a page carrying three surahs.
    static func headerTitle(forSurahs numbers: [Int]) -> String {
        let titles = numbers.compactMap { number in
            genitiveTitles.indices.contains(number - 1) ? genitiveTitles[number - 1] : nil
        }
        return titles.isEmpty ? "" : "سُورَةُ " + titles.joined(separator: "، ")
    }

    static func juzNumber(containing verse: VerseKey) -> Int {
        (juzStarts.lastIndex { $0 <= verse } ?? 0) + 1
    }

    static func juzTitle(_ number: Int) -> String {
        juzTitles.indices.contains(number - 1) ? juzTitles[number - 1] : ""
    }

    static func verse(after verse: VerseKey) -> VerseKey? {
        if verse.ayah < verseCount(inSurah: verse.surah) {
            return VerseKey(surah: verse.surah, ayah: verse.ayah + 1)
        }
        return verse.surah < 114 ? VerseKey(surah: verse.surah + 1, ayah: 1) : nil
    }

    static func verse(before verse: VerseKey) -> VerseKey? {
        if verse.ayah > 1 { return VerseKey(surah: verse.surah, ayah: verse.ayah - 1) }
        guard verse.surah > 1 else { return nil }
        return VerseKey(surah: verse.surah - 1, ayah: verseCount(inSurah: verse.surah - 1))
    }

    /// "ربع الحزب ٥" becomes "رُبْعُ الْحِزْبِ ٥". Unknown shapes pass through.
    static func vocalisedHizbLabel(_ label: String) -> String {
        // Longest prefix first, so "ثلاثة أرباع الحزب" is matched before "الحزب".
        let forms = [
            ("ثلاثة أرباع الحزب", "ثَلَاثَةُ أَرْبَاعِ الْحِزْبِ"),
            ("ربع الحزب", "رُبْعُ الْحِزْبِ"),
            ("نصف الحزب", "نِصْفُ الْحِزْبِ"),
            ("الحزب", "الْحِزْبُ")
        ]
        for (plain, vocalised) in forms where label.hasPrefix(plain) {
            return vocalised + label.dropFirst(plain.count)
        }
        return label
    }

    // MARK: - Tables

    private static let names = [
        "الفاتحة", "البقرة", "آل عمران", "النساء", "المائدة", "الأنعام", "الأعراف", "الأنفال",
        "التوبة", "يونس", "هود", "يوسف", "الرعد", "إبراهيم", "الحجر", "النحل",
        "الإسراء", "الكهف", "مريم", "طه", "الأنبياء", "الحج", "المؤمنون", "النور",
        "الفرقان", "الشعراء", "النمل", "القصص", "العنكبوت", "الروم", "لقمان", "السجدة",
        "الأحزاب", "سبأ", "فاطر", "يس", "الصافات", "ص", "الزمر", "غافر",
        "فصلت", "الشورى", "الزخرف", "الدخان", "الجاثية", "الأحقاف", "محمد", "الفتح",
        "الحجرات", "ق", "الذاريات", "الطور", "النجم", "القمر", "الرحمن", "الواقعة",
        "الحديد", "المجادلة", "الحشر", "الممتحنة", "الصف", "الجمعة", "المنافقون", "التغابن",
        "الطلاق", "التحريم", "الملك", "القلم", "الحاقة", "المعارج", "نوح", "الجن",
        "المزمل", "المدثر", "القيامة", "الإنسان", "المرسلات", "النبأ", "النازعات", "عبس",
        "التكوير", "الانفطار", "المطففين", "الانشقاق", "البروج", "الطارق", "الأعلى", "الغاشية",
        "الفجر", "البلد", "الشمس", "الليل", "الضحى", "الشرح", "التين", "العلق",
        "القدر", "البينة", "الزلزلة", "العاديات", "القارعة", "التكاثر", "العصر", "الهمزة",
        "الفيل", "قريش", "الماعون", "الكوثر", "الكافرون", "النصر", "المسد", "الإخلاص",
        "الفلق", "الناس"
    ]

    private static let startPages = [
        1, 2, 50, 77, 106, 128, 151, 177, 187, 208, 221, 235, 249, 255, 262, 267, 282, 293, 305,
        312, 322, 332, 342, 350, 359, 367, 377, 385, 396, 404, 411, 415, 418, 428, 434, 440, 446, 453,
        458, 467, 477, 483, 489, 496, 499, 502, 507, 511, 515, 518, 520, 523, 526, 528, 531, 534, 537,
        542, 545, 549, 551, 553, 554, 556, 558, 560, 562, 564, 566, 568, 570, 572, 574, 575, 577, 578,
        580, 582, 583, 585, 586, 587, 587, 589, 590, 591, 591, 592, 593, 594, 595, 595, 596, 596, 597,
        597, 598, 598, 599, 599, 600, 600, 601, 601, 601, 602, 602, 602, 603, 603, 603, 604, 604, 604
    ]

    private static let verseCounts = [
        7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98,
        135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88,
        75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29,
        22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31,
        50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8,
        19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6
    ]

    private static let genitiveTitles = [
        "الْفَاتِحَةِ", "الْبَقَرَةِ", "آلِ عِمْرَانَ", "النِّسَاءِ", "الْمَائِدَةِ", "الْأَنْعَامِ",
        "الْأَعْرَافِ", "الْأَنْفَالِ", "التَّوْبَةِ", "يُونُسَ", "هُودٍ", "يُوسُفَ",
        "الرَّعْدِ", "إِبْرَاهِيمَ", "الْحِجْرِ", "النَّحْلِ", "الْإِسْرَاءِ", "الْكَهْفِ",
        "مَرْيَمَ", "طه", "الْأَنْبِيَاءِ", "الْحَجِّ", "الْمُؤْمِنُونَ", "النُّورِ",
        "الْفُرْقَانِ", "الشُّعَرَاءِ", "النَّمْلِ", "الْقَصَصِ", "الْعَنْكَبُوتِ", "الرُّومِ",
        "لُقْمَانَ", "السَّجْدَةِ", "الْأَحْزَابِ", "سَبَإٍ", "فَاطِرٍ", "يس",
        "الصَّافَّاتِ", "ص", "الزُّمَرِ", "غَافِرٍ", "فُصِّلَتْ", "الشُّورَى",
        "الزُّخْرُفِ", "الدُّخَانِ", "الْجَاثِيَةِ", "الْأَحْقَافِ", "مُحَمَّدٍ", "الْفَتْحِ",
        "الْحُجُرَاتِ", "ق", "الذَّارِيَاتِ", "الطُّورِ", "النَّجْمِ", "الْقَمَرِ",
        "الرَّحْمَٰنِ", "الْوَاقِعَةِ", "الْحَدِيدِ", "الْمُجَادِلَةِ", "الْحَشْرِ", "الْمُمْتَحَنَةِ",
        "الصَّفِّ", "الْجُمُعَةِ", "الْمُنَافِقُونَ", "التَّغَابُنِ", "الطَّلَاقِ", "التَّحْرِيمِ",
        "الْمُلْكِ", "الْقَلَمِ", "الْحَاقَّةِ", "الْمَعَارِجِ", "نُوحٍ", "الْجِنِّ",
        "الْمُزَّمِّلِ", "الْمُدَّثِّرِ", "الْقِيَامَةِ", "الْإِنْسَانِ", "الْمُرْسَلَاتِ", "النَّبَإِ",
        "النَّازِعَاتِ", "عَبَسَ", "التَّكْوِيرِ", "الِانْفِطَارِ", "الْمُطَفِّفِينَ", "الِانْشِقَاقِ",
        "الْبُرُوجِ", "الطَّارِقِ", "الْأَعْلَى", "الْغَاشِيَةِ", "الْفَجْرِ", "الْبَلَدِ",
        "الشَّمْسِ", "اللَّيْلِ", "الضُّحَى", "الشَّرْحِ", "التِّينِ", "الْعَلَقِ",
        "الْقَدْرِ", "الْبَيِّنَةِ", "الزَّلْزَلَةِ", "الْعَادِيَاتِ", "الْقَارِعَةِ", "التَّكَاثُرِ",
        "الْعَصْرِ", "الْهُمَزَةِ", "الْفِيلِ", "قُرَيْشٍ", "الْمَاعُونِ", "الْكَوْثَرِ",
        "الْكَافِرُونَ", "النَّصْرِ", "الْمَسَدِ", "الْإِخْلَاصِ", "الْفَلَقِ", "النَّاسِ"
    ]

    private static let juzTitles = [
        "الْجُزْءُ الْأَوَّلُ", "الْجُزْءُ الثَّانِي", "الْجُزْءُ الثَّالِثُ",
        "الْجُزْءُ الرَّابِعُ", "الْجُزْءُ الْخَامِسُ", "الْجُزْءُ السَّادِسُ",
        "الْجُزْءُ السَّابِعُ", "الْجُزْءُ الثَّامِنُ", "الْجُزْءُ التَّاسِعُ",
        "الْجُزْءُ الْعَاشِرُ", "الْجُزْءُ الْحَادِيَ عَشَرَ", "الْجُزْءُ الثَّانِيَ عَشَرَ",
        "الْجُزْءُ الثَّالِثَ عَشَرَ", "الْجُزْءُ الرَّابِعَ عَشَرَ", "الْجُزْءُ الْخَامِسَ عَشَرَ",
        "الْجُزْءُ السَّادِسَ عَشَرَ", "الْجُزْءُ السَّابِعَ عَشَرَ", "الْجُزْءُ الثَّامِنَ عَشَرَ",
        "الْجُزْءُ التَّاسِعَ عَشَرَ", "الْجُزْءُ الْعِشْرُونَ", "الْجُزْءُ الْحَادِي وَالْعِشْرُونَ",
        "الْجُزْءُ الثَّانِي وَالْعِشْرُونَ", "الْجُزْءُ الثَّالِثُ وَالْعِشْرُونَ", "الْجُزْءُ الرَّابِعُ وَالْعِشْرُونَ",
        "الْجُزْءُ الْخَامِسُ وَالْعِشْرُونَ", "الْجُزْءُ السَّادِسُ وَالْعِشْرُونَ", "الْجُزْءُ السَّابِعُ وَالْعِشْرُونَ",
        "الْجُزْءُ الثَّامِنُ وَالْعِشْرُونَ", "الْجُزْءُ التَّاسِعُ وَالْعِشْرُونَ", "الْجُزْءُ الثَّلَاثُونَ"
    ]

    private static let juzStarts: [VerseKey] = [
        VerseKey(surah: 1, ayah: 1), VerseKey(surah: 2, ayah: 142), VerseKey(surah: 2, ayah: 253),
        VerseKey(surah: 3, ayah: 92), VerseKey(surah: 4, ayah: 24), VerseKey(surah: 4, ayah: 148),
        VerseKey(surah: 5, ayah: 82), VerseKey(surah: 6, ayah: 111), VerseKey(surah: 7, ayah: 88),
        VerseKey(surah: 8, ayah: 41), VerseKey(surah: 9, ayah: 93), VerseKey(surah: 11, ayah: 6),
        VerseKey(surah: 12, ayah: 53), VerseKey(surah: 15, ayah: 1), VerseKey(surah: 17, ayah: 1),
        VerseKey(surah: 18, ayah: 75), VerseKey(surah: 21, ayah: 1), VerseKey(surah: 23, ayah: 1),
        VerseKey(surah: 25, ayah: 21), VerseKey(surah: 27, ayah: 56), VerseKey(surah: 29, ayah: 46),
        VerseKey(surah: 33, ayah: 31), VerseKey(surah: 36, ayah: 28), VerseKey(surah: 39, ayah: 32),
        VerseKey(surah: 41, ayah: 47), VerseKey(surah: 46, ayah: 1), VerseKey(surah: 51, ayah: 31),
        VerseKey(surah: 58, ayah: 1), VerseKey(surah: 67, ayah: 1), VerseKey(surah: 78, ayah: 1)
    ]

    private static let juzStartPages = [
        1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 201, 222, 242, 262, 282,
        302, 322, 342, 362, 382, 402, 422, 442, 462, 482, 502, 522, 542, 562, 582
    ]
}
