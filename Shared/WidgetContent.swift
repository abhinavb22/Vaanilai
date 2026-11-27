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
    case assamese = "as"
    case bengali = "bn"
    case bodo = "brx"
    case dogri = "doi"
    case gujarati = "gu"
    case hindi = "hi"
    case kannada = "kn"
    case kashmiri = "ks"
    case konkani = "kok"
    case maithili = "mai"
    case malayalam = "ml"
    case manipuri = "mni"
    case marathi = "mr"
    case nepali = "ne"
    case odia = "or"
    case punjabi = "pa"
    case sanskrit = "sa"
    case santali = "sat"
    case sindhi = "sd"
    case tamil = "ta"
    case telugu = "te"
    case urdu = "ur"
    case sinhala = "si"
    case dhivehi = "dv"
    case swahili = "sw"
    case amharic = "am"
    case tigrinya = "ti"
    case oromo = "om"
    case somali = "so"
    case yoruba = "yo"
    case hausa = "ha"
    case igbo = "ig"
    case akan = "ak"
    case wolof = "wo"
    case kinyarwanda = "rw"
    case zulu = "zu"
    case xhosa = "xh"
    case shona = "sn"
    case afrikaans = "af"
    case malagasy = "mg"
    case tamazight = "zgh"
    case arabic = "ar"
    case persian = "fa"
    case hebrew = "he"
    case turkish = "tr"
    case kurdish = "ckb"
    case pashto = "ps"
    case armenian = "hy"
    case georgian = "ka"
    case azerbaijani = "az"
    case kazakh = "kk"
    case uzbek = "uz"
    case chineseSimplified = "zh-Hans"
    case chineseTraditional = "zh-Hant"
    case japanese = "ja"
    case korean = "ko"
    case mongolian = "mn"
    case tibetan = "bo"
    case vietnamese = "vi"
    case thai = "th"
    case lao = "lo"
    case khmer = "km"
    case burmese = "my"
    case indonesian = "id"
    case malay = "ms"
    case filipino = "fil"
    case spanish = "es"
    case portuguese = "pt"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case russian = "ru"
    case greek = "el"
    case welsh = "cy"
    case irish = "ga"
    case basque = "eu"
    case icelandic = "is"
    case yiddish = "yi"
    case latin = "la"
    case esperanto = "eo"
    case quechua = "qu"
    case navajo = "nv"
    case cherokee = "chr"
    case inuktitut = "iu"
    case hawaiian = "haw"
    case maori = "mi"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .english: return "English"
        case .assamese: return "Assamese — অসমীয়া"
        case .bengali: return "Bengali — বাংলা"
        case .bodo: return "Bodo — बड़ो"
        case .dogri: return "Dogri — डोगरी"
        case .gujarati: return "Gujarati — ગુજરાતી"
        case .hindi: return "Hindi — हिन्दी"
        case .kannada: return "Kannada — ಕನ್ನಡ"
        case .kashmiri: return "Kashmiri — کٲشُر"
        case .konkani: return "Konkani — कोंकणी"
        case .maithili: return "Maithili — मैथिली"
        case .malayalam: return "Malayalam — മലയാളം"
        case .manipuri: return "Manipuri — মৈতৈলোন্"
        case .marathi: return "Marathi — मराठी"
        case .nepali: return "Nepali — नेपाली"
        case .odia: return "Odia — ଓଡ଼ିଆ"
        case .punjabi: return "Punjabi — ਪੰਜਾਬੀ"
        case .sanskrit: return "Sanskrit — संस्कृतम्"
        case .santali: return "Santali — ᱥᱟᱱᱛᱟᱲᱤ"
        case .sindhi: return "Sindhi — سنڌي"
        case .tamil: return "Tamil — தமிழ்"
        case .telugu: return "Telugu — తెలుగు"
        case .urdu: return "Urdu — اردو"
        case .sinhala: return "Sinhala — සිංහල"
        case .dhivehi: return "Dhivehi — ދިވެހި"
        case .swahili: return "Swahili — Kiswahili"
        case .amharic: return "Amharic — አማርኛ"
        case .tigrinya: return "Tigrinya — ትግርኛ"
        case .oromo: return "Oromo — Afaan Oromoo"
        case .somali: return "Somali — Soomaali"
        case .yoruba: return "Yoruba — Yorùbá"
        case .hausa: return "Hausa — Harshen Hausa"
        case .igbo: return "Igbo — Asụsụ Igbo"
        case .akan: return "Akan (Twi) — Twi"
        case .wolof: return "Wolof — Wolof"
        case .kinyarwanda: return "Kinyarwanda — Ikinyarwanda"
        case .zulu: return "Zulu — isiZulu"
        case .xhosa: return "Xhosa — isiXhosa"
        case .shona: return "Shona — chiShona"
        case .afrikaans: return "Afrikaans — Afrikaans"
        case .malagasy: return "Malagasy — Malagasy"
        case .tamazight: return "Tamazight — ⵜⴰⵎⴰⵣⵉⵖⵜ"
        case .arabic: return "Arabic — العربية"
        case .persian: return "Persian — فارسی"
        case .hebrew: return "Hebrew — עברית"
        case .turkish: return "Turkish — Türkçe"
        case .kurdish: return "Kurdish (Sorani) — کوردی"
        case .pashto: return "Pashto — پښتو"
        case .armenian: return "Armenian — Հայերեն"
        case .georgian: return "Georgian — ქართული"
        case .azerbaijani: return "Azerbaijani — Azərbaycanca"
        case .kazakh: return "Kazakh — Қазақша"
        case .uzbek: return "Uzbek — Oʻzbekcha"
        case .chineseSimplified: return "Chinese (Simplified) — 简体中文"
        case .chineseTraditional: return "Chinese (Traditional) — 繁體中文"
        case .japanese: return "Japanese — 日本語"
        case .korean: return "Korean — 한국어"
        case .mongolian: return "Mongolian — Монгол"
        case .tibetan: return "Tibetan — བོད་སྐད།"
        case .vietnamese: return "Vietnamese — Tiếng Việt"
        case .thai: return "Thai — ไทย"
        case .lao: return "Lao — ລາວ"
        case .khmer: return "Khmer — ខ្មែរ"
        case .burmese: return "Burmese — မြန်မာ"
        case .indonesian: return "Indonesian — Bahasa Indonesia"
        case .malay: return "Malay — Bahasa Melayu"
        case .filipino: return "Filipino — Filipino"
        case .spanish: return "Spanish — Español"
        case .portuguese: return "Portuguese — Português"
        case .french: return "French — Français"
        case .german: return "German — Deutsch"
        case .italian: return "Italian — Italiano"
        case .russian: return "Russian — Русский"
        case .greek: return "Greek — Ελληνικά"
        case .welsh: return "Welsh — Cymraeg"
        case .irish: return "Irish — Gaeilge"
        case .basque: return "Basque — Euskara"
        case .icelandic: return "Icelandic — Íslenska"
        case .yiddish: return "Yiddish — ייִדיש"
        case .latin: return "Latin — Latina"
        case .esperanto: return "Esperanto — Esperanto"
        case .quechua: return "Quechua — Runa Simi"
        case .navajo: return "Navajo — Diné bizaad"
        case .cherokee: return "Cherokee — ᏣᎳᎩ"
        case .inuktitut: return "Inuktitut — ᐃᓄᒃᑎᑐᑦ"
        case .hawaiian: return "Hawaiian — ʻŌlelo Hawaiʻi"
        case .maori: return "Māori — Te Reo Māori"
        }
    }

    /// The short name used on buttons like "Reset Tamil words".
    var shortName: String { name.components(separatedBy: " —").first ?? name }

    /// Groups for the language menu.
    enum Region: String, CaseIterable {
        case main = ""
        case indianSubcontinent = "Indian Subcontinent"
        case africa = "Africa"
        case middleEast = "Middle East & Central Asia"
        case eastAsia = "East & Southeast Asia"
        case europe = "Europe"
        case americasPacific = "Americas & Pacific (Indigenous)"
    }

    var region: Region {
        switch self {
        case .english: return .main
        case .assamese: return .indianSubcontinent
        case .bengali: return .indianSubcontinent
        case .bodo: return .indianSubcontinent
        case .dogri: return .indianSubcontinent
        case .gujarati: return .indianSubcontinent
        case .hindi: return .indianSubcontinent
        case .kannada: return .indianSubcontinent
        case .kashmiri: return .indianSubcontinent
        case .konkani: return .indianSubcontinent
        case .maithili: return .indianSubcontinent
        case .malayalam: return .indianSubcontinent
        case .manipuri: return .indianSubcontinent
        case .marathi: return .indianSubcontinent
        case .nepali: return .indianSubcontinent
        case .odia: return .indianSubcontinent
        case .punjabi: return .indianSubcontinent
        case .sanskrit: return .indianSubcontinent
        case .santali: return .indianSubcontinent
        case .sindhi: return .indianSubcontinent
        case .tamil: return .indianSubcontinent
        case .telugu: return .indianSubcontinent
        case .urdu: return .indianSubcontinent
        case .sinhala: return .indianSubcontinent
        case .dhivehi: return .indianSubcontinent
        case .swahili: return .africa
        case .amharic: return .africa
        case .tigrinya: return .africa
        case .oromo: return .africa
        case .somali: return .africa
        case .yoruba: return .africa
        case .hausa: return .africa
        case .igbo: return .africa
        case .akan: return .africa
        case .wolof: return .africa
        case .kinyarwanda: return .africa
        case .zulu: return .africa
        case .xhosa: return .africa
        case .shona: return .africa
        case .afrikaans: return .africa
        case .malagasy: return .africa
        case .tamazight: return .africa
        case .arabic: return .middleEast
        case .persian: return .middleEast
        case .hebrew: return .middleEast
        case .turkish: return .middleEast
        case .kurdish: return .middleEast
        case .pashto: return .middleEast
        case .armenian: return .middleEast
        case .georgian: return .middleEast
        case .azerbaijani: return .middleEast
        case .kazakh: return .middleEast
        case .uzbek: return .middleEast
        case .chineseSimplified: return .eastAsia
        case .chineseTraditional: return .eastAsia
        case .japanese: return .eastAsia
        case .korean: return .eastAsia
        case .mongolian: return .eastAsia
        case .tibetan: return .eastAsia
        case .vietnamese: return .eastAsia
        case .thai: return .eastAsia
        case .lao: return .eastAsia
        case .khmer: return .eastAsia
        case .burmese: return .eastAsia
        case .indonesian: return .eastAsia
        case .malay: return .eastAsia
        case .filipino: return .eastAsia
        case .spanish: return .europe
        case .portuguese: return .europe
        case .french: return .europe
        case .german: return .europe
        case .italian: return .europe
        case .russian: return .europe
        case .greek: return .europe
        case .welsh: return .europe
        case .irish: return .europe
        case .basque: return .europe
        case .icelandic: return .europe
        case .yiddish: return .europe
        case .latin: return .europe
        case .esperanto: return .europe
        case .quechua: return .americasPacific
        case .navajo: return .americasPacific
        case .cherokee: return .americasPacific
        case .inuktitut: return .americasPacific
        case .hawaiian: return .americasPacific
        case .maori: return .americasPacific
        }
    }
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
        .tamil:     ["நீலவானம்", "முகில் தவழ் வானம்", "முகில் சூழ் வானம்", "மூடுபனி", "சாரல்", "மழை", "பனிப்பொழிவு", "புயல் மழை", "கடுங்காற்று"],
        .telugu:    ["నిర్మల ఆకాశం", "పాక్షిక మేఘావృతం", "మేఘావృతం", "పొగమంచు", "చిరుజల్లులు", "వర్షం", "హిమపాతం", "ఉరుముల వర్షం", "బలమైన గాలులు"],
        .urdu:      ["صاف آسمان", "جزوی ابر آلود", "ابر آلود", "دھند", "بوندا باندی", "بارش", "برف باری", "طوفانی بارش", "تیز ہوا"],
        .spanish:   ["Despejado", "Parcialmente nublado", "Nublado", "Niebla", "Llovizna", "Lluvia", "Nieve", "Tormenta", "Ventoso"],
        .french:    ["Dégagé", "Partiellement nuageux", "Nuageux", "Brouillard", "Bruine", "Pluie", "Neige", "Orage", "Venteux"],
        .german:    ["Klar", "Teilweise bewölkt", "Bewölkt", "Nebel", "Nieselregen", "Regen", "Schnee", "Gewitter", "Windig"],
        .russian:   ["Ясно", "Переменная облачность", "Облачно", "Туман", "Морось", "Дождь", "Снег", "Гроза", "Ветрено"],
        .italian:   ["Sereno", "Parzialmente nuvoloso", "Nuvoloso", "Nebbia", "Pioviggine", "Pioggia", "Neve", "Temporale", "Ventoso"],
        .greek:     ["Αίθριος", "Λίγα σύννεφα", "Συννεφιά", "Ομίχλη", "Ψιχάλα", "Βροχή", "Χιόνι", "Καταιγίδα", "Ανεμώδης"],
        .sinhala: ["පැහැදිලි අහස", "අර්ධ වලාකුළු", "වලාකුළු සහිත", "මීදුම", "පොද වැසි", "වැසි", "හිම", "ගිගුරුම් වැසි", "තද සුළං"],
        // check: Dhivehi
        .dhivehi: ["ސާފު އުޑު", "ބައެއް ވިލާ", "ވިލާގަނޑު", "ދުންފަނި", "ފޫދޫ ވާރޭ", "ވާރޭ", "ސްނޯ", "ގުގުރުމާ ވާރޭ", "ވަރުގަދަ ވައި"],
        .swahili: ["Anga safi", "Mawingu kiasi", "Mawingu", "Ukungu", "Manyunyu", "Mvua", "Theluji", "Mvua ya radi", "Upepo mkali"],
        .amharic: ["ጥርት ያለ ሰማይ", "በከፊል ደመናማ", "ደመናማ", "ጭጋግ", "ካፊያ", "ዝናብ", "በረዶ", "ነጎድጓዳማ ዝናብ", "ኃይለኛ ነፋስ"],
        // check: Tigrinya
        .tigrinya: ["ጽሩይ ሰማይ", "ብኸፊል ደበናዊ", "ደበናዊ", "ግመ", "ንእሽቶ ዝናብ", "ዝናብ", "በረድ", "ዝናብ ምስ ነጎዳ", "ብርቱዕ ንፋስ"],
        // check: Oromo
        .oromo: ["Samii qulqulluu", "Duumessa muraasa", "Duumessa", "Hurrii", "Rooba xiqqaa", "Rooba", "Cabbii", "Bakakkaa fi rooba", "Qilleensa jabaa"],
        // check: Somali
        .somali: ["Cir furan", "Daruur yar", "Daruur", "Ceeryaamo", "Roob yar", "Roob", "Baraf", "Onkod iyo roob", "Dabayl xoog leh"],
        // check: Yoruba
        .yoruba: ["Ojú ọ̀run mọ́", "Ìkùukùu díẹ̀", "Ìkùukùu", "Kùrukùru", "Òjò wíníwíní", "Òjò", "Yìnyín", "Ìjì àti àrá", "Afẹ́fẹ́ líle"],
        // check: Hausa
        .hausa: ["Sama a sarari", "Gajimare kaɗan", "Gajimare", "Hazo", "Yayyafi", "Ruwan sama", "Dusar ƙanƙara", "Tsawa da ruwa", "Iska mai ƙarfi"],
        // check: Igbo
        .igbo: ["Igwe doro anya", "Igwe ojii ntakịrị", "Igwe ojii", "Alụlụ", "Mmiri ozuzo nta", "Mmiri ozuzo", "Snoo", "Égbè eluigwe na mmiri", "Ifufe siri ike"],
        // check: Akan (Twi)
        .akan: ["Wim ho tew", "Omununkum kakra", "Omununkum", "Bɔ", "Nsuo nketenkete", "Nsuo", "Sukyerɛmma", "Aprannaa ne nsuo", "Mframa a ano yɛ den"],
        // check: Wolof
        .wolof: ["Asamaan bu set", "Ay niir", "Niir", "Xiin", "Taw bu tuuti", "Taw", "Neew", "Dënnu ak taw", "Ngelaw lu am doole"],
        // check: Kinyarwanda
        .kinyarwanda: ["Ikirere gikeye", "Ibicu bike", "Ibicu", "Igihu", "Imvura nke", "Imvura", "Urubura", "Inkuba n'imvura", "Umuyaga mwinshi"],
        // check: Zulu
        .zulu: ["Isibhakabhaka esicwebile", "Amafu athile", "Kunamafu", "Inkungu", "Ukukhemezela", "Imvula", "Iqhwa", "Isiphepho sokuduma", "Umoya onamandla"],
        // check: Xhosa
        .xhosa: ["Isibhakabhaka esicocekileyo", "Amafu ambalwa", "Kunamafu", "Inkungu", "Umkhumezelo", "Imvula", "Ikhephu", "Iindudumo nemvula", "Umoya onamandla"],
        // check: Shona
        .shona: ["Denga rakajeka", "Makore mashoma", "Makore", "Mhute", "Mvura inopfunha", "Mvura", "Sinou", "Kutinhira nemvura", "Mhepo ine simba"],
        .afrikaans: ["Helder", "Gedeeltelik bewolk", "Bewolk", "Mis", "Motreën", "Reën", "Sneeu", "Donderstorm", "Winderig"],
        // check: Malagasy
        .malagasy: ["Mazava ny lanitra", "Rahona kely", "Rahona", "Zavona", "Erika", "Orana", "Oram-panala", "Oram-baratra", "Rivotra mahery"],
        // check: Tamazight
        .tamazight: ["ⵉⴳⵏⵏⴰ ⵉⵚⴼⴰ", "ⴽⵔⴰ ⵏ ⵉⵙⵉⴳⵏⴰ", "ⵉⵙⵉⴳⵏⴰ", "ⴰⴳⵓ", "ⴰⵏⵥⴰⵔ ⵉⵎⵥⵥⵉⵏ", "ⴰⵏⵥⴰⵔ", "ⴰⴷⴼⵍ", "ⴰⵏⵥⴰⵔ ⴷ ⵓⵊⵊⵓⵊⵊ", "ⴰⴹⵓ ⵉⵊⵀⴷⵏ"],
        .arabic: ["صافٍ", "غائم جزئياً", "غائم", "ضباب", "رذاذ", "مطر", "ثلج", "عاصفة رعدية", "رياح قوية"],
        .persian: ["صاف", "نیمه‌ابری", "ابری", "مه", "نم‌نم باران", "باران", "برف", "رعد و برق", "باد شدید"],
        .hebrew: ["בהיר", "מעונן חלקית", "מעונן", "ערפל", "טפטוף", "גשם", "שלג", "סופת רעמים", "רוחות חזקות"],
        .turkish: ["Açık", "Parçalı bulutlu", "Bulutlu", "Sis", "Çisenti", "Yağmur", "Kar", "Gök gürültülü fırtına", "Rüzgârlı"],
        // check: Kurdish (Sorani)
        .kurdish: ["ساماڵ", "کەمێک هەور", "هەوراوی", "تەم", "نمە باران", "باران", "بەفر", "باران و هەورەتریشقە", "بای بەهێز"],
        // check: Pashto
        .pashto: ["صاف آسمان", "لږ ورېځې", "ورېځې", "لړه", "نرۍ باران", "باران", "واوره", "تندر او باران", "تېز باد"],
        .armenian: ["Պարզ", "Մասամբ ամպամած", "Ամպամած", "Մառախուղ", "Մաղող անձրև", "Անձրև", "Ձյուն", "Ամպրոպ", "Քամոտ"],
        .georgian: ["მოწმენდილი", "ნაწილობრივ მოღრუბლული", "მოღრუბლული", "ნისლი", "ჟინჟღილი", "წვიმა", "თოვლი", "ჭექა-ქუხილი", "ქარიანი"],
        .azerbaijani: ["Açıq", "Qismən buludlu", "Buludlu", "Duman", "Çiskin", "Yağış", "Qar", "İldırımlı yağış", "Küləkli"],
        // check: Kazakh
        .kazakh: ["Ашық", "Аздаған бұлт", "Бұлтты", "Тұман", "Сіркіреме жаңбыр", "Жаңбыр", "Қар", "Найзағай", "Желді"],
        .uzbek: ["Ochiq", "Qisman bulutli", "Bulutli", "Tuman", "Shivalama yomgʻir", "Yomgʻir", "Qor", "Momaqaldiroq", "Shamolli"],
        .chineseSimplified: ["晴", "多云", "阴", "雾", "毛毛雨", "雨", "雪", "雷阵雨", "大风"],
        .chineseTraditional: ["晴", "多雲", "陰", "霧", "毛毛雨", "雨", "雪", "雷陣雨", "強風"],
        .japanese: ["晴れ", "晴れ時々曇り", "曇り", "霧", "霧雨", "雨", "雪", "雷雨", "強風"],
        .korean: ["맑음", "구름 조금", "흐림", "안개", "이슬비", "비", "눈", "뇌우", "강풍"],
        .mongolian: ["Цэлмэг", "Багавтар үүлтэй", "Үүлэрхэг", "Манан", "Шиврээ бороо", "Бороо", "Цас", "Аянга", "Салхитай"],
        // check: Tibetan
        .tibetan: ["ནམ་དྭངས་པོ།", "སྤྲིན་ཉུང་ཉུང་།", "སྤྲིན་པ།", "ན་བུན།", "ཆར་ཟིམ་ཟིམ།", "ཆར་པ།", "ཁ་བ།", "འབྲུག་ཆར།", "རླུང་དྲག་པོ།"],
        .vietnamese: ["Trời quang", "Có mây rải rác", "Nhiều mây", "Sương mù", "Mưa phùn", "Mưa", "Tuyết", "Dông", "Gió mạnh"],
        .thai: ["ท้องฟ้าแจ่มใส", "มีเมฆบางส่วน", "มีเมฆมาก", "หมอก", "ฝนปรอย", "ฝน", "หิมะ", "พายุฝนฟ้าคะนอง", "ลมแรง"],
        // check: Lao
        .lao: ["ທ້ອງຟ້າແຈ່ມໃສ", "ມີເມກບາງສ່ວນ", "ມີເມກຫຼາຍ", "ໝອກ", "ຝົນປອຍ", "ຝົນ", "ຫິມະ", "ພາຍຸຟ້າຮ້ອງ", "ລົມແຮງ"],
        // check: Khmer
        .khmer: ["មេឃស្រឡះ", "មានពពកខ្លះ", "មានពពក", "អ័ព្ទ", "ភ្លៀងរលឹម", "ភ្លៀង", "ព្រិល", "ព្យុះផ្គររន្ទះ", "ខ្យល់ខ្លាំង"],
        // check: Burmese
        .burmese: ["ကောင်းကင်ကြည်", "တိမ်အနည်းငယ်", "တိမ်ထူ", "မြူ", "မိုးဖွဲ", "မိုး", "နှင်း", "မိုးကြိုးမုန်တိုင်း", "လေပြင်း"],
        .indonesian: ["Cerah", "Cerah berawan", "Berawan", "Kabut", "Gerimis", "Hujan", "Salju", "Badai petir", "Berangin"],
        .malay: ["Cerah", "Berawan sebahagian", "Berawan", "Kabus", "Gerimis", "Hujan", "Salji", "Ribut petir", "Berangin"],
        .filipino: ["Maaliwalas", "Bahagyang maulap", "Maulap", "Hamog", "Ambon", "Ulan", "Niyebe", "Bagyong may kulog", "Mahangin"],
        .portuguese: ["Céu limpo", "Parcialmente nublado", "Nublado", "Nevoeiro", "Chuvisco", "Chuva", "Neve", "Trovoada", "Ventoso"],
        .welsh: ["Clir", "Rhannol gymylog", "Cymylog", "Niwl", "Glaw mân", "Glaw", "Eira", "Storm fellt a tharanau", "Gwyntog"],
        .irish: ["Glan", "Scamallach go páirteach", "Scamallach", "Ceo", "Ceobhrán", "Báisteach", "Sneachta", "Stoirm toirní", "Gaofar"],
        .basque: ["Oskarbi", "Hodei gutxi", "Hodeitsu", "Lainoa", "Zirimiria", "Euria", "Elurra", "Ekaitza", "Haizetsu"],
        .icelandic: ["Heiðskírt", "Hálfskýjað", "Skýjað", "Þoka", "Súld", "Rigning", "Snjókoma", "Þrumuveður", "Hvasst"],
        // check: Yiddish
        .yiddish: ["קלאָר", "טיילווײַז פֿאַרוואָלקנט", "פֿאַרוואָלקנט", "נעפּל", "דריבנע רעגן", "רעגן", "שניי", "דונערשטורעם", "ווינטיק"],
        // check: Latin
        .latin: ["Serenum", "Partim nubilum", "Nubilum", "Nebula", "Pluvia tenuis", "Pluvia", "Nix", "Procella cum tonitru", "Ventosum"],
        .esperanto: ["Klara", "Parte nuba", "Nuba", "Nebulo", "Pluveto", "Pluvo", "Neĝo", "Fulmotondro", "Venta"],
        // check: Quechua
        .quechua: ["Ch'uwa hanaq pacha", "Pisi phuyu", "Phuyusapa", "Phuyu pampa", "Chirapa", "Para", "Rit'i", "Illapa paramanta", "Sinchi wayra"],
        // check: Navajo
        .navajo: ["Yá hadeesdlíí'", "K'os ałts'íísí", "K'os", "Áhí", "Nahółtsoii", "Nahałtin", "Yas", "Ii'ni' dóó nahałtin", "Níyol"],
        // check: Cherokee
        .cherokee: ["ᎤᏩᏍᏗ ᎦᎸᎳᏗ", "ᎤᎶᎩᎸ ᎤᏍᏗ", "ᎤᎶᎩᎸ", "ᎤᎦᎾᏍᏓ", "ᎤᏍᏗ ᎠᎦᏍᎬ", "ᎠᎦᏍᎬ", "ᎦᏃᏥ", "ᎠᏴᏓᏆᎶᏍᎬ", "ᎤᏃᎴ"],
        // check: Inuktitut
        .inuktitut: ["ᓯᓚ ᓈᒻᒪᑦᑐᖅ", "ᓄᕗᔭᖃᖅᑐᖅ ᐃᓚᖓᓂ", "ᓄᕗᔭᖅᑐᖅ", "ᑕᕐᑐᖅ", "ᓯᓚᓗᐊᓘᑉ", "ᓯᓚᓗᒃ", "ᐊᐳᑦ", "ᑲᓪᓕᖅᑐᖅ", "ᐊᓄᕐᓂᖅᑐᖅ"],
        // check: Hawaiian
        .hawaiian: ["Lani kālaʻe", "Ao kakaʻikahi", "Ao poʻipū", "Ohu", "Ua kilikilihune", "Ua", "Hau", "Hekili me ka ua", "Makani ikaika"],
        // check: Māori
        .maori: ["Mārama", "Kapua iti", "Kapua", "Kohu", "Ua kōpatapata", "Ua", "Hukarere", "Āwhā whatitiri", "Hau kaha"],
    ]

    func defaultWord(_ language: Language) -> String {
        let index = Self.allCases.firstIndex(of: self) ?? 0
        let words = Self.table[language] ?? Self.table[.english]!
        return index < words.count ? words[index] : rawValue
    }
}

// MARK: - The pictures you can replace

nonisolated struct PictureSlot: Identifiable {
    enum Group: String, CaseIterable { case day = "Day", night = "Night", other = "Other" }

    /// Also the name of the built-in picture in the widget's Assets.xcassets.
    let id: String
    let title: String
    let group: Group

    static let all: [PictureSlot] = [
        .init(id: "clear",              title: "Clear",          group: .day),
        .init(id: "partly-cloudy",      title: "Partly cloudy",  group: .day),
        .init(id: "cloudy",             title: "Cloudy",         group: .day),
        .init(id: "fog",                title: "Fog",            group: .day),
        .init(id: "drizzle",            title: "Drizzle",        group: .day),
        .init(id: "rain",               title: "Rain",           group: .day),
        .init(id: "snow",               title: "Snow",           group: .day),
        .init(id: "thunderstorm",       title: "Thunderstorm",   group: .day),
        .init(id: "windy-day",          title: "Windy",          group: .day),

        .init(id: "clear-night",        title: "Clear",          group: .night),
        .init(id: "partly-cloudy-night", title: "Partly cloudy", group: .night),
        .init(id: "cloudy-night",       title: "Cloudy",         group: .night),
        .init(id: "fog-night",          title: "Fog",            group: .night),
        .init(id: "drizzle-night",      title: "Drizzle",        group: .night),
        .init(id: "rain-night",         title: "Rain",           group: .night),
        .init(id: "snow-night",         title: "Snow",           group: .night),
        .init(id: "thunderstorm-night", title: "Thunderstorm",   group: .night),
        .init(id: "windy-night",        title: "Windy",          group: .night),

        .init(id: "unknown",            title: "No connection",  group: .other),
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
