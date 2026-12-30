import Foundation
import SwitchKit

let root = FileManager.default.currentDirectoryPath
let layouts = Layouts()
print("раскладки:", layouts.items.map { "\($0.lang.badge)=\($0.id.split(separator: ".").last ?? "")" }.joined(separator: " "))
let t0 = Date()
let det: Detector = Detector(resources: URL(fileURLWithPath: root + "/Resources"), maps: layouts.maps)!
print("загрузка, мс:", Int(Date().timeIntervalSince(t0) * 1000))
let verbose = CommandLine.arguments.contains("-v")

/// Экран: печатает так, как это сделала бы macOS, и применяет правки.
final class Screen {
    let t: Typist; var text = ""; var midSwitches = 0; var manual = 0
    init(_ start: Lang) { t = Typist(detector: det, current: start, order: layouts.order); if let m = ProcessInfo.processInfo.environment["MARGIN"].flatMap(Double.init) { t.margin = m } }
    func apply(_ e: Edit) { precondition(e.delete <= text.count, "стирает лишнее: \(text) \(e)"); text.removeLast(e.delete); text += e.insert }
    func key(_ s: Stroke) {
        let cur = t.current
        if let e = t.type(s) { if verbose { print("      по ходу: \(cur.badge) \(text.split(separator: " ").last ?? "") → \(e.insert)") }; apply(e); midSwitches += 1 } else { text += det.maps[cur]!.text(s) }
    }
    func space() { if let e = t.finish(space: true) { apply(e) }; text += " " }
    func enter() { if let e = t.finish(space: false) { apply(e) } }
}
func strokes(_ w: String, _ l: Lang) -> [Stroke]? { let r = w.map { det.maps[l]!.stroke($0) }; return r.contains { $0 == nil } ? nil : r.map { $0! } }
func norm(_ s: String) -> String { s.replacingOccurrences(of: "ʼ", with: "'") }
func lines(_ f: String) -> [String] { (try! String(contentsOfFile: root + "/data/tests/" + f, encoding: .utf8)).split(separator: "\n").map(String.init) }

/// Фраза с метками языка слов. Переключать руками некому: всё решает программа.
var clicked = false   // начинаем после щелчка мышью: неизвестно, что перед курсором
func type(_ words: [(String, Lang)], from start: Lang) -> (out: [String], mid: Int) {
    let s = Screen(start); s.t.reset(lineStart: !clicked)
    for (i, (w, l)) in words.enumerated() { strokes(w, l)!.forEach(s.key); if i < words.count - 1 { s.space() } }
    s.enter(); return (norm(s.text).components(separatedBy: " "), s.midSwitches)
}
var worst = 0.0
func report(_ name: String, _ cases: [([(String, Lang)], Lang)]) {
    var ok = 0, all = 0, mid = 0, bad: [String: Int] = [:]
    for (ws, st) in cases {
        guard ws.allSatisfy({ strokes($0.0, $0.1) != nil }) else { print("  пропуск, нет клавиш:", ws.map(\.0).joined(separator: " ")); continue }
        let t = Date(); let r = type(ws, from: st); worst = max(worst, Date().timeIntervalSince(t) / Double(ws.count)); mid += r.mid
        for (a, b) in zip(ws, r.out) { all += 1; if norm(a.0) == b { ok += 1 } else { bad["[\(st.badge)] \(a.0)→\(b)", default: 0] += 1 } }
    }
    print(String(format: "%@: %d/%d = %.1f%%  (по ходу слова: %d)", name, ok, all, 100 * Double(ok) / Double(max(all, 1)), mid))
    if !bad.isEmpty { print("     ", bad.sorted { $0.key < $1.key }.prefix(verbose ? 200 : 16).map { $0.key + ($0.value > 1 ? "×\($0.value)" : "") }.joined(separator: "; ")) }
}
func tag(_ s: String, _ l: Lang) -> [(String, Lang)] { s.split(separator: " ").map { (String($0), l) } }
for set in CommandLine.arguments.dropFirst().filter({ $0 != "-v" }).isEmpty ? ["a", "b"] : Array(CommandLine.arguments.dropFirst().filter { $0 != "-v" }) {
    print("— набор \(set)")
    for l in Lang.allCases {
        let ls = lines("\(set)_\(l.rawValue).txt")
        report("  неверная раскладка, пишу \(l.badge)", ls.flatMap { s in Lang.allCases.filter { $0 != l }.map { (tag(s, l), $0) } })
    }
    report("  верная раскладка, лишние правки", Lang.allCases.flatMap { l in lines("\(set)_\(l.rawValue).txt").map { (tag($0, l), l) } })
}
print("— слова не из словаря, раскладка верная")
for l in Lang.allCases { report("  \(l.badge)", lines("oov_\(l.rawValue).txt").flatMap { $0.split(separator: " ").map { ([(String($0), l)], l) } }) }
print("— слова не из словаря, раскладка НЕверная (сколько поймает само)")
for l in Lang.allCases { report("  \(l.badge)", lines("oov_\(l.rawValue).txt").flatMap { $0.split(separator: " ").map { ([(String($0), l)], l == .en ? .ru : .en) } }) }
print("— те же фразы сразу после щелчка мышью"); clicked = true
for l in Lang.allCases { let ls = ["a", "b", "c"].flatMap { lines("\($0)_\(l.rawValue).txt") }
    report("  неверная раскладка, пишу \(l.badge)", ls.flatMap { s in Lang.allCases.filter { $0 != l }.map { (tag(s, l), $0) } }) }
report("  верная раскладка", Lang.allCases.flatMap { l in ["a", "b", "c"].flatMap { lines("\($0)_\(l.rawValue).txt") }.map { (tag($0, l), l) } }); clicked = false
print("— слово другого языка внутри фразы")
func inside(_ ctx: String, _ c: Lang, _ l: Lang) {
    var words = Set<String>(); for f in ["a", "b", "c"] { for x in lines("\(f)_\(l.rawValue).txt") { x.split(separator: " ").forEach { words.insert(String($0)) } } }
    let list = words.sorted().filter { strokes($0, l) != nil }
    var end = 0, mid = 0, long = 0, bad: [String] = [], late: [String] = []
    for w in list {
        let s = Screen(c); for x in ctx.split(separator: " ") { strokes(String(x), c)!.forEach(s.key); s.space() }
        let m = s.midSwitches; strokes(w, l)!.forEach(s.key); let flipped = s.midSwitches > m; s.space()
        if norm(s.text) == norm(ctx + " " + w + " ") { end += 1 } else { bad.append("\(w)→\(s.text.split(separator: " ").last ?? "")") }
        if w.count >= 5 { long += 1; if flipped { mid += 1 } else { late.append(w) } }
    }
    print("  \(l.badge) внутри \(c.badge): \(end)/\(list.count); длинные по ходу слова: \(mid)/\(long)"); if !bad.isEmpty { print("      не поймал:", bad.prefix(30).joined(separator: "; ")) }
    if verbose { print("      только по пробелу:", late.prefix(60).joined(separator: " ")) }
}
inside("я хочу сегодня написать", .ru, .en); inside("я хочу сьогодні написати", .uk, .en); inside("i want to write", .en, .ru); inside("i want to write", .en, .uk)
print("— обрывки слов (курсор поставили в середину слова), раскладка верная"); clicked = true
for (l, t) in [(Lang.ru, "ть ся ет ут ит ат ем им ом ам ы и а о е ой ый ая ое ие ия ов ев ей ам ями ого его ому ему ых их ство ние ность тель ли бы ешь ишь ете ите ал ил ел ть-то шь лся лась лись вший ным ные ную"),
               (.uk, "ти ся є ють ить ать ємо имо ом ам і и а о е ий ої ого ому их ів їв ей ями ство ння ість тель чи би єш иш єте ите ав ив ла ли лися вся ним ні ну ку ці"),
               (.en, "ing ed er es s ly tion ment ness able ful less est al ty ry nt ts ck th he ion ate ize ous ive ism ist en or ar d n t rs ings")] {
    report("  \(l.badge)", t.split(separator: " ").map { ([(String($0), l)], l) })
}
clicked = false
print("— вперемешку, без ручных переключений")
report("  смесь", lines("mix.txt").map { s in
    let ws = s.split(separator: " ").map { p -> (String, Lang) in let q = p.split(separator: ":", maxSplits: 1); return (String(q[1]), Lang(rawValue: String(q[0]))!) }
    return (ws, ws[0].1)
})
print(String(format: "— худшее время на слово: %.3f мс", worst * 1000))

print("— жесты")
var fails = 0
func check(_ n: String, _ a: String, _ b: String) { let ok = norm(a) == b; if !ok { fails += 1 }; print("  \(ok ? "ок " : "НЕТ") \(n): «\(a)»" + (ok ? "" : " вместо «\(b)»")) }
let after = { (l: Lang) in layouts.order[(layouts.order.firstIndex(of: l)! + 1) % layouts.order.count] }
do { // Option посреди слова обходит все языки и возвращается
    let s = Screen(.ru); strokes("мир", .ru)!.forEach(s.key)
    var l = Lang.ru
    for _ in 0..<3 { l = after(l); s.apply(s.t.cycle()!); check("Option → \(l.badge)", s.text, norm(det.maps[l]!.text(strokes("мир", .ru)!))) }
}
do { // Option после пробела не трогает готовое слово
    let s = Screen(.ru); strokes("привет", .ru)!.forEach(s.key); s.space()
    check("Option после пробела, правки нет", s.t.cycle() == nil ? s.text : "правка", "привет ")
}
do { // после ручного выбора слово не переделывается обратно
    let s = Screen(.ru); strokes("ghbdtn", .en)!.forEach(s.key)
    check("сразу по-русски", s.text, "привет")
    let e = Screen(.en); strokes("при", .ru)!.prefix(2).forEach(e.key); while e.t.current != .ru { if let x = e.t.cycle() { e.apply(x) } }
    strokes("при", .ru)!.suffix(1).forEach(e.key); e.space(); check("Option до RU посреди слова", e.text, "при ")
}
do { // двойной Shift после пробела
    let s = Screen(.uk); strokes("сын", .ru)!.forEach(s.key); s.space()
    s.text = ""; s.t.reset(); s.t.autoFix = false; while s.t.current != .uk { _ = s.t.cycle() }
    strokes("сын", .ru)!.forEach(s.key); s.space(); s.apply(s.t.rewriteLast()!)
    check("двойной Shift", s.text, "сын ")
}
do { // стёрли пробел и дописали
    let s = Screen(.en); strokes("привет", .ru)!.forEach(s.key); s.space()
    s.text.removeLast(); s.t.backspace(); strokes("ик", .ru)!.forEach(s.key); s.space(); check("вернулся в слово", s.text, "приветик ")
}
do { let t = Typist(detector: det, current: .en, order: layouts.order); check("выделенный RU", t.convert(selection: "ghbdtn? rfr ltkf&") ?? "", "привет, как дела?"); check("выделенный UA", t.convert(selection: "ghbdsn? zr cghfdb&") ?? "", "привіт, як справи?"); check("выделенный EN", t.convert(selection: "пщщв ьщктштп") ?? "", "good morning") }
do { let s = Screen(.en); s.t.fixRuUk = false; strokes("привіт", .uk)!.forEach(s.key); s.space(); print("  без авто RU↔UA из EN:", s.text) }
do { // правку, внесённую пробелом, Option отменяет целиком: проверяем на всех словах наборов
    var n = 0, wrong: [String] = []
    for l in Lang.allCases { for f in ["a", "b", "c"] { for line in lines("\(f)_\(l.rawValue).txt") { for start in Lang.allCases where start != l {
        let s = Screen(start)
        for w in line.split(separator: " ") {
            guard let k = strokes(String(w), l) else { continue }
            k.forEach(s.key); let shown = s.text, lang = s.t.current; s.space()
            if s.text != shown + " ", s.text.split(separator: " ").last != shown.split(separator: " ").last {
                n += 1; if let e = s.t.cycle() { s.apply(e) }
                if s.text != shown + " " || s.t.current != lang { wrong.append("«\(shown)» → «\(s.text)»") }
                break
            }
        }
    } } } }
    print("— Option после правки пробелом вернул набранное: \(n - wrong.count) из \(n)"); wrong.prefix(5).forEach { print("   ", $0) }; fails += wrong.count
}
/// Случайные действия. На экране всегда должны оставаться ровно те клавиши, что нажали, в чтении одного из языков.
do {
    struct Rng: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s } }
    var g = Rng(s: 20261229), lost = 0, stuck = 0, probes = 0
    let pool = Lang.allCases.flatMap { l in ["a", "b", "c"].flatMap { lines("\($0)_\(l.rawValue).txt") }.flatMap { $0.split(separator: " ").compactMap { strokes(String($0), l) } } }
    let gap = Stroke(key: 49, shift: false)
    for _ in 0..<1500 {
        let s = Screen(Lang.allCases.randomElement(using: &g)!); var keys: [Stroke] = []; s.t.reset()
        for _ in 0..<12 {
            switch Int.random(in: 0..<14, using: &g) {
            case 0...5: for k in pool.randomElement(using: &g)! { s.key(k); keys.append(k) }
            case 6...7: s.space(); keys.append(gap)
            case 8: for _ in 0..<Int.random(in: 1...9, using: &g) where !s.text.isEmpty { s.text.removeLast(); keys.removeLast(); s.t.backspace() }
            case 9: for _ in 0..<Int.random(in: 1...4, using: &g) { s.t.backspace() }; s.text = ""; keys = []; s.t.reset()   // стёрли всё и ещё немного
            case 10: if let e = s.t.cycle() { s.apply(e) }
            case 11: if let e = s.t.rewriteLast() { s.apply(e) }
            case 12: s.t.layoutChanged(to: Lang.allCases.randomElement(using: &g)!)
            default: s.t.reset()                                                          // щелчок мышью или другое окно
            }
            let ok = s.text.count == keys.count && zip(s.text, keys).allSatisfy { c, k in k == gap ? c == " " : Lang.allCases.contains { det.maps[$0]!.text(k) == String(c) } }
            if !ok { lost += 1; if lost <= 3 { print("  ПОРЧА: «\(s.text)»") }; break }
        }
        // После любой истории два новых слова должны исправиться сами.
        s.space(); probes += 1
        let target = Bool.random(using: &g); let w = target ? ("завтра", Lang.ru) : ("tomorrow", Lang.en)
        while s.t.current.isCyrillic == target { _ = s.t.cycle() }
        for x in [w.0, w.0] { strokes(x, w.1)!.forEach(s.key); s.space() }
        if !norm(s.text).hasSuffix("\(w.0) \(w.0) ") { stuck += 1; if stuck <= 5 { print("  ЗАЛИПЛО: «\(s.text.suffix(40))» [\(s.t.current.badge)]") } }
    }
    print("— случайный набор: порча текста \(lost), залипаний \(stuck) из \(probes)"); fails += lost + stuck
}
print(fails == 0 ? "жесты: всё верно" : "жесты: ошибок \(fails)")
