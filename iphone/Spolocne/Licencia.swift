import Foundation
import CryptoKit

/// Overenie licenčného kľúča bez internetu. Formát a pravidlá: licencia.py.
enum Licencia {
    enum Stav: String { case plati, skoncila, ine_zariadenie, neplatny }
    static func z32(_ s: String) -> [UInt8]? {
        var n: UInt64 = 0, b = 0; var v: [UInt8] = []
        for c in s.uppercased().unicodeScalars where !(CharacterSet.whitespacesAndNewlines.contains(c) || "-–—".unicodeScalars.contains(c)) {
            let h: UInt64; switch c.value { case 65...90: h = UInt64(c.value - 65); case 50...55: h = UInt64(c.value - 24); default: return nil }
            n = (n << 5 | h) & 0xFFFF; b += 5; if b >= 8 { b -= 8; v.append(UInt8(n >> UInt64(b) & 0xFF)) }
        }
        return n & ((1 << UInt64(b)) - 1) == 0 && b < 5 ? v : nil      // zvyšné bity musia byť nulové
    }
    static func b32(_ d: [UInt8]) -> String {
        let A = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"); var s = "", n = 0, b = 0
        for x in d { n = (n << 8 | Int(x)) & 0xFFFF; b += 8; while b >= 5 { b -= 5; s.append(A[n >> b & 31]) } }
        if b > 0 { s.append(A[n << (5 - b) & 31]) }; return s
    }
    static func kodZariadenia(_ id: String) -> String {
        let h = Array(SHA256.hash(data: Data(("KAI Mayday zariadenie 1|" + id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()).utf8)).prefix(10))
        let s = Array(b32(h + Array(SHA256.hash(data: Data(h)).prefix(1)))); return stride(from: 0, to: s.count, by: 6).map { String(s[$0..<min($0 + 6, s.count)]) }.joined(separator: "-")
    }
    /// dni od 1. 1. 2026 podľa miestneho kalendára
    static func den(_ d: Date = Date()) -> Int {
        var u = Calendar(identifier: .gregorian); u.timeZone = TimeZone(identifier: "UTC")!; var m = Calendar(identifier: .gregorian); m.timeZone = .current
        return u.dateComponents([.day], from: u.date(from: DateComponents(year: 2026, month: 1, day: 1))!, to: u.date(from: m.dateComponents([.year, .month, .day], from: d))!).day!
    }
    /// Kúpený kľúč KAI-XXXXX-XXXXX-XXXXX-XXXXX. Sám nič neodomkne: stránka marvtechnologies.sk ho priradí k zariadeniu a vráti licenciu KAI1-…
    static func aktivacia(_ kluc: String, kod: String) -> URL? {
        let k = kluc.uppercased().filter { !$0.isWhitespace && !"-–—".contains($0) }; guard k.count == 23, k.hasPrefix("KAI"), !kod.isEmpty, k.allSatisfy({ "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".contains($0) }) else { return nil }
        return URL(string: "https://marvtechnologies.sk/kai-mayday/aktivuj.html#kod=\(kod)&kluc=\(k)")      // za #: v adrese sa na server neposiela
    }
    /// verejny = 64 B autora, za nimi môže byť 64 B kľúča webu
    static func over(_ kluc: String, kod: String, verejny: Data, dnes: Int = den()) -> (Stav, Int?) {
        let k = kluc.uppercased().filter { !$0.isWhitespace && !"-–—".contains($0) }
        guard k.count < 200, k.hasPrefix("KAI1"), let b = z32(String(k.dropFirst(4))), b.count == 81, b[0] == 1,
              let s = try? P256.Signing.ECDSASignature(rawRepresentation: Data(b[17...])),
              stride(from: 0, to: verejny.count, by: 64).contains(where: { i in (try? P256.Signing.PublicKey(rawRepresentation: Data(verejny.dropFirst(i).prefix(64))))?.isValidSignature(s, for: Data(b[..<17])) == true }), let z = z32(kod), z.count == 11, Array(SHA256.hash(data: Data(z[..<10])).prefix(1)) == [z[10]] else { return (.neplatny, nil) }
        let do_ = Int(b[1]) << 8 | Int(b[2]); return (Array(b[3..<13]) != Array(z[..<10]) ? .ine_zariadenie : dnes <= do_ ? .plati : .skoncila, do_)
    }
}
