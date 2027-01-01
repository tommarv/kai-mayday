import AppKit
import AVKit
import SwiftUI
import WebKit
import CryptoKit
import LocalAuthentication

/// Ukážky od Clauda: ukaz/<čas>.json = {"nadpis", "text", "subory": [absolútne cesty]}. Súbory sa iba čítajú z miesta.
struct Ukazka: Decodable, Identifiable {
    var id = ""; var nadpis: String?; var text: String?; var subory: [String]?; var weby: [String]?
    enum CodingKeys: String, CodingKey { case nadpis, text, subory, weby }
}
enum Druh { case obrazok, video, zvuk, web, text, ine
    init(_ c: String) { if c.hasPrefix("https://") || c.hasPrefix("http://") { self = .web; return }; switch (c as NSString).pathExtension.lowercased() { case "jpg", "jpeg", "png", "heic", "webp", "gif", "tiff": self = .obrazok; case "mp4", "mov", "m4v": self = .video; case "wav", "mp3", "m4a", "aac", "aiff", "flac": self = .zvuk; default: self = Citanie.vie(c) ? .text : .ine } }
}

func jeTu(_ c: String) -> Bool { Druh(c) == .web || FileManager.default.fileExists(atPath: c) }
/// V okne sa otvárajú iba jeho weby a náhľady z tohto Macu, ostatné idú do prehliadača.
func vOkne(_ u: URL?) -> Bool {
    guard let u, let h = u.host()?.lowercased() else { return false }
    if ["127.0.0.1", "localhost"].contains(h) { return true }
    return u.scheme == "https" && Nastavenia.weby.contains(h)
}

/// Cudzia adresa sa otvorí v prehliadači iba po potvrdení a iba cez https.
@MainActor func otvorVonku(_ u: URL) {
    guard u.scheme == "https", u.host() != nil else { return }
    let a = NSAlert(); a.messageText = T("Otvoriť túto adresu v prehliadači?"); a.informativeText = String(u.absoluteString.prefix(300)); a.addButton(withTitle: T("Zrušiť")); a.addButton(withTitle: T("Otvoriť"))
    if a.runModal() == .alertSecondButtonReturn { NSWorkspace.shared.open(u) }
}
struct Cudzia: View { let c: String
    var body: some View { VStack(alignment: .leading, spacing: 8) { Text(c).textSelection(.enabled).lineLimit(3)
        if let u = URL(string: c), u.scheme == "https" { Button(T("Otvoriť v prehliadači")) { otvorVonku(u) } } else { Text(T("Otvára sa iba zabezpečená adresa https.")).foregroundStyle(.orange) } } } }

/// Jeden prehrávač pre celé okno. Kým hrá, existuje mayday/hra.lock a modul nepočúva.
@MainActor final class Hrac: ObservableObject {
    @Published var cesta = ""
    @Published var hra = false
    let p = AVPlayer(); private var s: NSKeyValueObservation?, k: NSObjectProtocol?
    #if SKUSKA
    nonisolated static let zamok = FileManager.default.temporaryDirectory.appendingPathComponent("mayday_skuska.lock")      // skúška nesmie siahnuť na zámok bežiacej aplikácie
    #else
    nonisolated static let zamok = MODUL.appendingPathComponent("hra.lock")
    #endif
    /// hrá video alebo zvuk na otvorenej webovej stránke
    var web = false { didSet { if web != oldValue { zamkni() } } }
    /// číta sa súbor nahlas
    var cita = false { didSet { if cita != oldValue { zamkni() } } }
    func zamkni() { p.timeControlStatus != .paused || web || cita ? Hrac.pocujem() : Hrac.uvolni() }
    nonisolated static func pocujem() { try? "\(getpid())\n".write(to: zamok, atomically: true, encoding: .utf8) }
    nonisolated static func uvolni() { try? FileManager.default.removeItem(at: zamok) }
    init() {
        s = p.observe(\.timeControlStatus) { [weak self] p, _ in let h = p.timeControlStatus != .paused
            Task { @MainActor in self?.hra = p.timeControlStatus != .paused; self?.zamkni() }
            if h { Hrac.pocujem() } }
        k = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main) { [weak self] n in MainActor.assumeIsolated { guard let self, n.object as? AVPlayerItem === self.p.currentItem else { return }; self.p.pause(); self.p.seek(to: .zero) } }
    }
    func prepni(_ c: String) {
        if cesta == c { hra ? p.pause() : p.play(); return }
        cesta = c; p.replaceCurrentItem(with: AVPlayerItem(url: URL(fileURLWithPath: c))); p.play()
    }
    func zastav() { web = false; p.pause(); p.replaceCurrentItem(with: nil); cesta = "" }
}

@MainActor final class Ukazky: ObservableObject {
    @Published var polozky: [Ukazka] = []
    @Published var vidno = true
    @Published var vybrana: String?
    @Published var subor: String?
    var zaciatok: Double?
    @Published var plna = false { didSet { if plna != oldValue { Self.obrazovka(plna) } } }
    var dlazdice: [Dlazdica] { polozky.map { Dlazdica(u: $0) } }
    var teraz: Dlazdica? { dlazdice.first { $0.id == vybrana } }
    @Published var slova = false; @Published var slovnik = false
    var naText: (String) -> Void = { _ in }
    /// samotný text sa otvorí hneď na čítanie, pri ukážke s viacerými súbormi až po výbere
    func otvor(_ d: Dlazdica) { if let c = d.c, Druh(c) == .text, jeTu(c), d.volby.count == 1 { zavri(); return naText(c) }; vybrana = d.id; vyber(d.c) }
    func citaj(_ c: String) { zavri(); naText(c) }
    func zavri() { plna = false; hrac.zastav(); vybrana = nil; subor = nil }
    func vyber(_ c: String?) {
        subor = c; guard let c else { return hrac.zastav() }
        if Druh(c) == .web, !vOkne(URL(string: c)) { return hrac.zastav() }
        guard [.video, .zvuk].contains(Druh(c)), jeTu(c) else { return hrac.zastav() }
        hrac.prepni(c)
    }
    func posun(_ o: Int) { let d = dlazdice; guard let i = d.firstIndex(where: { $0.id == vybrana }), d.indices.contains(i + o) else { return }; hrac.zastav(); otvor(d[i + o]) }
    /// hlasové povely z kod/mayday.py
    func povel(_ p: String) {
        switch p { case "plna": vidno = true; if vybrana == nil, let d = dlazdice.first { otvor(d) }; if vybrana != nil { NSApp.activate(); plna = true }
        case "zavri": plna ? (plna = false) : zavri()
        case "dalsia": vybrana == nil ? dlazdice.first.map(otvor) ?? () : posun(1)
        case "predosla": posun(-1)
        default: break } }
    static func obrazovka(_ plna: Bool) {
        #if !SKUSKA
        if let w = NSApp.windows.first(where: { $0.canBecomeMain && $0.isVisible }), w.styleMask.contains(.fullScreen) != plna { w.collectionBehavior.insert(.fullScreenPrimary); w.toggleFullScreen(nil) }
        #endif
    }
    /// výška rozhovoru: posledné 2 až 3 odpovede, ostatok patrí ukážkam
    @Published var vyska = UserDefaults.standard.object(forKey: "vyska") as? Double ?? 190 { didSet { UserDefaults.standard.set(vyska, forKey: "vyska") } }
    @Published var zoznam = UserDefaults.standard.object(forKey: "zoznam") as? Bool ?? false { didSet { UserDefaults.standard.set(zoznam, forKey: "zoznam") } }      // mriežka je predvolená
    let hrac = Hrac(); private var mena: [String] = [], casovac: Timer?; private let P: URL
    init(_ p: URL = KOREN.appendingPathComponent("ukaz")) { P = p; nacitaj(); casovac = .scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.nacitaj() } } }
    /// najnovšie hore, najviac 200; číta sa iba pri zmene zoznamu
    func nacitaj() {
        let m = ((try? FileManager.default.contentsOfDirectory(atPath: P.path)) ?? []).filter { $0.hasSuffix(".json") && !$0.hasPrefix(".") }.sorted(by: >).prefix(200)
        guard Array(m) != mena else { return }
        if let n = m.first, n > (mena.first ?? "") { vidno = true }      // nová ukážka panel zase otvorí
        mena = Array(m); polozky = m.map { n in
            guard let d = try? Data(contentsOf: P.appendingPathComponent(n)), var u = try? JSONDecoder().decode(Ukazka.self, from: d) else { return Ukazka(id: n, nadpis: T("Ukážka sa nedá prečítať"), text: n) }
            u.id = n; return u }
    }
}

/// čas poslednej zmeny priečinka; kým je rovnaký, netreba ho prechádzať
func zmena(_ u: URL) -> Double { ((try? FileManager.default.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date)?.timeIntervalSinceReferenceDate ?? 0 }

/// Priebeh rozhovoru: jeho vety sú súbory v prijate/ a vybavene/, odpovede riadky v odpoved/odpovede.jsonl. Radí sa podľa času.
struct Replika: Identifiable { let id: String; let cas: String; let kto: String; let text: String; var jeho: Bool { kto.isEmpty } }
@MainActor final class Priebeh: ObservableObject {
    struct Odpoved: Decodable { var cas: String; var agent: String?; var text: String }
    static let mena = ["": "Claude"].merging(Nastavenia.agenti) { $1 }
    @Published var repliky: [Replika] = []
    private var vety: [String: String] = [:], podpis = "", stopa: [Double] = [], casovac: Timer?; private let K: URL
    init(_ k: URL = KOREN) { K = k; nacitaj(); casovac = .scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.nacitaj() } } }
    func nacitaj() {
        let s = ["vybavene", "prijate", "odpoved/odpovede.jsonl"].map { zmena(K.appendingPathComponent($0)) }, cerstve = Date().timeIntervalSinceReferenceDate - (s.max() ?? 0) < 3
        guard s != stopa || cerstve || podpis.isEmpty else { return }; stopa = s      // pár sekúnd po zmene sa číta vždy, súbor sa mohol práve presúvať
        var kde: [String: URL] = [:]
        for d in ["vybavene", "prijate"] { let u = K.appendingPathComponent(d); for n in (try? FileManager.default.contentsOfDirectory(atPath: u.path)) ?? [] where n.hasSuffix(".txt") && n.range(of: "^[0-9]{8}_[0-9]{6}", options: .regularExpression) != nil { kde[n] = u.appendingPathComponent(n) } }
        let o = K.appendingPathComponent("odpoved/odpovede.jsonl"), v = (try? FileManager.default.attributesOfItem(atPath: o.path))?[.size] as? Int ?? 0
        let mena = kde.keys.sorted().suffix(100), p = "\(mena.last ?? "") \(mena.count) \(v)"; guard p != podpis else { return }
        var r: [Replika] = [], cele = true
        for n in mena {
            if vety[n] == nil { vety[n] = (try? String(contentsOf: kde[n]!, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard let t = vety[n] else { cele = false; continue }      // práve sa presúva, skúsi sa o sekundu znova
            if !t.isEmpty { r.append(Replika(id: n, cas: String(n.prefix(15)), kto: "", text: Otazky.citatelne(t))) }
        }
        let riadky = ((try? String(contentsOf: o, encoding: .utf8)) ?? "").split(separator: "\n").suffix(100)
        for (i, l) in riadky.enumerated() { if let x = try? JSONDecoder().decode(Odpoved.self, from: Data(l.utf8)) { r.append(Replika(id: "o\(i)\(x.cas)", cas: x.cas, kto: Self.mena[x.agent ?? ""] ?? x.agent!, text: x.text)) } }
        repliky = r.enumerated().sorted { ($0.element.cas, $0.offset) < ($1.element.cas, $1.offset) }.map(\.element); if cele { podpis = p }
    }
}

/// Odtlačok prsta iba pre vypnutie prísnej kontroly a učenie hlasu, odpovede bez neho (výber majiteľa A, 1. 1. 2027).
@MainActor enum Prst {
    static var bezi = false
    #if SKUSKA
    static var skuska = false, pytal = 0
    #endif
    static func over(_ dovod: String, nie: @escaping (String) -> Void, _ ano: @escaping () -> Void) {
        guard !bezi else { return }
        #if SKUSKA
        pytal += 1; skuska ? ano() : nie(T("Nepotvrdené odtlačkom, nič sa nezmenilo."))
        #else
        let c = LAContext(); c.localizedFallbackTitle = ""
        let p: LAPolicy = c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) ? .deviceOwnerAuthenticationWithBiometrics : .deviceOwnerAuthentication      // so zatvoreným krytom heslo Macu v okne systému
        bezi = true; Task { let ok = (try? await c.evaluatePolicy(p, localizedReason: dovod)) ?? false; bezi = false; ok ? ano() : nie(T("Nepotvrdené odtlačkom, nič sa nezmenilo.")) }      // zrušenie aj chyba = nie
        #endif
    }
}

/// Podpis kladnej odpovede na dôležitú otázku. Súkromný kľúč je v Secure Enclave a bez odtlačku nepodpíše; po zmene odtlačkov v systéme prestane platiť.
/// Zapína sa iba uložením verejného kľúča správcom (zapni_prst.sh), žiadny prepínač v okne ani v nastavenia.json na to nie je.
enum Podpis {
    static let druhy: Set<String> = ["zverejnenie", "mail", "mazanie", "server"]      // platba nikdy
    static let znacka = "KAI-MAYDAY-DOLEZITE-1\n"
    #if SKUSKA
    nonisolated(unsafe) static var spravcov = URL(fileURLWithPath: "/neexistuje"), podpisuj: ((Data) throws -> Data)?, dovod = ""
    #else
    static let spravcov = URL(fileURLWithPath: "/Library/Application Support/KAI Mayday/dolezite.pem")
    #endif
    private static let subor = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("KAI Mayday/dolezite.kluc")
    static var zapnute: Bool { FileManager.default.fileExists(atPath: spravcov.path) }
    /// vytvorí kľúč, ak ešte nie je, a vráti jeho verejnú časť; odtlačok si vypýta až podpis
    static func priprav() throws -> String {
        if let d = try? Data(contentsOf: subor), let k = try? SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: d) { return k.publicKey.pemRepresentation }
        guard let ac = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet], nil) else { throw CocoaError(.featureUnsupported) }
        let k = try SecureEnclave.P256.Signing.PrivateKey(accessControl: ac); try FileManager.default.createDirectory(at: subor.deletingLastPathComponent(), withIntermediateDirectories: true)
        try k.dataRepresentation.write(to: subor, options: .atomic); try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: subor.path); return k.publicKey.pemRepresentation
    }
    /// čo sa nezmestí celé do okna systému alebo by v ňom mohlo klamať, prstom potvrdiť nejde
    static func moze(_ q: Otazka) -> Bool {
        zapnute && druhy.contains(q.druh ?? "") && q.text.count <= 200 && !(q.moznosti ?? []).isEmpty
            && ([q.text] + (q.moznosti ?? [])).allSatisfy { $0.count <= 200 && !$0.unicodeScalars.contains { [.control, .format, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) } }
    }
    static func zaporna(_ m: String) -> Bool { ["nie", "zamietnuť", "zrušiť", "no", "cancel", "reject"].contains(m.lowercased().split { !$0.isLetter }.first.map(String.init) ?? "") }
    static func obsah(_ q: Otazka, _ m: String, _ cas: Int) throws -> Data {
        Data(znacka.utf8) + (try JSONSerialization.data(withJSONObject: ["id": q.id, "text": q.text, "moznost": m, "druh": q.druh ?? "", "cas": cas] as [String: Any], options: [.sortedKeys, .withoutEscapingSlashes]))
    }
    static func podpis(_ d: Data, dovod r: String) async throws -> Data {
        #if SKUSKA
        dovod = r; guard let p = podpisuj else { throw LAError(.userCancel) }; return try p(d)
        #else
        return try await Task.detached { let c = LAContext(); c.localizedReason = r; c.localizedFallbackTitle = ""
            return try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: Data(contentsOf: subor), authenticationContext: c).signature(for: d).derRepresentation }.value
        #endif
    }
}

/// Otázka od vlákna: otazky/<id>.json. Odpoveď ide do prijate/ a otázka do otazky/zodpovedane/, takže sa na ňu dá odpovedať iba raz.
struct Otazka: Decodable, Identifiable, Equatable { var id = ""; var od: String?; var vlakno: String?; var vlakno_nazov: String?; var text: String; var moznosti: [String]?; var dolezite: Bool?; var plati_do: String?; var druh: String?
    enum CodingKeys: String, CodingKey { case od, vlakno, vlakno_nazov, text, moznosti, dolezite, plati_do, druh }
    var meno: String? { [vlakno_nazov, od].compactMap { $0 }.first { !$0.isEmpty } } }
@MainActor final class Otazky: ObservableObject {
    @Published var cakaju: [Otazka] = []
    @Published var chyba = ""
    /// klik čaká 3 s na Späť, až potom sa zapíše; otázka dovtedy ostáva v priečinku, takže sa pri vypnutí nestratí
    @Published var posiela: (q: Otazka, t: String)?
    /// nová otázka sa 1,5 s nedá zodpovedať, aby ju netrafil dvojklik na predošlú (1. 1. 2027 to bolo 1,1 s)
    @Published var zamknute = false
    private var videna: String?, uloha: Task<Void, Never>?
    func klikni(_ q: Otazka, _ t: String) {
        guard posiela == nil, !zamknute, q.dolezite != true else { return }
        chyba = ""; posiela = (q, t); uloha = Task { try? await Task.sleep(for: .seconds(3)); if !Task.isCancelled { posiela = nil; odpovedz(q, t, klik: true); sleduj() } }
    }
    func spat() { uloha?.cancel(); posiela = nil }
    private func sleduj() {
        let id = teraz?.id; guard id != videna else { return }; videna = id; zamknute = id != nil
        if id != nil { Task { try? await Task.sleep(for: .seconds(1.5)); if videna == id { zamknute = false } } }
    }
    private var neskor: [String] = [], casovac: Timer?; private let K: URL
    var teraz: Otazka? { cakaju.first { !neskor.contains($0.id) } }
    var odlozene: Int { cakaju.filter { neskor.contains($0.id) }.count }
    init(_ k: URL = KOREN) { K = k; nacitaj(); casovac = .scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.nacitaj() } } }
    private func jeden(_ t: String) -> String { t.split(whereSeparator: \.isNewline).joined(separator: " ") }
    func nacitaj() {
        let u = K.appendingPathComponent("otazky"), f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; let dnes = f.string(from: Date())
        let n: [Otazka] = ((try? FileManager.default.contentsOfDirectory(atPath: u.path)) ?? []).filter { $0.range(of: "^[A-Za-z0-9_-]+\\.json$", options: .regularExpression) != nil }.sorted().compactMap { m in
            guard let d = try? Data(contentsOf: u.appendingPathComponent(m)), var o = try? JSONDecoder().decode(Otazka.self, from: d), !o.text.isEmpty else { return nil }
            o.id = String(m.dropLast(5)); if let p = o.plati_do, p.prefix(16) < dnes { return nil }; return o }
        if n != cakaju { cakaju = n }; sleduj()
    }
    @Published var podpisuje = false
    private func naDisku(_ q: Otazka) -> Bool {
        guard let d = try? Data(contentsOf: K.appendingPathComponent("otazky/" + q.id + ".json")), var o = try? JSONDecoder().decode(Otazka.self, from: d) else { return false }; o.id = q.id; return o == q }
    /// Kladná odpoveď na dôležitú otázku. Zrušený odtlačok, chyba alebo medzitým zmenená otázka = nič sa neodošle.
    func potvrd(_ q: Otazka, _ m: String) async {
        guard Podpis.moze(q), !podpisuje, !zamknute, q.moznosti?.contains(m) == true, !Podpis.zaporna(m) else { return }
        podpisuje = true; chyba = ""; defer { podpisuje = false }
        guard naDisku(q) else { chyba = T("Otázka sa medzitým zmenila, nič sa neodoslalo."); return nacitaj() }
        do {
            let d = try Podpis.obsah(q, m, Int(Date().timeIntervalSince1970)), p = try await Podpis.podpis(d, dovod: T("potvrdiť: „{0}“ Odpoveď: {1}", q.text, m))
            nacitaj(); guard naDisku(q), cakaju.contains(q) else { chyba = T("Otázka sa medzitým zmenila, nič sa neodoslalo."); return }
            zapis(q, m + "\nPODPIS: " + d.base64EncodedString() + "." + p.base64EncodedString(), "_prst")
        } catch { chyba = T("Nepotvrdené odtlačkom, nič sa neodoslalo.") }
    }
    func zamietni(_ q: Otazka, _ m: String?) { guard !podpisuje, !zamknute else { return }; zapis(q, m ?? T("Zamietnuté"), "_klik") }
    func odloz(_ o: Otazka) { neskor.append(o.id); objectWillChange.send(); sleduj() }
    func ukazOdlozene() { neskor = []; objectWillChange.send(); sleduj() }
    /// najprv sa otázka uzavrie, až potom sa zapíše odpoveď; keď zápis zlyhá, otázka sa vráti
    private func uzavri(_ o: Otazka) -> Bool {
        let u = K.appendingPathComponent("otazky"), h = u.appendingPathComponent("zodpovedane"); try? FileManager.default.createDirectory(at: h, withIntermediateDirectories: true)
        do { try FileManager.default.moveItem(at: u.appendingPathComponent(o.id + ".json"), to: h.appendingPathComponent(o.id + ".json")); nacitaj(); return true } catch { chyba = T("Na túto otázku sa už odpovedať nedá."); nacitaj(); return false }
    }
    func zavri(_ o: Otazka) { _ = uzavri(o) }
    @discardableResult func odpovedz(_ o: Otazka?, _ t: String, klik: Bool) -> Bool {
        let t = t.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, o?.dolezite != true else { return false }
        return zapis(o, t, klik ? "_klik" : "_pisane")
    }
    @discardableResult private func zapis(_ o: Otazka?, _ t: String, _ druh: String) -> Bool {
        chyba = ""; if let o, !uzavri(o) { return false }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd_HHmmss"; let n = f.string(from: Date()) + String(format: "_%09d", Int.random(in: 0..<1_000_000_000)), p = K.appendingPathComponent("prijate")
        let s = o.map { "OTÁZKA \($0.id): \(jeden($0.text))\nOD: \(jeden($0.meno ?? ""))\nVLÁKNO: \(jeden($0.vlakno ?? ""))\nODPOVEĎ: " } ?? ""
        do { try FileManager.default.createDirectory(at: p, withIntermediateDirectories: true); let c = p.appendingPathComponent("." + n + ".cast"); try (s + t + "\n").write(to: c, atomically: false, encoding: .utf8); try FileManager.default.moveItem(at: c, to: p.appendingPathComponent(n + druh + ".txt")); return true }
        catch { chyba = T("Odpoveď sa nepodarilo uložiť, skús to znova."); if let o { let u = K.appendingPathComponent("otazky"); try? FileManager.default.moveItem(at: u.appendingPathComponent("zodpovedane/" + o.id + ".json"), to: u.appendingPathComponent(o.id + ".json")); nacitaj() }; return false }
    }
    /// v rozhovore ostane otázka aj odpoveď, bez technických riadkov
    nonisolated static func citatelne(_ t: String) -> String {
        guard t.hasPrefix("OTÁZKA "), let a = t.range(of: ": "), let b = t.range(of: "\nOD: "), let c = t.range(of: "\nODPOVEĎ: "), a.upperBound <= b.lowerBound else { return t }
        return t[a.upperBound..<b.lowerBound] + "\n→ " + (t[c.upperBound...].components(separatedBy: "\nPODPIS: ").first ?? "")
    }
}

struct Karta: View {
    @ObservedObject var o: Otazky
    var body: some View {
        if let x = o.posiela { HStack { Label(T("Odosielam: {0}", x.t), systemImage: "paperplane.fill").font(.title3.bold()).lineLimit(2); Spacer(); Button(T("Späť")) { o.spat() }.controlSize(.large) }.padding(12).frame(minHeight: 84).background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 10)).padding(.horizontal, 16).padding(.top, 10) }
        else if let q = o.teraz { VStack(alignment: .leading, spacing: 8) {
            HStack { Text(T("Pýta sa {0}", q.meno ?? "Claude")).font(.caption.bold()).foregroundStyle(Color.accentColor); Spacer(); if o.cakaju.count - o.odlozene > 1 { Text(T("ešte {0}", o.cakaju.count - o.odlozene - 1)).font(.caption).foregroundStyle(.secondary) }
                Button(q.dolezite == true ? T("Zavrieť") : T("Neskôr")) { q.dolezite == true ? o.zavri(q) : o.odloz(q) }.controlSize(.small) }
            Text(q.text).font(.title3.bold()).lineLimit(q.dolezite == true ? nil : 5).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            if q.dolezite == true, Podpis.moze(q) { let mo = q.moznosti ?? [], nie = mo.first(where: Podpis.zaporna)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(Array(mo.prefix(6).filter { !Podpis.zaporna($0) }.enumerated()), id: \.offset) { _, m in Button { Task { await o.potvrd(q, m) } } label: { Label(m, systemImage: "touchid").frame(maxWidth: .infinity) }.controlSize(.large).buttonStyle(.bordered).tint(.orange) }
                    Button { o.zamietni(q, nie) } label: { Text(nie ?? T("Zamietnuť")).frame(maxWidth: .infinity) }.controlSize(.large).buttonStyle(.bordered)
                }.disabled(o.zamknute || o.podpisuje) }
            else if q.dolezite == true { Label(T("Potvrď v Claude"), systemImage: "lock.fill").foregroundStyle(.orange) }
            else { LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 8)], alignment: .leading, spacing: 8) { ForEach(Array((q.moznosti ?? []).prefix(6).enumerated()), id: \.offset) { _, m in Button { o.klikni(q, m) } label: { Text(m).lineLimit(2).frame(maxWidth: .infinity) }.controlSize(.large).buttonStyle(.bordered).tint(.accentColor) } }.disabled(o.zamknute) }
        }.padding(12).background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 10)).padding(.horizontal, 16).padding(.top, 10) }
    }
}

/// Písanie odpovede; keď je hore otázka, patrí k nej.
struct Pole: View {
    @ObservedObject var o: Otazky
    @StateObject private var p = Pisem()
    var body: some View {
        let q = p.t.isEmpty ? (o.posiela == nil ? o.teraz.flatMap { $0.dolezite == true ? nil : $0 } : nil) : p.q      // text patrí k tomu, čo bolo hore pri začatí písania
        VStack(alignment: .leading, spacing: 4) {
            if !o.chyba.isEmpty { Text(o.chyba).font(.caption).foregroundStyle(.orange) }
            if !p.t.isEmpty { Text(q.map { T("Odpoveď na: {0}", $0.text) } ?? T("Nová správa")).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            HStack { TextField(q == nil ? T("Napíš správu") : T("Alebo napíš odpoveď na otázku"), text: Binding(get: { p.t }, set: { n in if p.t.isEmpty { p.q = q }; p.t = n })).textFieldStyle(.roundedBorder).controlSize(.large).onSubmit { posli() }
                Button(T("Odoslať")) { posli() }.controlSize(.large).disabled(p.t.trimmingCharacters(in: .whitespaces).isEmpty)
                if o.odlozene > 0 { Button(T("Odložené ({0})", o.odlozene)) { o.ukazOdlozene() }.controlSize(.large) } }
        }.padding(.horizontal, 16).padding(.vertical, 6)
    }
    func posli() { let t = p.t, q = p.q; if o.odpovedz(q, t, klik: false) { p.t = ""; p.q = nil } }
}
@MainActor final class Pisem: ObservableObject { @Published var t = ""; var q: Otazka? }

struct Rozhovor: View {
    @ObservedObject var p: Priebeh
    var body: some View {
        ScrollViewReader { c in ScrollView { VStack(alignment: .leading, spacing: 10) {
            if p.repliky.isEmpty { Text(T("Tu uvidíš, čo si povedal a čo ti Claude odpovedal.")).foregroundStyle(.secondary) }
            ForEach(p.repliky) { r in
                VStack(alignment: r.jeho ? .trailing : .leading, spacing: 2) {
                    Text((r.jeho ? T("Ty") : r.kto) + "  " + r.cas.dropFirst(9).prefix(2) + ":" + r.cas.dropFirst(11).prefix(2)).font(.caption.bold()).foregroundStyle(r.jeho ? Color.secondary : .accentColor)
                    Text(r.text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 10).padding(.vertical, 6).background(r.jeho ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                }.padding(r.jeho ? .leading : .trailing, 50).frame(maxWidth: .infinity, alignment: r.jeho ? .trailing : .leading).id(r.id)
            }
        }.padding(16).id("dole") }.defaultScrollAnchor(.bottom).onChange(of: p.repliky.last?.id) { _, n in if n != nil { Task { c.scrollTo("dole", anchor: .bottom) } } } }
    }
}

/// Jedna ukážka = jedna dlaždica: obrázok je obálka videa alebo zvuku, ďalšie súbory sa prepínajú vo zväčšenom náhľade.
@MainActor struct Dlazdica: @MainActor Identifiable { let u: Ukazka
    var id: String { u.id }
    var subory: [String] { (u.subory ?? []) + (u.weby ?? []) }
    var hrave: [String] { subory.filter { [.video, .zvuk].contains(Druh($0)) } }
    /// čo sa dá vybrať: videá a zvuky, inak všetko
    var volby: [String] { hrave.isEmpty ? subory : hrave + subory.filter { [.web, .text].contains(Druh($0)) } }
    var c: String? { volby.first { jeTu($0) } ?? volby.first }
    var obalka: String? { subory.first { Druh($0) == .obrazok && FileManager.default.fileExists(atPath: $0) } ?? c }
    var nazov: String { (u.nadpis ?? (c as NSString?)?.lastPathComponent ?? "Text") + (volby.count > 1 ? " (\(pocet))" : "") }
    var pocet: String { let n = volby.count, k = n < 5 ? 0 : 1, d = Set(volby.map { Druh($0) }); return "\(n) " + T((d == [.video] ? ["videá", "videí"] : d == [.zvuk] ? ["zvuky", "zvukov"] : d == [.obrazok] ? ["obrázky", "obrázkov"] : d == [.web] ? ["weby", "webov"] : ["súbory", "súborov"])[k]) }
}

/// Mriežka malých celých náhľadov; vybraná ukážka je zväčšená nad ňou.
struct Panel: View {
    @ObservedObject var u: Ukazky
    @ObservedObject var h: Hrac
    var body: some View {
        let d = u.dlazdice, v = u.teraz
        GeometryReader { g in VStack(alignment: .leading, spacing: 8) {
            HStack { Text(T("Ukážky ({0})", d.count)).font(.headline); Spacer(); if u.vidno { Picker(T("Zobrazenie"), selection: $u.zoznam) { Text(T("Mriežka")).tag(false); Text(T("Zoznam")).tag(true) }.pickerStyle(.segmented).labelsHidden().fixedSize() }; if v != nil { Button(T("Celá obrazovka")) { u.plna = true }.keyboardShortcut("f", modifiers: [.command]); Button(T("Zavrieť")) { u.zavri() } }; Button(u.vidno ? T("Skryť") : T("Zobraziť")) { u.vidno.toggle(); if !u.vidno { u.zavri() } } }
            if u.vidno {
                if let v { Detail(d: v, c: u.subor ?? v.c, h: h, vyska: max(180, min(g.size.height * 0.68, (g.size.width - 32) * 9 / 16)), u: u).id(v.id + (u.subor ?? "")) }
                ScrollViewReader { s in ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: u.zoznam ? 330 : 118), spacing: 10, alignment: .top)], alignment: .leading, spacing: 10) {
                    ForEach(d) { x in Button { u.otvor(x) } label: { Nahladik(d: x, vybrana: x.id == u.vybrana, hra: h.hra && x.volby.contains(h.cesta), riadok: u.zoznam) }.buttonStyle(.plain).accessibilityLabel(x.nazov).help(x.nazov).id(x.id) }
                } }.onChange(of: d.first?.id) { _, n in if let n { s.scrollTo(n, anchor: .top) } } }
            }
        }.padding(16) }.frame(maxHeight: u.vidno ? .infinity : 56)
    }
}

/// Veľké očíslované tlačidlá, keď má ukážka viac videí, zvukov alebo webov.
struct Volby: View {
    let d: Dlazdica, c: String?
    @ObservedObject var h: Hrac
    let u: Ukazky
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if d.volby.count > 1 {
                Text(T("Vyber si, sú tu {0}:", d.pocet)).font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 8)], alignment: .leading, spacing: 8) { ForEach(Array(d.volby.enumerated()), id: \.element) { i, x in
                    let t = Label("\(i + 1).  " + (Druh(x) == .web ? x.replacing("https://", with: "") : ((x as NSString).lastPathComponent as NSString).deletingPathExtension), systemImage: h.hra && h.cesta == x ? "pause.fill" : Druh(x) == .obrazok ? "photo" : Druh(x) == .web ? "globe" : Druh(x) == .text ? "doc.text" : "play.fill").lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
                    Group { if x == c { Button { u.vyber(x) } label: { t }.buttonStyle(.borderedProminent) } else { Button { u.vyber(x) } label: { t }.buttonStyle(.bordered) } }.controlSize(.large).help((x as NSString).lastPathComponent)
                } }
            }
        }
    }
}

struct Detail: View {
    let d: Dlazdica, c: String?
    @ObservedObject var h: Hrac
    let vyska: Double      // video je čo najväčšie, dlaždiciam pod ním ostane jeden až dva riadky
    let u: Ukazky
    @StateObject private var n = Obraz()
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(d.nazov).font(.title3.bold())
            if let t = d.u.text, !t.isEmpty { Text(t).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
            Volby(d: d, c: c, h: h, u: u)
            if let c { if !jeTu(c) { Text(T("Súbor chýba: {0}", c)).foregroundStyle(.orange) } else { switch Druh(c) {
                case .video: Video(p: h.p).frame(height: vyska)
                case .zvuk: if d.volby.count == 1 { Button { h.prepni(c) } label: { Label(h.hra ? T("Zastaviť") : T("Prehrať zvuk"), systemImage: h.hra ? "pause.fill" : "play.fill") } }
                case .obrazok: if let o = n.o { Image(nsImage: o).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: vyska) }; Button(T("Otvoriť vo veľkom")) { NSWorkspace.shared.open(URL(fileURLWithPath: c)) }
                case .web: if vOkne(URL(string: c)) { Web(c: c, h: h).frame(height: vyska) } else { Cudzia(c: c) }
                case .text: Button { u.citaj(c) } label: { Label(T("Otvoriť na čítanie"), systemImage: "doc.text") }.controlSize(.large)
                case .ine: Text(T("Tento typ neviem zobraziť: {0}", c)).foregroundStyle(.secondary)
            } } }
            Divider()
        }.task { if let c, Druh(c) == .obrazok { n.o = await Nahlad.daj(c, 1400) } }
    }
}

/// Hranica medzi rozhovorom a ukážkami, dá sa potiahnuť.
struct Hranica: View {
    @ObservedObject var u: Ukazky
    let najviac: Double
    var body: some View {
        ZStack { Divider(); Capsule().fill(.tertiary).frame(width: 40, height: 4) }.frame(height: 10).contentShape(Rectangle()).pointerStyle(.rowResize)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("okno")).onChanged { g in let z = u.zaciatok ?? u.vyska; u.zaciatok = z; u.vyska = min(najviac, max(80, z + g.translation.height)) }.onEnded { _ in u.zaciatok = nil })
            .accessibilityLabel(T("Posunúť hranicu medzi rozhovorom a ukážkami"))
    }
}

@MainActor final class Obraz: ObservableObject { @Published var o: NSImage? }
struct Nahladik: View {
    let d: Dlazdica, vybrana: Bool, hra: Bool, riadok: Bool
    @StateObject private var n = Obraz()
    var znak: String? { guard let c = d.c else { return "text.alignleft" }; if !jeTu(c) { return "questionmark" }; switch Druh(c) { case .web: return n.o == nil ? "globe" : nil; case .video: return hra ? "pause.circle.fill" : "play.circle.fill"; case .zvuk: return hra ? "pause.fill" : "speaker.wave.2.fill"; case .text: return "doc.text"; case .ine: return "doc"; case .obrazok: return n.o == nil ? "photo" : nil } }
    var akcia: String { guard let c = d.c else { return "text" }; if !jeTu(c) { return T("súbor chýba") }; switch Druh(c) { case .web: return T("otvoriť web"); case .video: return hra ? T("zastaviť video") : T("prehrať video"); case .zvuk: return hra ? T("zastaviť zvuk") : T("prehrať zvuk"); case .obrazok: return T("zväčšiť"); case .text: return T("čítať"); case .ine: return T("súbor") } }
    var body: some View {
        Group {
            if riadok { HStack(alignment: .top, spacing: 12) { obraz.frame(width: 120)
                VStack(alignment: .leading, spacing: 3) { Text(d.nazov).font(.headline).lineLimit(1); if let t = d.u.text, !t.isEmpty { Text(t).font(.callout).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading) }; Text(akcia).font(.caption).foregroundStyle(d.c == nil ? Color.secondary : .accentColor) }
                Spacer(minLength: 0) } }
            else { VStack(alignment: .leading, spacing: 4) { obraz; Text(d.nazov).font(.caption).lineLimit(2).multilineTextAlignment(.leading) } }
        }.contentShape(Rectangle()).task(id: d.id) { if let c = d.obalka { n.o = await Nahlad.daj(c, 400) } }
    }
    var obraz: some View {
        ZStack { Rectangle().fill(.quaternary); if let o = n.o { Image(nsImage: o).resizable().scaledToFit() }; if let z = znak { Image(systemName: z).font(.system(size: 24)).foregroundStyle(n.o == nil ? Color.secondary : .white).shadow(radius: n.o == nil ? 0 : 3) } }
            .frame(height: 68).clipShape(RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(vybrana ? Color.accentColor : .clear, lineWidth: 3))
    }
}

/// Zmenšený obrázok alebo záber z videa, aby veľké súbory nezabrali pamäť.
@MainActor enum Nahlad {
    /// priemerný jas 0 až 1; takmer čierny záber nie je dobrý náhľad
    nonisolated static func jas(_ o: CGImage) -> Double {
        var b = [UInt8](repeating: 0, count: 256); b.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 16, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)?.draw(o, in: CGRect(x: 0, y: 0, width: 16, height: 16)) }
        return Double(b.reduce(0) { $0 + Int($1) }) / 65280
    }
    static let pam = NSCache<NSString, NSImage>()
    static func daj(_ c: String, _ px: Int) async -> NSImage? {
        if let o = pam.object(forKey: "\(px) \(c)" as NSString) { return o }
        let d = Druh(c); guard d == .obrazok || d == .video else { return nil }
        let o: CGImage? = await Task.detached {
            if d == .video { let a = AVURLAsset(url: URL(fileURLWithPath: c)), g = AVAssetImageGenerator(asset: a), t = (try? await a.load(.duration).seconds) ?? 4; var prvy: CGImage?
                for z in [0.25, 0.5, 0.7, 0.1] { guard let o = try? await g.image(at: CMTime(seconds: t.isFinite ? t * z : 1, preferredTimescale: 600)).image else { continue }; prvy = prvy ?? o; if jas(o) > 0.08 { return o } }
                return prvy }
            guard let z = CGImageSourceCreateWithURL(URL(fileURLWithPath: c) as CFURL, nil) else { return nil }
            return CGImageSourceCreateThumbnailAtIndex(z, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: px] as CFDictionary)
        }.value
        guard let o else { return nil }
        let n = NSImage(cgImage: o, size: NSSize(width: o.width / 2, height: o.height / 2)); pam.setObject(n, forKey: "\(px) \(c)" as NSString); return n
    }
}

/// AVPlayerView priamo: VideoPlayer zo SwiftUI v aplikácii postavenej cez swiftc spadne.
struct Video: NSViewRepresentable {
    let p: AVPlayer
    func makeNSView(context: Context) -> AVPlayerView { let v = AVPlayerView(); v.controlsStyle = .inline; v.player = p; return v }
    func updateNSView(_ v: AVPlayerView, context: Context) {}
}

/// Ukážka na celú obrazovku. Rozhovor beží ďalej, vpravo hore vidno, či modul počúva.
struct Plna: View {
    @ObservedObject var u: Ukazky
    @ObservedObject var h: Hrac
    let farba: Color, stav: String
    var o: Otazky? = nil
    var body: some View {
        let d = u.teraz, i = u.dlazdice.firstIndex { $0.id == u.vybrana } ?? 0
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Text(d?.nazov ?? "").font(.title.bold()).lineLimit(1); Spacer()
                Circle().fill(farba).frame(width: 12, height: 12); Text(stav).font(.title3)
                Button { u.posun(-1) } label: { Image(systemName: "chevron.left") }.keyboardShortcut(.leftArrow, modifiers: []).disabled(i == 0).accessibilityLabel(T("Predošlá ukážka"))
                Text(T("{0} z {1}", i + 1, u.dlazdice.count)).monospacedDigit()
                Button { u.posun(1) } label: { Image(systemName: "chevron.right") }.keyboardShortcut(.rightArrow, modifiers: []).disabled(i + 1 >= u.dlazdice.count).accessibilityLabel(T("Ďalšia ukážka"))
                Button(T("Späť (Esc)")) { u.plna = false }.keyboardShortcut(.cancelAction)
            }.controlSize(.large)
            if let o { Karta(o: o) }
            if let d { Volby(d: d, c: u.subor ?? d.c, h: h, u: u); Obsah(d: d, c: u.subor ?? d.c, h: h, u: u).id(d.id + (u.subor ?? "")).frame(maxWidth: .infinity, maxHeight: .infinity) }
        }.padding(20).background(Color(white: 0.08)).environment(\.colorScheme, .dark)
    }
}

struct Obsah: View {
    let d: Dlazdica, c: String?
    @ObservedObject var h: Hrac
    let u: Ukazky
    @StateObject private var n = Obraz()
    var body: some View {
        VStack(spacing: 14) {
            if let c { if !jeTu(c) { Text(T("Súbor chýba: {0}", c)).font(.title2).foregroundStyle(.orange) } else { switch Druh(c) {
                case .video: Video(p: h.p)
                case .web: if vOkne(URL(string: c)) { Web(c: c, h: h) } else { Spacer(); Cudzia(c: c).font(.title2).controlSize(.large); Spacer() }
                case .obrazok: if let o = n.o { Image(nsImage: o).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity) } else { Spacer() }
                case .zvuk: Spacer(); Button { h.prepni(c) } label: { Label(h.hra ? T("Zastaviť") : T("Prehrať"), systemImage: h.hra ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 54)) }.buttonStyle(.plain); Spacer()
                case .text: Spacer(); Button { u.citaj(c) } label: { Label(T("Otvoriť na čítanie"), systemImage: "doc.text").font(.title2) }.controlSize(.large); Spacer()
                case .ine: Text(T("Tento typ neviem zobraziť: {0}", c)).font(.title2)
            } } }
            if let t = d.u.text, !t.isEmpty {
                if c == nil { ScrollView { Text(t).font(.system(size: 30)).lineSpacing(8).textSelection(.enabled).frame(maxWidth: 1000, alignment: .leading).frame(maxWidth: .infinity) } }
                else { Text(t).font(.title2).lineLimit(3).textSelection(.enabled) }
            }
        }.task { if let c, Druh(c) == .obrazok { n.o = await Nahlad.daj(c, 3200) } }
    }
}

/// Webová stránka bez uložených prihlásení; cudzie odkazy idú do prehliadača, mikrofón a kamera sú zakázané.
struct Web: NSViewRepresentable {
    let c: String, h: Hrac
    @MainActor final class Strazca: NSObject, WKNavigationDelegate, WKUIDelegate {
        var casovac: Timer?
        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            guard a.targetFrame?.isMainFrame ?? true else { return decisionHandler(.allow) }
            if vOkne(a.request.url), a.targetFrame != nil { return decisionHandler(.allow) }
            decisionHandler(.cancel); if a.navigationType == .linkActivated, let u = a.request.url { if vOkne(u) { w.load(URLRequest(url: u)) } else { Task { otvorVonku(u) } } }
        }
        func webView(_ w: WKWebView, requestMediaCapturePermissionFor o: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) { decisionHandler(.deny) }
    }
    func makeCoordinator() -> Strazca { Strazca() }
    func makeNSView(context: Context) -> WKWebView {
        let n = WKWebViewConfiguration(); n.websiteDataStore = .nonPersistent(); let w = WKWebView(frame: .zero, configuration: n); w.navigationDelegate = context.coordinator; w.uiDelegate = context.coordinator
        if let u = URL(string: c) { w.load(URLRequest(url: u)) }
        let h = h; context.coordinator.casovac = .scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak w] _ in MainActor.assumeIsolated { guard let w else { return }
            // verejné requestMediaPlaybackState hlásilo „hrá“ aj pri tichej stránke; toto platí iba pre skutočný zvuk
            if w.responds(to: Selector(("_isPlayingAudio"))) { h.web = w.value(forKey: "_isPlayingAudio") as? Bool ?? false } else { w.requestMediaPlaybackState { s in h.web = s == .playing } } } }
        return w
    }
    func updateNSView(_ w: WKWebView, context: Context) {}
    static func dismantleNSView(_ w: WKWebView, coordinator k: Strazca) { k.casovac?.invalidate(); w.pauseAllMediaPlayback(); w.loadHTMLString("", baseURL: nil) }
}
