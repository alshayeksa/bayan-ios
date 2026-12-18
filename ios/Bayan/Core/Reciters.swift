import Foundation

struct Reciter: Identifiable, Hashable {
    /// Folder name on everyayah.com; also the persisted identifier.
    let id: String
    let name: String

    func audioURL(for verse: VerseKey) -> URL? {
        let file = String(format: "%03d%03d.mp3", verse.surah, verse.ayah)
        return URL(string: "https://everyayah.com/data/\(id)/\(file)")
    }

    static var `default`: Reciter { all[0] }

    static func find(_ id: String?) -> Reciter {
        all.first { $0.id == id } ?? .default
    }

    static let all: [Reciter] = [
        Reciter(id: "Minshawy_Mujawwad_192kbps", name: "المنشاوي مجوّد"),
        Reciter(id: "Minshawy_Murattal_128kbps", name: "المنشاوي مرتّل"),
        Reciter(id: "Abdul_Basit_Murattal_192kbps", name: "عبدالباسط مرتّل"),
        Reciter(id: "Abdul_Basit_Mujawwad_128kbps", name: "عبدالباسط مجوّد"),
        Reciter(id: "Husary_128kbps", name: "الحصري مرتّل"),
        Reciter(id: "Husary_128kbps_Mujawwad", name: "الحصري مجوّد"),
        Reciter(id: "Husary_Muallim_128kbps", name: "الحصري معلّم"),
        Reciter(id: "Hani_Rifai_192kbps", name: "هاني الرفاعي"),
        Reciter(id: "Abu_Bakr_Ash-Shaatree_128kbps", name: "أبو بكر الشاطري"),
        Reciter(id: "Ibrahim_Akhdar_32kbps", name: "إبراهيم الأخضر"),
        Reciter(id: "Ghamadi_40kbps", name: "الغامدي"),
        Reciter(id: "Hudhaify_128kbps", name: "الحذيفي"),
        Reciter(id: "Nasser_Alqatami_128kbps", name: "ناصر القطامي"),
        Reciter(id: "Muhammad_Ayyoub_128kbps", name: "محمد أيوب"),
        Reciter(id: "Muhammad_Jibreel_128kbps", name: "محمد جبريل"),
        Reciter(id: "Abdullah_Basfar_192kbps", name: "عبدالله بصفر"),
        Reciter(id: "Salah_Al_Budair_128kbps", name: "صالح البدير"),
        Reciter(id: "Abdullaah_3awwaad_Al-Juhaynee_128kbps", name: "عبدالله الجهني"),
        Reciter(id: "Abdullah_Matroud_128kbps", name: "عبدالله مطرود"),
        Reciter(id: "Muhsin_Al_Qasim_192kbps", name: "محسن القاسم"),
        Reciter(id: "Ali_Jaber_64kbps", name: "علي جابر"),
        Reciter(id: "ahmed_ibn_ali_al_ajamy_128kbps", name: "أحمد ابن علي العجمي"),
        Reciter(id: "Ahmed_Neana_128kbps", name: "أحمد نعينع"),
        Reciter(id: "Fares_Abbad_64kbps", name: "فارس عباد"),
        Reciter(id: "Khaalid_Abdullaah_al-Qahtaanee_192kbps", name: "خالد القحطاني"),
        Reciter(id: "khalefa_al_tunaiji_64kbps", name: "خليفة الطنيجي"),
        Reciter(id: "Nabil_Rifa3i_48kbps", name: "نبيل الرفاعي"),
        Reciter(id: "Yasser_Ad-Dussary_128kbps", name: "ياسر الدوسري"),
        Reciter(id: "Yaser_Salamah_128kbps", name: "ياسر سلامة"),
        Reciter(id: "Salaah_AbdulRahman_Bukhatir_128kbps", name: "صلاح بخاطر"),
        Reciter(id: "AbdulSamad_64kbps_QuranExplorer.Com", name: "عبدالسميع"),
        Reciter(id: "Sahl_Yassin_128kbps", name: "سهل ياسين"),
        Reciter(id: "Akram_AlAlaqimy_128kbps", name: "أكرم العلاقمي"),
        Reciter(id: "Mohammad_al_Tablaway_128kbps", name: "محمد الطبلاوي"),
        Reciter(id: "mahmoud_ali_al_banna_32kbps", name: "محمود علي البنا"),
        Reciter(id: "Saood_ash-Shuraym_128kbps", name: "سعود الشريم"),
        Reciter(id: "MaherAlMuaiqly128kbps", name: "ماهر المعيقلي"),
        Reciter(id: "Alafasy_128kbps", name: "مشاري العفاسي")
    ]
}
