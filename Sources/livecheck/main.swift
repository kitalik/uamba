// Настоящие события клавиш → перехватчик → настоящее текстовое поле macOS. Системный перехват и системную раскладку не трогает.
import AppKit
import Carbon
import SwitchKit
import WebKit

let layouts = Layouts()
let det: Detector = Detector(resources: URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/Resources"), maps: layouts.maps)!
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 600, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
let field = NSTextView(frame: window.contentView!.bounds)
field.isAutomaticSpellingCorrectionEnabled = false; field.isAutomaticQuoteSubstitutionEnabled = false; field.isAutomaticTextReplacementEnabled = false
window.contentView!.addSubview(field); window.makeFirstResponder(field)

final class Rig {
    let i: Interceptor; var system: Lang; var log: [Lang] = []
    let src = CGEventSource(stateID: .privateState)
    init(_ start: Lang) {
        system = start; i = Interceptor(typist: Typist(detector: det, current: start, order: layouts.order)); i.paused = false
        i.selectLayout = { [unowned self] l in self.system = l; self.log.append(l) }
        field.string = ""
    }
    /// Систему здесь заменяем мы: она бы привязала событие к окну с фокусом. Знаки, клавиша и модификаторы — из самого события.
    func deliver(_ e: CGEvent) {
        guard e.type == .keyDown, let n = NSEvent(cgEvent: e), let c = n.characters,
              let v = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: n.modifierFlags, timestamp: n.timestamp, windowNumber: window.windowNumber,
                                       context: nil, characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: n.keyCode) else { return }
        field.keyDown(with: v)
    }
    func send(_ e: CGEvent, _ type: CGEventType, text: String? = nil) {
        if i.handle(type, e, post: deliver) {
            if let t = text { let u = Array(t.utf16); e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u) }
            deliver(e)
        }
    }
    func key(_ s: Stroke) {
        let e = CGEvent(keyboardEventSource: src, virtualKey: s.key, keyDown: true)!; e.flags = s.shift ? .maskShift : []
        send(e, .keyDown, text: det.maps[system]!.text(s))    // так знак напечатала бы текущая раскладка
    }
    func raw(_ code: Int) { let e = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(code), keyDown: true)!; e.flags = []; send(e, .keyDown) }
    func tapKey(_ code: Int, _ f: CGEventFlags) {
        for down in [true, false] { let e = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(code), keyDown: down)!; e.type = .flagsChanged; e.flags = down ? f : []; send(e, .flagsChanged) }
    }
    /// Cmd+A и Delete: текст стёрт одним махом.
    func wipe() {
        let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true)!; e.flags = .maskCommand; _ = i.handle(.keyDown, e, post: deliver)
        field.selectAll(nil); raw(kVK_Delete)
    }
    func type(_ s: String, _ l: Lang) { for c in s { c == " " ? raw(kVK_Space) : key(det.maps[l]!.stroke(c)!) } }
}
if CommandLine.arguments.contains("--layouts") {   // на долю секунды меняет настоящую раскладку и возвращает как было
    let was = layouts.current(); var ok = true
    for l in layouts.order { let done = layouts.select(l); usleep(60_000); let now = layouts.current(); ok = ok && done && now == l; print("  \(l.badge): \(now == l ? "ок" : "НЕТ")") }
    if let w = was { layouts.select(w); usleep(60_000); print("  вернул \(w.badge):", layouts.current() == w ? "ок" : "НЕТ") }
    exit(ok ? 0 : 1)
}
var bad = 0
func check(_ n: String, _ want: String, _ r: Rig, _ lang: Lang) {
    let got = field.string.replacingOccurrences(of: "ʼ", with: "'"), ok = got == want && r.system == lang
    if !ok { bad += 1 }
    if ok, got.count > 80 { print("ок  \(n) [\(r.system.badge)]"); return }
    print("\(ok ? "ок " : "НЕТ") \(n): «\(got.replacingOccurrences(of: "\n", with: "⏎"))» [\(r.system.badge)]" + (ok ? "" : " вместо «\(want)» [\(lang.badge)]"))
}
do { let r = Rig(.en); r.type("привет, как дела? ", .ru); check("EN → русский", "привет, как дела? ", r, .ru) }
do { let r = Rig(.en); r.type("привіт, як справи? ", .uk); check("EN → украинский", "привіт, як справи? ", r, .uk) }
do { let r = Rig(.ru); r.type("Hello, how are you? ", .en); check("RU → английский", "Hello, how are you? ", r, .en) }
do { let r = Rig(.uk); r.type("ты где ", .ru); check("исправление назад", "ты где ", r, .ru) }
do { let r = Rig(.en); r.type("нет", .ru); r.raw(kVK_Return); check("Enter: исправлено до отправки", "нет\n", r, .ru) }
do { let r = Rig(.ru); r.type("скинь ", .ru); r.type("link ", .en); r.type("на ", .ru); r.type("google ", .en); check("вперемешку", "скинь link на google ", r, .en) }
do { let r = Rig(.ru); r.type("мир", .ru); r.tapKey(kVK_Option, .maskAlternate); check("Option посреди слова", "vbh", r, .en) }
do { let r = Rig(.ru); r.type("мир ", .ru); r.tapKey(kVK_Option, .maskAlternate); r.type("ok ", .en); check("Option между словами", "мир ok ", r, .en) }
do { let r = Rig(.ru); r.tapKey(kVK_Option, .maskAlternate); r.tapKey(kVK_Option, .maskAlternate); r.tapKey(kVK_Option, .maskAlternate); check("три Option по кругу", "", r, .ru); print("    порядок:", r.log.map(\.badge).joined(separator: " → ")) }
do { let r = Rig(.uk); r.i.autoFix = false; r.type("сын ", .ru); r.tapKey(kVK_Shift, .maskShift); r.tapKey(kVK_Shift, .maskShift); check("Shift дважды", "сын ", r, .ru) }
do { let r = Rig(.ru); r.type("да ", .ru); r.tapKey(kVK_Shift, .maskShift); r.type("нет", .ru); check("один Shift ничего не меняет", "да нет", r, .ru) }
do { let r = Rig(.en); r.i.excluded = true; r.type("привет ", .ru); check("исключённая программа", "ghbdtn ", r, .en) }
do { let r = Rig(.en); r.i.paused = true; r.type("привет ", .ru); check("пауза", "ghbdtn ", r, .en) }
do { let r = Rig(.en); r.type("при", .ru); r.raw(kVK_Delete); r.raw(kVK_Delete); r.raw(kVK_Delete); r.type("hello ", .en); check("стёр и начал заново", "hello ", r, .en) }
do {
    let r = Rig(.en); let t = Date(); let s = String(repeating: "привет как дела сегодня всё хорошо ", count: 40); r.type(s, .ru)
    check("1400 знаков подряд", s, r, .ru); print(String(format: "    в среднем %.2f мс на клавишу вместе с полем", Date().timeIntervalSince(t) * 1000 / Double(s.count)))
}
print("— стёр и пишу заново (жалоба 29.12)")
do { let r = Rig(.en); r.type("test ", .en); r.wipe(); r.type("привет ", .ru); check("Cmd+A, Delete, новое слово", "привет ", r, .ru) }
do { let r = Rig(.en); r.type("ok ", .en); for _ in 0..<9 { r.raw(kVK_Delete) }; r.type("привет ", .ru); check("Backspace с запасом", "привет ", r, .ru) }
do { let r = Rig(.en); r.i.autoFix = false; r.wipe(); r.type("привет", .ru); r.tapKey(kVK_Option, .maskAlternate); check("стёр, набрал, Option", "привет", r, .uk) }
do { let r = Rig(.ru); r.type("привет", .ru); for _ in 0..<8 { r.raw(kVK_Delete) }; r.type("english ", .en); check("вытер и пишу на другом языке", "english ", r, .en) }
do { let r = Rig(.en); r.i.autoFix = false; r.type("привет ", .ru); r.tapKey(kVK_Option, .maskAlternate); check("каша, пробел, Option", "привет ", r, .ru) }
do { let r = Rig(.ru); r.type("привет ", .ru); r.tapKey(kVK_Option, .maskAlternate); check("нормальное слово, пробел, Option", "привет ", r, .en) }
do { // запоздалое системное уведомление о нашей же смене раскладки не должно сбивать
    let r = Rig(.en); r.type("прив", .ru); r.i.systemLayout(.en); r.type("ет ", .ru); check("запоздалое уведомление", "привет ", r, .ru) }
do { let r = Rig(.ru); r.type("я хочу написать ", .ru); r.type("english ", .en); r.type("слово посреди ", .ru); r.type("text ", .en); r.type("и дальше ", .ru); check("английские слова посреди русского", "я хочу написать english слово посреди text и дальше ", r, .ru) }
print("— пробел исправил не то (жалоба 30.12)")
do { let r = Rig(.ru); r.type("ру ", .ru); check("«ру» исправилось само", "he ", r, .en)
     r.tapKey(kVK_Option, .maskAlternate); check("Option вернул набранное", "ру ", r, .ru)
     r.type("сайт ", .ru); check("дальше пишу по-русски", "ру сайт ", r, .ru) }
do { let r = Rig(.ru); r.type("ру ", .ru); var seen: [String] = []
     for _ in 0..<4 { r.tapKey(kVK_Option, .maskAlternate); seen.append(field.string + r.system.badge) }
     let ok = Set(seen.prefix(3)).count == 3 && seen[3] == seen[0]; if !ok { bad += 1 }; print("\(ok ? "ок " : "НЕТ") Option перебирает варианты: \(seen.joined(separator: " → "))") }
do { let r = Rig(.ru); r.type("вот ", .ru); r.type("ру ", .ru); if field.string != "вот ру " { r.tapKey(kVK_Option, .maskAlternate) }; r.type("домен ", .ru); check("«ру» посреди фразы", "вот ру домен ", r, .ru) }
do { let r = Rig(.ru); r.type("ру  ", .ru); r.tapKey(kVK_Option, .maskAlternate); check("после второго пробела меняется только язык", "he  ", r, layouts.order[(layouts.order.firstIndex(of: .en)! + 1) % layouts.order.count]) }
do { let r = Rig(.en); r.type("привет ", .ru); r.tapKey(kVK_Option, .maskAlternate); check("длинное слово, исправленное по ходу, Option не портит", "привет ", r, .en) }
do { let r = Rig(.ru); r.type("ру ", .ru); r.tapKey(kVK_Option, .maskAlternate); r.raw(kVK_Delete); r.type("ка ", .ru); check("вернул, стёр пробел, дописал", "рука ", r, .ru) }
print(bad == 0 ? "ВСЁ ВЕРНО" : "ОШИБОК: \(bad)")
exit(bad == 0 ? 0 : 1)
