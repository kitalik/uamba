import Foundation

public enum Lang: String, CaseIterable {
    case en, ru, uk
    public var isCyrillic: Bool { self != .en }
    /// Надпись в строке меню.
    public var badge: String { switch self { case .en: "EN"; case .ru: "RU"; case .uk: "UA" } }
}

/// Одно нажатие печатной клавиши: физическая клавиша и модификаторы, без привязки к языку.
public struct Stroke: Hashable {
    public var key: UInt16, shift: Bool, caps: Bool
    public init(key: UInt16, shift: Bool, caps: Bool = false) { self.key = key; self.shift = shift; self.caps = caps }
}

/// Что печатает каждая клавиша в установленной у пользователя раскладке.
public struct KeyMap {
    private var table: [Stroke: String]
    private var inverse: [Character: Stroke] = [:]
    public init(table: [Stroke: String]) {
        self.table = table
        for (s, t) in table where !s.caps && t.count == 1 {
            // Клавиша 10 есть только на европейских клавиатурах, поэтому она в последнюю очередь.
            func rank(_ x: Stroke) -> (Int, Int, UInt16) { (x.key == 10 ? 1 : 0, x.shift ? 1 : 0, x.key) }
            if let old = inverse[Character(t)], rank(old) <= rank(s) { continue }
            inverse[Character(t)] = s
        }
    }
    public func text(_ s: Stroke) -> String { table[s] ?? "" }
    public func text(_ s: [Stroke]) -> String { s.map { text($0) }.joined() }
    public func stroke(_ c: Character) -> Stroke? { inverse[c] ?? (c == "'" ? inverse["ʼ"] : nil) }
}
