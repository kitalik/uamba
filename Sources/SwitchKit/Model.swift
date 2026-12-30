import Foundation

/// Словарь, начала слов и статистика троек букв одного языка. Файл отображается в память, а не читается целиком.
final class Model {
    private let data: Data
    private let index: [UInt16: Int]
    private let n: Int, lmAt: Int, wordsAt: Int, nWords: Int, prefAt: Int, nPref: Int

    init?(url: URL) {
        guard let d = try? Data(contentsOf: url, options: .alwaysMapped), d.count > 16, d.prefix(4) == Data("LSW1".utf8) else { return nil }
        func u32(_ o: Int) -> Int { d.withUnsafeBytes { Int($0.loadUnaligned(fromByteOffset: o, as: UInt32.self)) } }
        let letters = u32(4); nWords = u32(8); nPref = u32(12); n = letters + 3
        var ix: [UInt16: Int] = [:]
        for i in 0..<letters { ix[d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 16 + i * 2, as: UInt16.self) }] = i }
        index = ix; lmAt = 16 + letters * 2
        let end = lmAt + n * n * n * 4
        wordsAt = (end + 7) / 8 * 8; prefAt = wordsAt + nWords * 8
        guard d.count == prefAt + nPref * 8 else { return nil }
        data = d
    }
    private static func hash(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for u in s.utf16 { h = (h ^ UInt64(u)) &* 0x100000001b3 }
        return h
    }
    private func has(_ s: String, at base: Int, _ count: Int) -> Bool {
        let h = Self.hash(s)
        return data.withUnsafeBytes { p in
            var lo = 0, hi = count
            while lo < hi {
                let m = (lo + hi) / 2, v = p.loadUnaligned(fromByteOffset: base + m * 8, as: UInt64.self)
                if v == h { return true }
                if v < h { lo = m + 1 } else { hi = m }
            }
            return false
        }
    }
    func hasWord(_ w: String) -> Bool { has(w, at: wordsAt, nWords) }
    /// Начала слов хранятся до 9 букв; более длинное начало сверяется по первым девяти.
    func hasPrefix(_ w: String) -> Bool { has(String(w.prefix(9)), at: prefAt, nPref) }

    /// Средняя «привычность» троек букв: около -2 у настоящих слов, ниже -5 у каши.
    func likeness(_ w: String, whole: Bool) -> Double {
        let B = n - 3, E = n - 2, O = n - 1
        var a = B, b = B, sum = 0.0, cnt = 0
        data.withUnsafeBytes { p in
            func add(_ c: Int) {
                sum += Double(p.loadUnaligned(fromByteOffset: lmAt + ((a * n + b) * n + c) * 4, as: Float32.self)); cnt += 1
                a = b; b = c
            }
            for u in w.utf16 { add(index[u] ?? O) }
            if whole { add(E) }
        }
        return cnt == 0 ? -9 : max(sum / Double(cnt), -7)
    }
}
