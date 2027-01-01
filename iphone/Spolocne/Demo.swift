import Foundation

/// Demo na 30 dní a licencia, rovnaké pravidlá ako kod/demo.py a android Demo.java. Bez iPhonu, aby sa dalo skúšať na Macu. Dni sú od 1. 1. 2026.
struct Demo: Equatable {
    static let demo = 30, upozorni = 7, pripomen = 14, vydane = 365      // 1. 1. 2027, skôr appka nebola: starší dátum znamená zle nastavené hodiny a nezapisuje sa
    enum Co { case plati, demo, demoKoniec, skoncila }
    let co: Co, dni: Int, doDna: Int; private let varuj: Bool
    var smie: Bool { co == .plati || co == .demo }
    var upozorni: Bool { varuj || !smie }
    struct Zaznam: Equatable {
        let zac: Int, posl: Int
        var zapise: Bool { posl >= Demo.vydane }
        var text: String { "\(zac),\(posl)" }
        init(zac: Int, posl: Int) { self.zac = zac; self.posl = posl }
        init?(_ t: String?) { let c = (t ?? "").split(separator: ",").compactMap { Int($0) }; guard c.count == 2, c[0] <= c[1] else { return nil }; zac = c[0]; posl = c[1] }
        /// Vrátené hodiny demo nepredĺžia.
        static func dalsi(_ z: Zaznam?, dnes: Int) -> Zaznam { let p = max(dnes, z?.posl ?? dnes); return Zaznam(zac: z?.zac ?? p, posl: p) }
    }
    static func stav(_ z: Zaznam, _ l: Licencia.Stav, _ doDna: Int?, dnes: Int) -> Demo {
        if l == .plati, let d = doDna { return Demo(co: .plati, dni: d - dnes + 1, doDna: d, varuj: d - dnes < pripomen) }
        let n = max(0, demo - (z.posl - z.zac)); if n > 0 { return Demo(co: .demo, dni: n, doDna: z.zac + demo - 1, varuj: n <= upozorni) }
        return l == .skoncila ? Demo(co: .skoncila, dni: 0, doDna: doDna ?? 0, varuj: true) : Demo(co: .demoKoniec, dni: 0, doDna: 0, varuj: true)
    }
    /// Uloží sa iba platný kľúč, ktorý platí dlhšie než doterajší.
    static func vymen(_ stary: (Licencia.Stav, Int?), _ novy: (Licencia.Stav, Int?)) -> Bool { novy.0 == .plati && !(stary.0 == .plati && (stary.1 ?? 0) >= (novy.1 ?? 0)) }
    /// 64 alebo 128 B zo súboru verejny.hex, inak nil: kľúče sa nevydávajú
    static func verejny(_ h: String?) -> Data? {
        let z = Array((h ?? "").trimmingCharacters(in: .whitespacesAndNewlines).utf8); guard z.count == 128 || z.count == 256 else { return nil }; var d = Data()
        for i in stride(from: 0, to: z.count, by: 2) { guard let a = Character(UnicodeScalar(z[i])).hexDigitValue, let b = Character(UnicodeScalar(z[i + 1])).hexDigitValue else { return nil }; d.append(UInt8(a << 4 | b)) }
        return d
    }
}
