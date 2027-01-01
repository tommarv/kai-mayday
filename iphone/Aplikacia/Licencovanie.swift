import Security
import Foundation
import Observation

/// Kľúčenka iPhonu: záznam prežije odinštalovanie appky a neprenáša sa do iného zariadenia.
struct Klucenka {
    enum Vysledok: Equatable { case je(String), chyba, nieJe }
    var sluzba = "sk.marv.kai-mayday.licencia"
    private func q(_ m: String) -> [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: sluzba, kSecAttrAccount: m] }
    func citaj(_ m: String) -> Vysledok {
        var v = q(m), o: CFTypeRef?; v[kSecReturnData] = true; let s = SecItemCopyMatching(v as CFDictionary, &o)
        if s == errSecItemNotFound { return .nieJe }; guard s == errSecSuccess, let d = o as? Data, let t = String(data: d, encoding: .utf8) else { return .chyba }; return .je(t)
    }
    @discardableResult func zapis(_ m: String, _ t: String) -> Bool {
        let d: [CFString: Any] = [kSecValueData: Data(t.utf8), kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly], s = SecItemUpdate(q(m) as CFDictionary, d as CFDictionary)
        return s == errSecItemNotFound ? SecItemAdd(q(m).merging(d) { $1 } as CFDictionary, nil) == errSecSuccess : s == errSecSuccess
    }
}

/// Všetko sa počíta v telefóne, nič sa neposiela.
@MainActor @Observable final class Licencovanie {
    var s = Demo.stav(.init(zac: 0, posl: 0), .neplatny, nil, dnes: 0)
    var odpoved = ""
    private(set) var kod = ""
    @ObservationIgnored private var beh: Demo.Zaznam?
    let verejny: Data?, k: Klucenka
    init(_ k: Klucenka = Klucenka(), verejny: Data? = Demo.verejny(Bundle.main.url(forResource: "verejny", withExtension: "hex").flatMap { try? String(contentsOf: $0, encoding: .utf8) })) { self.k = k; self.verejny = verejny; obnov() }
    private var ulozeny: String { if case .je(let t) = k.citaj("kluc") { t } else { "" } }
    private func over(_ t: String, _ dnes: Int) -> (Licencia.Stav, Int?) { guard let verejny, !kod.isEmpty, !t.isEmpty else { return (.neplatny, nil) }; return Licencia.over(t, kod: kod, verejny: verejny, dnes: dnes) }
    private func zistiKod() {
        guard kod.isEmpty else { return }
        switch k.citaj("zariadenie") { case .je(let id): kod = Licencia.kodZariadenia(id); case .chyba: break      // zamknutá Kľúčenka: nové číslo by zneplatnilo zaplatený kľúč
        case .nieJe: let id = UUID().uuidString; if k.zapis("zariadenie", id) { kod = Licencia.kodZariadenia(id) } }
    }
    @discardableResult func obnov(dnes: Int = Licencia.den()) -> Demo {
        zistiKod(); let v = k.citaj("demo"); var stary = beh; if case .je(let t) = v, let z = Demo.Zaznam(t) { stary = z }
        let z = Demo.Zaznam.dalsi(stary, dnes: dnes); if z.zapise, v != .chyba { beh = z; if v != .je(z.text) { k.zapis("demo", z.text) } }
        let (l, d) = over(ulozeny, dnes); s = Demo.stav(z, l, d, dnes: dnes); return s
    }
    func vloz(_ t: String, dnes: Int = Licencia.den()) {
        guard verejny != nil else { odpoved = "Kľúče sa v tejto verzii ešte nevydávajú."; return }; zistiKod(); guard !kod.isEmpty else { odpoved = "iPhone teraz nedovolil čítať licenciu. Skús to znova."; return }
        let n = over(t, dnes); var ok = true; if Demo.vymen(over(ulozeny, dnes), n) { ok = k.zapis("kluc", t.trimmingCharacters(in: .whitespacesAndNewlines)) }; obnov(dnes: dnes)
        odpoved = switch n.0 { case .plati: ok ? "" : "Kľúč je správny, ale iPhone ho neuložil. Skús to znova."; case .ine_zariadenie: "Tento kľúč patrí inému zariadeniu."; case .skoncila: "Platnosť tohto kľúča sa už skončila."; case .neplatny: "Kľúč nesedí. Skontroluj, či je skopírovaný celý." }
    }
    static func datum(_ d: Int) -> String { var k = Calendar(identifier: .gregorian); k.timeZone = .gmt; let t = k.date(from: DateComponents(year: 2026, month: 1, day: 1 + d))!; var f = Date.FormatStyle.dateTime.day().month(.wide).year().locale(Locale(identifier: "sk")); f.timeZone = .gmt; return t.formatted(f) }
    var veta: String { switch s.co {
        case .plati: s.upozorni ? "Licencia sa končí \(Self.datum(s.doDna)). Sama sa nepredĺži." : "Licencia platí do \(Self.datum(s.doDna))."
        case .demo: "Demo, ostáva dní: \(s.dni)"
        case .skoncila: "Licencia sa skončila \(Self.datum(s.doDna)). Diktovanie je vypnuté, ostatné funguje."
        case .demoKoniec: "Demo sa skončilo. Diktovanie je vypnuté, ostatné funguje." } }
    /// predvyplnený e-mail; odošle ho až človek
    var mail: URL? {
        var u = URLComponents(); u.scheme = "mailto"; u.path = "info@marvtechnologies.sk"
        u.queryItems = [URLQueryItem(name: "subject", value: "KAI Mayday: licencia"), URLQueryItem(name: "body", value: "Dobrý deň, chcem licenciu KAI Mayday na rok.\n\nKód zariadenia: \(kod)\n\nMeno alebo firma: ")]; return u.url
    }
}
