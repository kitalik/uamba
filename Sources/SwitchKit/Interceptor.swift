import AppKit
import ApplicationServices
import Carbon

/// Получает нажатия клавиш, спрашивает `Typist`, что исправить, и печатает исправление вместо пользователя.
public final class Interceptor {
    /// Метка наших собственных нажатий, чтобы не обрабатывать их второй раз.
    static let mark: Int64 = 0x4C535731

    public let typist: Typist
    public var paused = true { didSet { typist.reset() } }
    public var excluded = false { didSet { typist.autoFix = autoFix && !excluded; typist.reset() } }
    public var autoFix = true { didSet { typist.autoFix = autoFix && !excluded } }
    /// Сменить раскладку в системе.
    public var selectLayout: (Lang) -> Void = { _ in }
    public var onLanguage: (Lang) -> Void = { _ in }
    /// Адресная строка браузера: дописанный хвост подсказки выделен и съедает первое стирание.
    public var hasInlineSuggestion: () -> Bool = { false }
    public var selectedText: () -> String? = { nil }

    private let source = CGEventSource(stateID: .privateState)
    private var optionDown: TimeInterval?
    private var shiftDown: TimeInterval?, lastShiftTap: TimeInterval = 0
    private var switchedAt: TimeInterval = 0
    private var selectedAll = false
    private var tap: CFMachPort?

    public init(typist: Typist) {
        self.typist = typist
        source?.userData = Self.mark
    }

    // MARK: системная подписка

    public func start() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [.keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: { proxy, type, event, ref in
            let me = Unmanaged<Interceptor>.fromOpaque(ref!).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                me.typist.reset()
                if let t = me.tap { CGEvent.tapEnable(tap: t, enable: true) }
                return Unmanaged.passUnretained(event)
            }
            return me.handle(type, event) { $0.tapPostEvent(proxy) } ? Unmanaged.passUnretained(event) : nil
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = t
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }
    public func stop() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false); CFMachPortInvalidate(t) }
        tap = nil
    }

    /// Раскладка, которую сообщает система. Сразу после нашей собственной смены сообщения запаздывают и сбивали бы с толку.
    public func systemLayout(_ l: Lang) {
        if ProcessInfo.processInfo.systemUptime - switchedAt > 0.6 { typist.layoutChanged(to: l) }
    }
    /// Включить раскладку `l` самим, как после исправления, чтобы запоздавшее сообщение системы не сбило пробу.
    public func prepare(_ l: Lang, expecting cyrillic: Lang) { typist.prepare(l, expecting: cyrillic); switched() }
    /// macOS может отключить перехват, если компьютер был занят. Включаем обратно.
    public func keepAlive() {
        if let t = tap, !CGEvent.tapIsEnabled(tap: t) { typist.reset(); CGEvent.tapEnable(tap: t, enable: true) }
    }

    // MARK: обработка

    /// Возвращает true, если исходное событие нужно пропустить дальше. `post` вставляет наши события перед ним.
    public func handle(_ type: CGEventType, _ e: CGEvent, post: (CGEvent) -> Void) -> Bool {
        if e.getIntegerValueField(.eventSourceUserData) == Self.mark || paused { return true }
        let now = ProcessInfo.processInfo.systemUptime
        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            optionDown = nil; shiftDown = nil; lastShiftTap = 0; typist.reset()
            return true
        case .flagsChanged: return flags(e, now, post)
        case .keyDown: return key(e, now, post)
        default: return true
        }
    }

    private func key(_ e: CGEvent, _ now: TimeInterval, _ post: (CGEvent) -> Void) -> Bool {
        optionDown = nil; shiftDown = nil; lastShiftTap = 0
        let code = Int(e.getIntegerValueField(.keyboardEventKeycode)), f = e.flags
        let allSelected = selectedAll; selectedAll = false
        if f.contains(.maskCommand) || f.contains(.maskControl) || f.contains(.maskAlternate) {
            selectedAll = f.contains(.maskCommand) && code == kVK_ANSI_A
            // Cmd+Backspace стирает строку, Option+Backspace — слово: дальше начинается новое.
            typist.reset(lineStart: selectedAll || code == kVK_Delete)
            return true
        }
        switch code {
        case kVK_Delete:
            if allSelected { typist.reset(lineStart: true) } else { typist.backspace() }
            return true
        case kVK_Space:
            finish(space: true, post)
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Tab:
            if f.contains(.maskShift), code != kVK_Tab { typist.reset(lineStart: true); return true }
            finish(space: false, post)
            return true
        case kVK_Escape, kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow, kVK_Home, kVK_End, kVK_PageUp, kVK_PageDown, kVK_ForwardDelete:
            typist.reset(); return true
        case 0...50: break
        default: return true      // цифровой блок, F-клавиши, громкость
        }
        let s = Stroke(key: UInt16(code), shift: f.contains(.maskShift), caps: f.contains(.maskAlphaShift))
        if let x = typist.type(s) { apply(x, post); return false }
        // Программы узнают о новой раскладке с задержкой. При быстрой печати знак мог бы проскочить в старой, поэтому печатаем его сами.
        if now - switchedAt < 0.4 {
            let t = typist.detector.maps[typist.current]!.text(s)
            if !t.isEmpty { insert(t, post); return false }
        }
        return true
    }

    private func flags(_ e: CGEvent, _ now: TimeInterval, _ post: (CGEvent) -> Void) -> Bool {
        let code = Int(e.getIntegerValueField(.keyboardEventKeycode)), f = e.flags
        let others: (CGEventFlags) -> Bool = { mine in
            ![CGEventFlags.maskCommand, .maskControl, .maskAlternate, .maskShift, .maskSecondaryFn].filter { $0 != mine }.allSatisfy { !f.contains($0) }
        }
        switch code {
        case kVK_Option, kVK_RightOption:
            shiftDown = nil; lastShiftTap = 0
            if f.contains(.maskAlternate) { optionDown = others(.maskAlternate) ? nil : now; return true }
            guard let t = optionDown, now - t < 0.4, !others(.maskAlternate) else { optionDown = nil; return true }
            optionDown = nil
            // Сначала отдаём отпускание Option, иначе стирание сработает как «Option+Backspace» и удалит слово целиком.
            if let c = e.copy() { c.setIntegerValueField(.eventSourceUserData, value: Self.mark); post(c) }
            if let x = typist.cycle() { apply(x, post) } else { switched() }
            return false
        case kVK_Shift, kVK_RightShift:
            optionDown = nil
            if f.contains(.maskShift) { shiftDown = others(.maskShift) ? nil : now; return true }
            guard let t = shiftDown, now - t < 0.3, !others(.maskShift) else { shiftDown = nil; lastShiftTap = 0; return true }
            shiftDown = nil
            guard now - lastShiftTap < 0.45 else { lastShiftTap = now; return true }
            lastShiftTap = 0
            if let c = e.copy() { c.setIntegerValueField(.eventSourceUserData, value: Self.mark); post(c) }
            // Перенос строки внутри выделения в мессенджере отправил бы сообщение, поэтому только одна строка.
            if !typist.isTypingWord, let sel = selectedText(), !sel.isEmpty, sel.count <= 2000 {
                if !sel.contains(where: \.isNewline), let t = typist.convert(selection: sel) { insert(t, post); switched() }
            } else if let x = typist.rewriteLast() { apply(x, post) }
            return false
        default:
            optionDown = nil; shiftDown = nil; lastShiftTap = 0
            return true
        }
    }

    private func finish(space: Bool, _ post: (CGEvent) -> Void) {
        let was = typist.current
        if let x = typist.finish(space: space) { apply(x, post) }
        else if typist.current != was { switched() }   // текст одинаков в обеих раскладках, но язык уже другой
    }
    private func switched() {
        switchedAt = ProcessInfo.processInfo.systemUptime
        selectLayout(typist.current); onLanguage(typist.current)
    }
    private func apply(_ x: Edit, _ post: (CGEvent) -> Void) {
        let extra = x.delete > 0 && hasInlineSuggestion() ? 1 : 0
        for _ in 0..<(x.delete + extra) { press(CGKeyCode(kVK_Delete), nil, post) }
        insert(x.insert, post)
        switched()
    }
    private func insert(_ text: String, _ post: (CGEvent) -> Void) {
        let u = Array(text.utf16)
        for i in stride(from: 0, to: u.count, by: 16) { press(0, Array(u[i..<min(i + 16, u.count)]), post) }
    }
    private func press(_ code: CGKeyCode, _ text: [UniChar]?, _ post: (CGEvent) -> Void) {
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { continue }
            e.flags = []
            e.setIntegerValueField(.eventSourceUserData, value: Self.mark)
            if let t = text { e.keyboardSetUnicodeString(stringLength: t.count, unicodeString: t) }
            post(e)
        }
    }
}

/// Запросы к чужим окнам через «Универсальный доступ». Ждём недолго: печать важнее.
public enum Focus {
    private static func element() -> AXUIElement? {
        let sys = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(sys, 0.08)
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(sys, kAXFocusedUIElementAttribute as CFString, &v) == .success, let v else { return nil }
        let e = v as! AXUIElement
        AXUIElementSetMessagingTimeout(e, 0.08)
        return e
    }
    public static func selectedText() -> String? {
        var v: CFTypeRef?
        guard let e = element(), AXUIElementCopyAttributeValue(e, kAXSelectedTextAttribute as CFString, &v) == .success else { return nil }
        return v as? String
    }
    public static func hasSelection() -> Bool {
        var v: CFTypeRef?
        guard let e = element(), AXUIElementCopyAttributeValue(e, kAXSelectedTextRangeAttribute as CFString, &v) == .success, let v else { return false }
        var r = CFRange()
        return AXValueGetValue(v as! AXValue, .cfRange, &r) && r.length > 0
    }
}
