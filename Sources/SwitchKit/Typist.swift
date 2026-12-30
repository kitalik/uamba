import Foundation

/// Что сделать с текстом на экране: стереть `delete` знаков и вставить `insert`.
public struct Edit: Equatable {
    public var delete: Int, insert: String
}

/// Помнит последние набранные слова и решает, когда и что исправить. Ничего не знает о macOS, поэтому проверяется тестами.
public final class Typist {
    struct Word { var strokes: [Stroke] = []; var screen = ""; var lang: Lang; var scores: [Lang: Double] = [:]; var locked = false; var gap = ""
        /// Человек перебирает варианты этого слова клавишей Option, уже поставив после него пробел.
        var cycling = false }

    public let detector: Detector
    public private(set) var current: Lang
    public var lastCyrillic: Lang
    public var autoFix = true          // менять раскладку самому
    public var fixRuUk = true          // различать русский и украинский самому
    /// Порядок перебора, как в системных настройках.
    public var order: [Lang]

    /// Насколько увереннее нужно быть, чтобы заменить на слово, которого нет в словаре.
    public var margin = 1.5

    private var word: Word
    private var past: [Word] = []
    /// Слова до правки, которую только что внёс пробел. Пока не нажато ничего другого, Option возвращает их.
    private var undo: [Word]?
    private var chosenByHand = false   // язык только что выбран вручную: не спорить без веских причин
    /// Возможно, курсор стоит внутри чужого слова: щёлкнули мышью или стёрли дальше, чем помним.
    /// Исправлять можно, но с коротким обрывком («ть», «ing») осторожнее. Ничего не блокирует: именно на этом версия 1.1 залипала.
    private var uncertain = true

    public init(detector: Detector, current: Lang, order: [Lang]) {
        self.detector = detector; self.current = current; self.order = order
        lastCyrillic = current.isCyrillic ? current : (order.first { $0.isCyrillic } ?? .ru)
        word = Word(lang: current)
    }
    /// Начать с чистого листа в языке `l`, ожидая слово на `cyrillic`: для пробы в окне первого запуска.
    func prepare(_ l: Lang, expecting cyrillic: Lang) { current = l; lastCyrillic = cyrillic; chosenByHand = false; reset(lineStart: true) }
    public var isTypingWord: Bool { !word.strokes.isEmpty }

    private func set(_ l: Lang) { current = l; if l.isCyrillic { lastCyrillic = l } }

    /// Курсор ушёл, фокус сменился, нажали сочетание: прежний текст больше не наш.
    /// `lineStart` = точно известно, что перед курсором нет букв.
    public func reset(lineStart: Bool = false) { word = Word(lang: current); past = []; undo = nil; uncertain = !lineStart }

    /// Раскладку сменили снаружи (системным сочетанием или мышью).
    public func layoutChanged(to l: Lang) {
        guard l != current else { return }
        set(l); chosenByHand = true; undo = nil
        if word.strokes.isEmpty { word.lang = l } else { word.locked = true }
    }

    public func backspace() {
        undo = nil
        if !word.strokes.isEmpty {
            word.strokes.removeLast(); word.screen.removeLast()
            if word.strokes.isEmpty { word = Word(lang: current) }
        } else if var p = past.popLast() {
            if p.gap.count > 1 { p.gap.removeLast(); past.append(p) } else { p.gap = ""; p.lang = current; p.cycling = false; word = p }
        } else { uncertain = true }
    }

    /// Печатный знак. Если вернулась правка, сам знак уже входит в неё и системе его отдавать не нужно.
    public func type(_ s: Stroke) -> Edit? {
        undo = nil
        if word.strokes.isEmpty { word.lang = current }
        let onScreen = word.screen.count
        word.strokes.append(s); word.screen += detector.maps[current]!.text(s)
        guard autoFix, !word.locked, !chosenByHand, !(uncertain && word.strokes.count < 4),
              let l = detector.midWord(word.strokes, current: current, lastCyrillic: lastCyrillic) else { return nil }
        set(l); word.lang = l; word.screen = detector.maps[l]!.text(word.strokes)
        // Стереть нужно только то, что уже на экране; новый знак туда ещё не попал.
        return Edit(delete: onScreen, insert: word.screen)
    }

    /// Слово закончено. `space` = пробел: строка продолжается; иначе (Enter, Tab) контекст закрыт.
    /// Правка касается только текста до разделителя, сам разделитель идёт следом как обычно.
    public func finish(space: Bool) -> Edit? {
        defer { if !space { reset(lineStart: true) } }
        undo = nil
        guard !word.strokes.isEmpty else {
            if space { if past.isEmpty { uncertain = false } else { past[past.count - 1].gap += " " } }
            return nil
        }
        let before = past + [word]
        if autoFix, !word.locked { decide() } else { past.append(word) }
        chosenByHand = false; uncertain = false
        let after = past
        past[past.count - 1].gap = " "
        if past.count > 6 { past.removeFirst(past.count - 6) }
        word = Word(lang: current)
        guard let i = zip(before, after).enumerated().first(where: { $0.element.0.screen != $0.element.1.screen })?.offset else { return nil }
        if before.last!.screen != after.last!.screen {
            undo = Array(before.suffix(past.count)); undo![undo!.count - 1].gap = " "
        }
        return Edit(delete: join(before[i...]).count, insert: join(after[i...]))
    }
    private func join(_ w: ArraySlice<Word>) -> String { w.map { $0.screen + $0.gap }.joined() }

    private func decide() {
        var w = word
        let langs = detector.langs
        let text = detector.maps[current]!.text(w.strokes)
        let hasLetters = langs.contains { l in detector.maps[l]!.text(w.strokes).lowercased().contains { Detector.isLetter($0, l) } }
        guard hasLetters, !text.contains(where: { $0.isNumber || "@_=".contains($0) }), !text.contains("//"), w.strokes.count <= 40 else { past.append(w); return }
        for l in langs { w.scores[l] = detector.score(w.strokes, l) }
        var t = w.scores
        t[current]! += chosenByHand ? 2.4 : 0.9
        for (q, p) in past.suffix(3).reversed().enumerated() { t[p.lang, default: -9] += 0.4 * [1, 0.6, 0.3][q] }
        if current == .en { t[lastCyrillic, default: -9] += 0.3 }
        if !fixRuUk { // между русским и украинским выбирает только человек
            for l in langs where l.isCyrillic && l != (current.isCyrillic ? current : lastCyrillic) { t[l] = nil }
        }
        var best = t.max { $0.value < $1.value }!.key
        let len = Detector.core(detector.maps[best]!.text(w.strokes), best).count
        if best != current {
            let c = Detector.core(detector.maps[best]!.text(w.strokes), best)
            if len <= 1, uncertain {
                best = current       // «s» после щелчка в конец слова — это множественное число, а не «і»
            } else if len <= 1 {
                let nearCyrillic = past.suffix(5).contains { $0.lang.isCyrillic }
                let ok = current == .en && nearCyrillic && Detector.oneLetter[best]?.contains(c) == true && !["a", "i"].contains(text.lowercased())
                // Одиночной «ы» в русском не бывает, это украинское «і» (и наоборот для «э», «ъ»).
                let twin = current.isCyrillic && best.isCyrillic && Detector.oneLetter[best]?.contains(c) == true
                    && !Detector.oneLetter[current]!.contains(Detector.core(text, current))
                if !ok && !twin && t[best]! - t[current]! < 2 { best = current }
            } else if w.strokes.allSatisfy(\.shift), len <= 5, detector.known(c, best) < 2 {
                best = current       // сокращение заглавными: ТЗ, СММ, API
            } else if uncertain, len <= 3, best.isCyrillic == current.isCyrillic || detector.known(c, best) < 3 {
                best = current       // может быть окончанием чужого слова
            } else if best.isCyrillic != current.isCyrillic, detector.isCommon(w.strokes, current) {
                best = current       // частое слово или сокращение в текущем языке не трогаем
            } else if detector.known(c, best) == 0, t[best]! - t[current]! < margin {
                best = current       // такого слова нет в словаре: исправляем, только если текущее чтение совсем каша
            }
        }
        if best != w.lang || best != current { w.lang = best; w.screen = detector.maps[best]!.text(w.strokes) }
        past.append(w)
        lookBack(best, w.scores)
        set(best)
    }

    /// Язык стал ясен: поправить предыдущие слова, которые сами по себе читались и так и так.
    private func lookBack(_ best: Lang, _ sc: [Lang: Double]) {
        if best == .en { // «ш» и «ф» отдельными словами не бывают, это «i» и «a»
            let cyr = [Lang.ru, .uk].compactMap { sc[$0] }.max() ?? 9
            guard let e = sc[.en], e - cyr > 2.5, past.count > 1 else { return }
            let i = past.count - 2, p = past[i]
            if !p.locked, p.lang.isCyrillic, p.strokes.count == 1, ["ш", "ф"].contains(p.screen.lowercased()) {
                past[i].lang = .en; past[i].screen = detector.maps[.en]!.text(p.strokes)
            }
            return
        }
        func change(_ i: Int) { past[i].lang = best; past[i].screen = detector.maps[best]!.text(past[i].strokes) }
        let other: Lang = best == .ru ? .uk : .ru
        if fixRuUk, let a = sc[best], let b = sc[other], a - b > 1.5 {
            for i in stride(from: past.count - 2, through: max(0, past.count - 4), by: -1) {
                let p = past[i]
                if p.locked { break }
                if p.lang == other, let pa = p.scores[best], let pb = p.scores[other], pa > -1.5, pa - pb > -1.6 { change(i) }
                else if p.lang != best { break }
            }
        }
        if let a = sc[best], let e = sc[.en], a - e > 2.5 {
            for i in stride(from: past.count - 2, through: max(0, past.count - 3), by: -1) {
                let p = past[i], one = p.screen.lowercased()
                guard !p.locked, p.lang == .en, p.strokes.count == 1, !["a", "i"].contains(one), !p.scores.isEmpty else { break }
                change(i)
            }
        }
    }

    private func next(after l: Lang) -> Lang { order.firstIndex(of: l).map { order[($0 + 1) % order.count] } ?? order[0] }

    /// Нажали Option: следующий язык. Недописанное слово переписывается на него.
    public func cycle() -> Edit? {
        // Сразу после пробела Option относится к слову перед ним, если это слово только что исправили мы
        // (вернуть как было), если его варианты уже перебирают или если это явная каша. Иначе меняется только язык.
        if word.strokes.isEmpty, let p = past.last, p.gap.count == 1 {
            if let was = undo { return restore(was) }
            if p.cycling || (!p.locked && isGibberish(p)) {
                let e = rewriteLast(); past[past.count - 1].cycling = true
                return e
            }
        }
        set(next(after: current)); chosenByHand = true
        guard !word.strokes.isEmpty else { word.lang = current; return nil }
        let n = word.screen.count
        word.lang = current; word.screen = detector.maps[current]!.text(word.strokes); word.locked = true
        return Edit(delete: n, insert: word.screen)
    }
    /// Отменить правку, внесённую пробелом: вместе с соседними словами, если она задела и их.
    private func restore(_ was: [Word]) -> Edit {
        let i = zip(was, past).enumerated().first { $0.element.0.screen != $0.element.1.screen }?.offset ?? was.count - 1
        let e = Edit(delete: join(past[i...]).count, insert: join(was[i...]))
        past = was; undo = nil
        past[past.count - 1].locked = true; past[past.count - 1].cycling = true
        set(past[past.count - 1].lang); chosenByHand = true; word = Word(lang: current)
        return e
    }
    private func isGibberish(_ p: Word) -> Bool {
        func known(_ l: Lang) -> Double { detector.known(Detector.core(detector.maps[l]!.text(p.strokes), l), l) }
        guard known(p.lang) == 0 else { return false }
        return detector.langs.contains { $0 != p.lang && known($0) > 0 && detector.score(p.strokes, $0) - detector.score(p.strokes, p.lang) > margin }
    }
    /// Двойной Shift: переписать последнее слово, даже если после него уже стоит пробел.
    public func rewriteLast() -> Edit? {
        if !word.strokes.isEmpty { return cycle() }
        undo = nil
        guard var p = past.popLast() else { return nil }
        let n = (p.screen + p.gap).count
        // Первое нажатие берёт самое правдоподобное чтение, следующие перебирают остальные.
        p.lang = p.locked ? next(after: p.lang) : likeliest([p.strokes], not: p.lang); p.screen = detector.maps[p.lang]!.text(p.strokes); p.locked = true
        past.append(p); set(p.lang); chosenByHand = true; word.lang = current
        return Edit(delete: n, insert: p.screen + p.gap)
    }

    private func likeliest(_ words: [[Stroke]], not src: Lang) -> Lang {
        let sum = detector.langs.filter { $0 != src }.map { l in (l, words.reduce(0) { $0 + detector.score($1, l) } + (l == lastCyrillic ? 0.3 : 0)) }
        return sum.max { $0.1 < $1.1 }?.0 ?? next(after: src)
    }

    /// Выделенный текст, прочитанный в следующей раскладке.
    public func convert(selection: String) -> String? {
        let low = selection.lowercased()
        let src: Lang
        if low.contains(where: { "іїєґ".contains($0) }) { src = .uk }
        else if low.contains(where: { "ыэъё".contains($0) }) { src = .ru }
        else if low.contains(where: { ("а"..."я").contains($0) }) { src = current.isCyrillic ? current : lastCyrillic }
        else if low.contains(where: { ("a"..."z").contains($0) }) { src = .en } else { return nil }
        guard let from = detector.maps[src], detector.langs.count > 1 else { return nil }
        let dst = likeliest(selection.split(whereSeparator: \.isWhitespace).map { $0.compactMap { from.stroke($0) } }, not: src)
        set(dst); chosenByHand = true; reset()
        return selection.map { c in from.stroke(c).map { detector.maps[dst]!.text($0) } ?? String(c) }.joined()
    }
}
