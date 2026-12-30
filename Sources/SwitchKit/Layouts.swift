import Carbon
import Foundation

/// Раскладки, включённые в системе. Таблицы клавиш берутся у самой macOS, поэтому подходит любой вариант (Ukrainian, Ukrainian-PC, RussianWin…).
public final class Layouts {
    public struct Item { public let lang: Lang, id: String, source: TISInputSource, map: KeyMap }
    public let items: [Item]
    public var maps: [Lang: KeyMap] { Dictionary(uniqueKeysWithValues: items.map { ($0.lang, $0.map) }) }
    public var order: [Lang] { items.map(\.lang) }

    public init() {
        let filter = [kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
                      kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout as String] as CFDictionary
        let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource] ?? []
        var out: [Item] = []
        for s in list {
            guard let p = TISGetInputSourceProperty(s, kTISPropertyInputSourceLanguages),
                  let first = (Unmanaged<CFArray>.fromOpaque(p).takeUnretainedValue() as? [String])?.first,
                  let lang = Lang(rawValue: String(first.prefix(2))), !out.contains(where: { $0.lang == lang }),
                  let map = Self.map(s) else { continue }
            out.append(Item(lang: lang, id: Self.id(s), source: s, map: map))
        }
        items = out
    }
    static func id(_ s: TISInputSource) -> String {
        guard let p = TISGetInputSourceProperty(s, kTISPropertyInputSourceID) else { return "" }
        return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
    }
    static func map(_ s: TISInputSource) -> KeyMap? {
        guard let p = TISGetInputSourceProperty(s, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(p).takeUnretainedValue() as Data
        var t: [Stroke: String] = [:]
        let keys = (0...50).filter { ![36, 48].contains($0) }.map(UInt16.init)
        data.withUnsafeBytes { raw in
            let kl = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress!
            for k in keys { for shift in [false, true] { for caps in [false, true] {
                var dead: UInt32 = 0, len = 0, buf = [UniChar](repeating: 0, count: 4)
                let mods = UInt32((shift ? shiftKey : 0) | (caps ? alphaLock : 0)) >> 8
                let e = UCKeyTranslate(kl, k, UInt16(kUCKeyActionDown), mods, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &len, &buf)
                if e == noErr, len > 0 { t[Stroke(key: k, shift: shift, caps: caps)] = String(utf16CodeUnits: buf, count: len) }
            } } }
        }
        return KeyMap(table: t)
    }
    /// Язык, который сейчас включён в системе; nil, если выбрана посторонняя раскладка.
    public func current() -> Lang? {
        guard let s = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        let id = Self.id(s)
        return items.first { $0.id == id }?.lang
    }
    @discardableResult public func select(_ l: Lang) -> Bool {
        guard let i = items.first(where: { $0.lang == l }) else { return false }
        return TISSelectInputSource(i.source) == noErr
    }
}
