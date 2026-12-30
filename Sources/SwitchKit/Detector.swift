import Foundation

/// Оценивает, на каком языке набрано слово, если прочитать одни и те же клавиши в каждой раскладке.
public final class Detector {
    public let maps: [Lang: KeyMap]
    public var langs: [Lang] { Lang.allCases.filter { maps[$0] != nil } }
    private var models: [Lang: Model] = [:]

    public init?(resources: URL, maps: [Lang: KeyMap]) {
        self.maps = maps
        for l in maps.keys {
            guard let m = Model(url: resources.appendingPathComponent("\(l.rawValue).bin")) else { return nil }
            models[l] = m
        }
    }

    private static func set(_ s: String) -> Set<String> { Set(s.split(whereSeparator: \.isWhitespace).map(String.init)) }
    /// Короткие слова решают почти всё в живой речи, а в словарях среди них много мусора, поэтому список ручной.
    static let short: [Lang: Set<String>] = [
        .en: set("""
        a i am an as at be by do go he hi if in is it me my no of ok on or so to up us we oh hm
        the and for are but not you all any can had her was one our out day get has him his how man new now old see two way who did its let
        put say she too use yes off why try big end far few got own pc tv id ai add ago ask bad bag bed bit box boy bus buy car cat cut dad dog
        due eat eye fan fix fly fun gym hey hot ice job key kid lot low map may men mom mix net nor odd pay pet per pop red run sad sea set sit six
        sky son sun keys rent tax tea ten tip top via war web win won yet zip bug log tab tag dev app fee ads
        """),
        .ru: set("""
        а б в ж и к о с у я бы вы да до ее ей ел же за из им их ко ли мы на не ни но ну об он от по со та те то ту ты уж хм эй эх это эту эта эти
        без был вам вас вот все всё где два для его ему ещё еще или как кто мне мой моя мою нас нам нет ним них они она оно под при про раз сам так
        там тем тех том тот три тут уже чем что чём щас ага дай дом год час ок над лет день мир сын шеф сыр был была было были быть тз смм кп фоп тц ндс зп сто олх тв сша ес всу мвд сми по лол мб пон лс
        """),
        .uk: set("""
        а б в є ж з и і й о у я бо ви де до ж за зі із її їй їм їх ми на не ні но ну об він от по та те ти то ту ті це цю ця ці чи що як аж би від він
        все всі дві для дні ким коли мій моя мою нам нас них ним ось під при про раз сам так там тим той том три тут хто цей час чим щоб яка яке які або
        але без був вам вас вже ваш два дім рік ок ага дай над син шеф мир ще хай сир мені тобі собі біля більше ніж ніч хіба крім тз смм кп фоп тц пдв зп сто олх тв сша єс зсу змі лол мб
        """),
    ]
    static let tech = set("""
    btn src px css html sql json xml api url npm npx git ssh cd ls pdf mp4 mp3 png jpg svg http https www ios mac usb gpu cpu ui ux seo smm crm cta ctr cpm cpc cpa roi utm
    kpi roas ltv faq nda ceo cto pr qa hr vpn dns sms gps nft usa uk eu diy ok fps kbps mbps ghz mhz hz px lufs webm mkv mov wav brb idk imo afaik lmk tbh ty np fyi btw dm pm am rn fr ngl ttyl sync async tsx jsx ts js py md env cfg cmd ctrl alt
    """)
    static let zones = set("com ua net org io ai app dev ru co me tv info")
    static let oneLetter: [Lang: Set<String>] = [.ru: set("а в и к о с у я"), .uk: set("а в є з і й о у я")]

    static func isLetter(_ c: Character, _ l: Lang) -> Bool {
        switch l {
        case .en: return ("a"..."z").contains(c)
        case .ru: return ("а"..."я").contains(c) || c == "ё"
        case .uk: return (("а"..."я").contains(c) && !"ыэъ".contains(c)) || "єіїґ".contains(c)
        }
    }
    /// Слово без знаков препинания по краям, в нижнем регистре.
    static func core(_ text: String, _ l: Lang) -> String {
        let s = Array(text.lowercased().replacingOccurrences(of: "ʼ", with: "'").replacingOccurrences(of: "’", with: "'"))
        guard let i = s.firstIndex(where: { isLetter($0, l) }), let j = s.lastIndex(where: { isLetter($0, l) }) else { return "" }
        let w = String(s[i...j])
        return l == .ru ? w.replacingOccurrences(of: "ё", with: "е") : w
    }
    private func listed(_ w: String, _ l: Lang) -> Bool { Self.short[l]!.contains(w) || (l == .en && Self.tech.contains(w)) }

    func known(_ w: String, _ l: Lang) -> Double {
        if listed(w, l) { return 3 }
        if models[l]!.hasWord(w) { return [1: 0, 2: 0.3, 3: 0.6][w.count] ?? 2.2 }
        let parts = w.split(whereSeparator: { $0 == "-" || $0 == "'" }).map(String.init)
        if parts.count > 1, parts.allSatisfy({ models[l]!.hasWord($0) || listed($0, l) }) { return 1.6 }
        return 0
    }
    /// Частое слово без посторонних знаков вплотную: «to» — да, «to`» — нет (это «ещё»).
    func isCommon(_ strokes: [Stroke], _ l: Lang) -> Bool {
        let t = maps[l]!.text(strokes)
        return !t.contains { "`§\\[]{}<>~|₴".contains($0) } && known(Self.core(t, l), l) >= 3
    }
    /// Оценка законченного слова: чем больше, тем правдоподобнее.
    func score(_ strokes: [Stroke], _ l: Lang) -> Double {
        let text = maps[l]!.text(strokes), c = Self.core(text, l)
        guard !c.isEmpty else { return -9 }
        if l == .en, c.contains(".") {      // адрес сайта: figma.com
            let p = c.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            if let z = p.last, Self.zones.contains(z), p.allSatisfy({ !$0.isEmpty && $0.allSatisfy { Self.isLetter($0, .en) || $0 == "-" || $0.isNumber } }) { return 1.5 }
        }
        let bad = c.filter { !Self.isLetter($0, l) && $0 != "-" && $0 != "'" }.count
        // Скобки, обратный апостроф и подобное вплотную к слову: скорее всего, это буква другой раскладки (х, ъ, ї, ё).
        let edge = min(2.5, text.reduce(0.0) { $0 + ("`§\\".contains($1) ? 2.2 : "[]{}<>~|₴".contains($1) ? 1 : 0) })
        // У частых коротких слов («где», «щас») редкие сочетания букв, это не должно им мешать.
        let k = known(c, l), like = models[l]!.likeness(c, whole: true)
        return (k >= 3 ? max(like, -2.8) : like) + k - 1.5 * Double(bad) - 1.2 * edge
    }
    /// Слово ещё печатается. Возвращает язык, только если в текущем такого начала нет, а в другом алфавите оно обычное.
    func midWord(_ strokes: [Stroke], current: Lang, lastCyrillic: Lang) -> Lang? {
        guard strokes.count >= 3, strokes.count <= 12 else { return nil }
        let cur = maps[current]!.text(strokes).lowercased()
        // Цифры, @, / и подобное: логин, путь, артикул. Не трогаем.
        guard !cur.contains(where: { $0.isNumber || "@/_=".contains($0) }) else { return nil }
        let here = Self.core(cur, current)
        if here.count == cur.count, models[current]!.hasPrefix(here) { return nil }
        let bad = here.filter { !Self.isLetter($0, current) && $0 != "-" && $0 != "'" }.count
        let hereScore = (here.isEmpty ? -7 : models[current]!.likeness(here, whole: false)) - Double(bad)
        var best: (Lang, Double)?
        for l in langs where l.isCyrillic != current.isCyrillic {
            let t = maps[l]!.text(strokes).lowercased(), c = Self.core(t, l)
            guard c.count == t.count, c.allSatisfy({ Self.isLetter($0, l) }), models[l]!.hasPrefix(c) else { continue }
            let v = models[l]!.likeness(c, whole: false) + (l == lastCyrillic ? 0.4 : 0)
            if v > (best?.1 ?? -.infinity) { best = (l, v) }
        }
        guard let b = best else { return nil }
        let need = strokes.count == 3 ? 3.4 : 1.8     // на трёх буквах решаем только в очевидных случаях
        return b.1 - hereScore > need ? b.0 : nil
    }
}
