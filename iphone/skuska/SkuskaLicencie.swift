// Demo a licencia bez iPhonu, so skúšobnou Kľúčenkou v Macu: pozri skuska/skus.sh
import Foundation
import Security
@main struct Skuska {
    @MainActor static func main() throws {
        var n = 0; func ok(_ b: Bool, _ c: String) { n += 1; if !b { print("ZLE: \(c)"); exit(1) } }
        let v = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [String: Any]; func t(_ k: String) -> String { v[k] as! String }
        let ostry = Demo.verejny(try String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8)); ok([64, 128].contains(ostry?.count), "verejny.hex v projekte")
        func z(_ a: Int, _ b: Int) -> Demo.Zaznam { .init(zac: a, posl: b) }; func d(_ s: Demo.Zaznam?, _ dnes: Int) -> Demo { Demo.stav(.dalsi(s, dnes: dnes), .neplatny, nil, dnes: dnes) }
        ok(d(nil, 400).dni == 30, "prvý deň"); ok(!d(z(400, 400), 422).upozorni && d(z(400, 400), 423).upozorni, "upozornenie 7 dní"); ok(d(z(400, 428), 429).dni == 1, "30. deň"); ok(d(z(400, 429), 430).co == .demoKoniec, "31. deň"); ok(!d(z(400, 430), 405).smie, "vrátené hodiny")
        ok(!Demo.Zaznam.dalsi(nil, dnes: 100).zapise, "hodiny pred rokom 2027 sa nezapíšu"); for s in ["", "x", "5", "9,3", "1,2,3"] { ok(Demo.Zaznam(s) == nil, "pokazený záznam \(s)") }; ok(Demo.Zaznam("400,410") == z(400, 410), "záznam tam a späť")
        ok(!Demo.vymen((.plati, 900), (.plati, 700)) && Demo.vymen((.plati, 700), (.plati, 900)) && Demo.vymen((.skoncila, 300), (.plati, 900)) && !Demo.vymen((.neplatny, nil), (.skoncila, 900)), "starý kľúč nezoberie novší"); ok(Demo.verejny("zle") == nil && Demo.verejny(nil) == nil, "bez verejného kľúča")
        let p = Demo.verejny(t("verejny_hex")), kod = t("kod"), kluc = t("kluc"), D = Licencia.den(try Date(t("plati_do") + "T12:00:00Z", strategy: .iso8601)); ok(Licencia.kodZariadenia(t("id_systemu")) == kod, "kód zariadenia")
        for x in [D - 14, D - 13, D, D + 1] { let (s, dd) = Licencia.over(kluc, kod: kod, verejny: p!, dnes: x), m = Demo.stav(z(0, x), s, dd, dnes: x); ok(m.smie == (x <= D) && m.upozorni == (x > D - 14), "deň \(x - D)") }
        ok(Licencia.over(kluc, kod: kod, verejny: ostry!, dnes: D).0 == .neplatny, "skúšobný kľúč v ostrej appke neplatí"); ok(Licencia.over(kluc, kod: t("iny_kod"), verejny: p!, dnes: D).0 == .ine_zariadenie, "iné zariadenie")
        // celé skladanie so skutočnou Kľúčenkou pod skúšobným menom
        let k = Klucenka(sluzba: "sk.marv.kai-mayday.skuska-iphone"); func zmaz() { for m in ["zariadenie", "demo", "kluc"] { SecItemDelete([kSecClass: kSecClassGenericPassword, kSecAttrService: k.sluzba, kSecAttrAccount: m] as CFDictionary) } }; zmaz(); defer { zmaz() }
        var l = Licencovanie(k, verejny: p); ok(l.s.co == .demo && l.s.dni == 30 && !l.kod.isEmpty, "čerstvá inštalácia"); let moj = l.kod, dnes = Licencia.den(); l = Licencovanie(k, verejny: p); ok(l.kod == moj, "kód ostáva po reštarte aj preinštalovaní")
        ok(!l.obnov(dnes: dnes + 31).smie && l.veta.hasPrefix("Demo sa skončilo"), "po 31 dňoch"); l = Licencovanie(k, verejny: p); ok(!l.s.smie, "vrátené hodiny po reštarte"); l.vloz(kluc); ok(l.odpoved.contains("inému zariadeniu") || l.odpoved.contains("skončila"), "cudzí kľúč"); l.vloz("KAI1-AAAA"); ok(l.odpoved.hasPrefix("Kľúč nesedí"), "preklep")
        k.zapis("zariadenie", t("id_systemu")); l = Licencovanie(k, verejny: p); ok(l.kod == kod, "číslo zo skúšky"); l.vloz(" " + kluc.lowercased() + "\n", dnes: D - 20); ok(l.odpoved.isEmpty && l.s.co == .plati && !l.s.upozorni, "platný kľúč"); ok(l.obnov(dnes: D).smie && l.s.upozorni, "posledný deň"); ok(l.obnov(dnes: D + 40).co == .skoncila, "po konci"); ok(l.mail?.absoluteString.contains(kod) == true, "e-mail nesie kód")
        l = Licencovanie(k, verejny: nil); l.vloz(kluc); ok(l.odpoved.contains("nevydávajú"), "bez verejného kľúča"); print("OK demo a licencia iPhone \(n)")
    }
}
