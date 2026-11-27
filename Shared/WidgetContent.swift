import Foundation
import AppKit

// Shared by the Vaanilai app (which edits these) and the widget (which reads them).
// Both live in a shared "app group" folder: ~/Library/Group Containers/2535BCAZHN.vaanilai

// MARK: - Your location (chosen in the app's Customize tab; used by the widget and the Data tab)

nonisolated struct SavedLocation: Codable, Equatable {
    var name: String            // e.g. "Chennai, Tamil Nadu, India"
    var latitude: Double
    var longitude: Double
    /// Nearest US weather station for real readings (US only); nil elsewhere, where Open-Meteo is used.
    var stationID: String?
    var timezone: String?
}

nonisolated enum Location {
    static var saved: SavedLocation? { WidgetContent.load().location }
    static var isSet: Bool { saved != nil }
    static var name: String { saved?.name ?? "" }
    static var latitude: Double { saved?.latitude ?? 0 }
    static var longitude: Double { saved?.longitude ?? 0 }
    /// "" when there's no US station for this location.
    static var stationID: String { saved?.stationID ?? "" }
    /// The US weather service only covers the US; that's where a station was found.
    static var isUS: Bool { !stationID.isEmpty }
}

/// Sent to all requests to the free weather services, which ask apps to identify themselves.
nonisolated let vaanilaiUserAgent = "Vaanilai/1.0 (https://github.com/abhinavb22/Vaanilai)"

// MARK: - Where the shared files live

nonisolated enum SharedStore {
    static let appGroup = "2535BCAZHN.vaanilai"

    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }
    static var settingsFile: URL? { folder?.appendingPathComponent("settings.json") }
    static var picturesFolder: URL? { folder?.appendingPathComponent("Pictures", isDirectory: true) }

    static func pictureFile(_ slot: String) -> URL? {
        picturesFolder?.appendingPathComponent(slot + ".jpg")
    }

    /// The picture you uploaded for this slot, or nil to use the built-in one.
    static func customPicture(_ slot: String) -> NSImage? {
        guard let url = pictureFile(slot), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return NSImage(contentsOf: url)
    }
}

// MARK: - Approved languages

nonisolated enum Language: String, CaseIterable, Codable, Identifiable {
    case english = "en"
    // India's 22 scheduled languages (Eighth Schedule of the Constitution)
    case assamese = "as", bengali = "bn", bodo = "brx", dogri = "doi", gujarati = "gu"
    case hindi = "hi", kannada = "kn", kashmiri = "ks", konkani = "kok", maithili = "mai"
    case malayalam = "ml", manipuri = "mni", marathi = "mr", nepali = "ne", odia = "or"
    case punjabi = "pa", sanskrit = "sa", santali = "sat", sindhi = "sd", tamil = "ta"
    case telugu = "te", urdu = "ur"
    // European
    case spanish = "es", french = "fr", german = "de", russian = "ru", italian = "it", greek = "el"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .english:   return "English"
        case .assamese:  return "Assamese — অসমীয়া"
        case .bengali:   return "Bengali — বাংলা"
        case .bodo:      return "Bodo — बड़ो"
        case .dogri:     return "Dogri — डोगरी"
        case .gujarati:  return "Gujarati — ગુજરાતી"
        case .hindi:     return "Hindi — हिन्दी"
        case .kannada:   return "Kannada — ಕನ್ನಡ"
        case .kashmiri:  return "Kashmiri — کٲشُر"
        case .konkani:   return "Konkani — कोंकणी"
        case .maithili:  return "Maithili — मैथिली"
        case .malayalam: return "Malayalam — മലയാളം"
        case .manipuri:  return "Manipuri — মৈতৈলোন্"
        case .marathi:   return "Marathi — मराठी"
        case .nepali:    return "Nepali — नेपाली"
        case .odia:      return "Odia — ଓଡ଼ିଆ"
        case .punjabi:   return "Punjabi — ਪੰਜਾਬੀ"
        case .sanskrit:  return "Sanskrit — संस्कृतम्"
        case .santali:   return "Santali — ᱥᱟᱱᱛᱟᱲᱤ"
        case .sindhi:    return "Sindhi — سنڌي"
        case .tamil:     return "Tamil — தமிழ்"
        case .telugu:    return "Telugu — తెలుగు"
        case .urdu:      return "Urdu — اردو"
        case .spanish:   return "Spanish — Español"
        case .french:    return "French — Français"
        case .german:    return "German — Deutsch"
        case .russian:   return "Russian — Русский"
        case .italian:   return "Italian — Italiano"
        case .greek:     return "Greek — Ελληνικά"
        }
    }

    /// The short name used on buttons like "Reset Tamil words".
    var shortName: String { name.components(separatedBy: " —").first ?? name }
}

// MARK: - The words shown on the widget

nonisolated enum LabelKey: String, CaseIterable, Codable, Identifiable {
    case clear, partlyCloudy, cloudy, fog, drizzle, rain, snow, thunderstorm, windy

    var id: String { rawValue }

    var englishName: String { defaultWord(.english) }

    /// Starting words for each language, in this order:
    /// clear, partly cloudy, cloudy, fog, drizzle, rain, snow, thunderstorm, windy.
    /// Any of them can be changed in the app's Customize tab.
    /// Words marked "check" in a comment are best guesses that a native speaker should confirm.
    private static let table: [Language: [String]] = [
        .english:   ["Clear", "Partly Cloudy", "Cloudy", "Fog", "Drizzle", "Rain", "Snow", "Storms", "Windy"],
        .assamese:  ["নিৰ্মল আকাশ", "আংশিক ডাৱৰীয়া", "ডাৱৰীয়া", "কুঁৱলী", "গুড়ি বৰষুণ", "বৰষুণ", "বৰফপাত", "ধুমুহা-বৰষুণ", "প্ৰবল বতাহ"],
        .bengali:   ["পরিষ্কার আকাশ", "আংশিক মেঘলা", "মেঘলা", "কুয়াশা", "গুঁড়ি গুঁড়ি বৃষ্টি", "বৃষ্টি", "তুষারপাত", "বজ্রঝড়", "ঝোড়ো হাওয়া"],
        // check: Bodo
        .bodo:      ["सिगां अख्रां", "खावसे जोमै", "जोमै", "हरखा", "अखा सिफ्रा", "अखा", "बरफ", "अखा-बारहुंखा", "गेजेर बार"],
        // check: Dogri
        .dogri:     ["साफ़ अम्बर", "थोड़े बदल", "बदलोआई", "धुंध", "फुहार", "बरखा", "बर्फ़", "झक्खड़-बरखा", "तेज़ हवा"],
        .gujarati:  ["સ્વચ્છ આકાશ", "આંશિક વાદળછાયું", "વાદળછાયું", "ધુમ્મસ", "ઝરમર વરસાદ", "વરસાદ", "બરફવર્ષા", "વાવાઝોડું", "ભારે પવન"],
        .hindi:     ["साफ़ आसमान", "आंशिक बादल", "बादल", "कोहरा", "बूंदाबांदी", "बारिश", "बर्फ़बारी", "आंधी-तूफ़ान", "तेज़ हवा"],
        .kannada:   ["ಶುಭ್ರ ಆಕಾಶ", "ಭಾಗಶಃ ಮೋಡ", "ಮೋಡ ಕವಿದಿದೆ", "ಮಂಜು", "ತುಂತುರು ಮಳೆ", "ಮಳೆ", "ಹಿಮಪಾತ", "ಗುಡುಗು ಮಳೆ", "ಜೋರು ಗಾಳಿ"],
        // check: Kashmiri
        .kashmiri:  ["صاف آسمان", "کینٛہہ اَبٕر", "اَبٕر", "کۄہَر", "ٹۄپہٕ رۄد", "رۄد", "شیٖن", "طوفٲنی رۄد", "تیز واو"],
        // check: Konkani
        .konkani:   ["नितळ मळब", "थोडीं कुपां", "कुपांळ मळब", "धुकें", "शिंवर", "पावस", "बर्फ", "वादळी पावस", "जोरदार वारें"],
        // check: Maithili
        .maithili:  ["निर्मल आकाश", "आंशिक मेघ", "मेघाच्छन्न", "कुहेस", "झिसी", "बरखा", "हिमपात", "बिहाड़ि-बरखा", "तेज बसात"],
        .malayalam: ["തെളിഞ്ഞ ആകാശം", "ഭാഗികമായി മേഘാവൃതം", "മേഘാവൃതം", "മൂടൽമഞ്ഞ്", "ചാറ്റൽമഴ", "മഴ", "മഞ്ഞുവീഴ്ച", "ഇടിമഴ", "ശക്തമായ കാറ്റ്"],
        // check: Manipuri (written here in Bengali script, still the most widely read)
        .manipuri:  ["অতিযা শংলবা", "নোংমৈ খরা", "নোংমৈ", "মৈকুম", "নোং মচুক", "নোং", "সন্দ্রেম", "নোংথাং নোং", "নুংশিৎ কাংবা"],
        .marathi:   ["निरभ्र आकाश", "अंशतः ढगाळ", "ढगाळ", "धुके", "रिमझिम पाऊस", "पाऊस", "हिमवृष्टी", "वादळी पाऊस", "जोरदार वारा"],
        .nepali:    ["सफा आकाश", "आंशिक बदली", "बदली", "कुहिरो", "सिमसिमे पानी", "वर्षा", "हिमपात", "चट्याङसहित वर्षा", "हावाहुरी"],
        .odia:      ["ପରିଷ୍କାର ଆକାଶ", "ଆଂଶିକ ମେଘୁଆ", "ମେଘୁଆ", "କୁହୁଡ଼ି", "ଝିପିଝିପି ବର୍ଷା", "ବର୍ଷା", "ତୁଷାରପାତ", "ବଜ୍ରବର୍ଷା", "ପ୍ରବଳ ପବନ"],
        .punjabi:   ["ਸਾਫ਼ ਅਸਮਾਨ", "ਕੁਝ ਬੱਦਲ", "ਬੱਦਲਵਾਈ", "ਧੁੰਦ", "ਕਿਣਮਿਣ", "ਮੀਂਹ", "ਬਰਫ਼ਬਾਰੀ", "ਗਰਜ ਨਾਲ ਮੀਂਹ", "ਤੇਜ਼ ਹਵਾ"],
        .sanskrit:  ["निर्मलम् आकाशम्", "अंशतः मेघाच्छन्नम्", "मेघाच्छन्नम्", "नीहारः", "शीकरवृष्टिः", "वृष्टिः", "हिमपातः", "सगर्जवृष्टिः", "प्रबलवातः"],
        // check: Santali (Ol Chiki script)
        .santali:   ["ᱥᱟᱯᱷᱟ ᱥᱮᱨᱢᱟ", "ᱛᱤᱝᱜᱩ ᱨᱤᱢᱤᱞ", "ᱨᱤᱢᱤᱞ", "ᱠᱩᱦᱤ", "ᱦᱩᱰᱤᱧ ᱫᱟᱜ", "ᱫᱟᱜ", "ᱵᱚᱨᱚᱯᱷ", "ᱫᱟᱜ ᱦᱚᱭ", "ᱦᱚᱭ"],
        // check: Sindhi
        .sindhi:    ["صاف آسمان", "ڪجهه ڪڪر", "ڪڪر", "ڪوهيڙو", "ڦڙڦڙ", "مينهن", "برفباري", "طوفاني مينهن", "تيز هوا"],
        .tamil:     ["நீள் விசும்பு", "முகில் தவழ் விசும்பு", "முகில் சூழ் விசும்பு", "மூடுபனி", "சாரல்", "மழை", "பனிப்பொழிவு", "புயல் மழை", "கடுங்காற்று"],
        .telugu:    ["నిర్మల ఆకాశం", "పాక్షిక మేఘావృతం", "మేఘావృతం", "పొగమంచు", "చిరుజల్లులు", "వర్షం", "హిమపాతం", "ఉరుముల వర్షం", "బలమైన గాలులు"],
        .urdu:      ["صاف آسمان", "جزوی ابر آلود", "ابر آلود", "دھند", "بوندا باندی", "بارش", "برف باری", "طوفانی بارش", "تیز ہوا"],
        .spanish:   ["Despejado", "Parcialmente nublado", "Nublado", "Niebla", "Llovizna", "Lluvia", "Nieve", "Tormenta", "Ventoso"],
        .french:    ["Dégagé", "Partiellement nuageux", "Nuageux", "Brouillard", "Bruine", "Pluie", "Neige", "Orage", "Venteux"],
        .german:    ["Klar", "Teilweise bewölkt", "Bewölkt", "Nebel", "Nieselregen", "Regen", "Schnee", "Gewitter", "Windig"],
        .russian:   ["Ясно", "Переменная облачность", "Облачно", "Туман", "Морось", "Дождь", "Снег", "Гроза", "Ветрено"],
        .italian:   ["Sereno", "Parzialmente nuvoloso", "Nuvoloso", "Nebbia", "Pioviggine", "Pioggia", "Neve", "Temporale", "Ventoso"],
        .greek:     ["Αίθριος", "Λίγα σύννεφα", "Συννεφιά", "Ομίχλη", "Ψιχάλα", "Βροχή", "Χιόνι", "Καταιγίδα", "Ανεμώδης"],
    ]

    func defaultWord(_ language: Language) -> String {
        let index = Self.allCases.firstIndex(of: self) ?? 0
        let words = Self.table[language] ?? Self.table[.english]!
        return index < words.count ? words[index] : rawValue
    }
}

// MARK: - The pictures you can replace

nonisolated struct PictureSlot: Identifiable {
    /// Also the name of the built-in picture in the widget's Assets.xcassets.
    let id: String
    let title: String

    static let all: [PictureSlot] = [
        .init(id: "clear",         title: "Clear (day)"),
        .init(id: "clear-night",   title: "Clear (night)"),
        .init(id: "partly-cloudy", title: "Partly cloudy (day)"),
        .init(id: "cloudy",        title: "Cloudy (day)"),
        .init(id: "cloudy-night",  title: "Standard night (cloudy, partly cloudy, fog, drizzle, snow at night)"),
        .init(id: "fog",           title: "Fog (day)"),
        .init(id: "drizzle",       title: "Drizzle (day)"),
        .init(id: "rain",          title: "Rain (day)"),
        .init(id: "rain-night",    title: "Rain (night)"),
        .init(id: "snow",          title: "Snow (day)"),
        .init(id: "thunderstorm",  title: "Thunderstorm (day and night)"),
        .init(id: "windy-day",     title: "Windy (day)"),
        .init(id: "windy-night",   title: "Windy (night)"),
        .init(id: "unknown",       title: "No connection"),
    ]
}

// MARK: - Saved settings

nonisolated struct WidgetContent: Codable {
    var language: Language = .english
    /// Where to show weather for. nil until chosen in the app.
    var location: SavedLocation? = nil
    /// Your own words: language code → condition → word. Missing or empty = the default word.
    var words: [String: [String: String]] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        language = (try? c.decode(Language.self, forKey: .language)) ?? .english
        location = try? c.decodeIfPresent(SavedLocation.self, forKey: .location)
        words = (try? c.decode([String: [String: String]].self, forKey: .words)) ?? [:]
    }

    func word(_ key: LabelKey, in language: Language? = nil) -> String {
        let lang = language ?? self.language
        if let custom = words[lang.rawValue]?[key.rawValue]?.trimmingCharacters(in: .whitespaces), !custom.isEmpty {
            return custom
        }
        return key.defaultWord(lang)
    }

    static func load() -> WidgetContent {
        guard let url = SharedStore.settingsFile,
              let data = try? Data(contentsOf: url),
              let content = try? JSONDecoder().decode(WidgetContent.self, from: data) else { return WidgetContent() }
        return content
    }

    func save() {
        guard let folder = SharedStore.folder, let url = SharedStore.settingsFile else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(self) { try? data.write(to: url, options: .atomic) }
    }
}
