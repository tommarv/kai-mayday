import AppKit
import SwiftUI

/// Inštalácia z balíka. Iba tam platí demo a licencia; vlastnú inštaláciu autora okno ani jadro nekontroluje.
let SAMOSTATNA = KOREN == MODUL.appendingPathComponent("data")

/// Stav licencie počíta jedine kod/demo.py; okno ho iba ukazuje a podáva mu kľúč.
struct StavLicencie: Decodable {
    var stav = "", smie = true, dni = 0, doDna: String?, kod = "", predaj = false, upozorni = false, poskodene = false, kluc: String?
    enum CodingKeys: String, CodingKey { case stav, smie, dni, doDna = "do", kod, predaj, upozorni, poskodene, kluc }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); stav = try c.decode(String.self, forKey: .stav); smie = try c.decode(Bool.self, forKey: .smie)
        dni = try c.decodeIfPresent(Int.self, forKey: .dni) ?? 0; doDna = try c.decodeIfPresent(String.self, forKey: .doDna); kod = try c.decodeIfPresent(String.self, forKey: .kod) ?? ""; kluc = try c.decodeIfPresent(String.self, forKey: .kluc)
        predaj = try c.decodeIfPresent(Bool.self, forKey: .predaj) ?? false; upozorni = try c.decodeIfPresent(Bool.self, forKey: .upozorni) ?? false; poskodene = try c.decodeIfPresent(Bool.self, forKey: .poskodene) ?? false
    }
    /// dátum podľa jazyka okna
    @MainActor var datum: String { guard let d = doDna, let t = try? Date(d, strategy: .iso8601.year().month().day()) else { return doDna ?? "" }; return t.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: Nastavenia.o.jazyk)).vUTC) }
    @MainActor var veta: String { switch stav {
        case "plati": upozorni ? T("Licencia sa končí {0}. Sama sa nepredĺži.", datum) : T("Licencia platí do {0}.", datum)
        case "demo": T("Demo, ostáva dní: {0}.", dni)
        case "skoncila": T("Licencia sa skončila {0}. Diktovanie a rozhovor sú vypnuté, ostatné funguje.", datum)
        default: poskodene ? T("Záznam o deme je poškodený. Napíš nám cez Nastavenia → Licencia.") : T("Demo sa skončilo. Diktovanie a rozhovor sú vypnuté, ostatné funguje.") } }
}
extension Date.FormatStyle { var vUTC: Date.FormatStyle { var s = self; s.timeZone = .gmt; return s } }

@MainActor final class Licencia: ObservableObject {
    static let o = Licencia()
    @Published var s: StavLicencie?; @Published var odpoved = ""; @Published var robi = false; @Published var okno = false; @Published var kam = SAMOSTATNA && Nastavenia.citaj()["pomocnik"] == nil
    func obnov() { if SAMOSTATNA { spusti(nil) } }
    private var kupeny = ""
    func vloz(_ k: String) { kupeny = k.uppercased().filter { "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".contains($0) }; spusti(k) }
    private func spusti(_ k: String?) {
        guard !robi, let py = Nastavenia.python else { odpoved = T("Stav licencie sa nedá zistiť."); return }; robi = true; odpoved = ""
        Task.detached {
            let p = Process(), dnu = Pipe(), von = Pipe(); p.executableURL = URL(fileURLWithPath: py); p.arguments = ["-B", MODUL.appendingPathComponent("kod/demo.py").path, k == nil ? "stav" : "kluc"]; p.standardInput = dnu; p.standardOutput = von; p.standardError = FileHandle.nullDevice; var n: StavLicencie?
            fcntl(dnu.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            if (try? p.run()) != nil { try? dnu.fileHandleForWriting.write(contentsOf: Data((k ?? "").utf8)); try? dnu.fileHandleForWriting.close(); let d = von.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit(); n = try? JSONDecoder().decode(StavLicencie.self, from: d) }
            await self.hotovo(n)
        }
    }
    private func hotovo(_ n: StavLicencie?) {
        robi = false; guard let n else { odpoved = T("Stav licencie sa nedá zistiť."); return }; s = n
        switch n.kluc { case "plati": odpoved = T("Licencia platí do {0}.", n.datum); case "aktivovat": odpoved = T("Otvorila sa stránka marvtechnologies.sk. Kľúč na nej raz over a licenciu vlož sem."); if let u = URL(string: "https://marvtechnologies.sk/kai-mayday/" + (Nastavenia.o.jazyk == "sk" ? "aktivuj" : "activate") + ".html#kod=\(n.kod)&kluc=\(kupeny)") { NSWorkspace.shared.open(u) }; case "neplatny": odpoved = T("Kľúč nesedí. Skontroluj, či je skopírovaný celý."); case "ine_zariadenie": odpoved = T("Tento kľúč patrí inému zariadeniu."); case "skoncila": odpoved = T("Platnosť tohto kľúča sa už skončila."); case "nevydavame": odpoved = T("Kľúče sa v tejto verzii ešte nevydávajú."); default: break }
    }
    /// predvyplnený e-mail; odošle ho až človek
    func mail(_ kod: String) -> URL? {
        var u = URLComponents(); u.scheme = "mailto"; u.path = "info@marvtechnologies.sk"
        u.queryItems = [URLQueryItem(name: "subject", value: T("KAI Mayday: licencia")), URLQueryItem(name: "body", value: [T("Dobrý deň, chcem licenciu KAI Mayday na rok."), T("Kód zariadenia: {0}", kod), T("Meno alebo firma:") + " "].joined(separator: "\n\n"))]; return u.url
    }
}

struct LicenciaOkno: View {
    @ObservedObject var l: Licencia
    @Environment(\.dismiss) private var zavri
    @StateObject private var k = Dvojica()
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(T("Licencia")).font(.title2.bold())
            if let s = l.s {
                Text(s.veta).foregroundStyle(s.upozorni ? .orange : .primary).fixedSize(horizontal: false, vertical: true)
                LabeledContent(T("Kód zariadenia")) { HStack { Text(s.kod).font(.body.monospaced()).textSelection(.enabled); Button(T("Kopírovať")) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s.kod, forType: .string); l.odpoved = T("Skopírované.") } } }
                VStack(alignment: .leading, spacing: 4) {
                    Button(s.predaj ? T("Kúpiť licenciu, 10 € na rok") : T("Napísať nám o licenciu")) { if let u = l.mail(s.kod) { NSWorkspace.shared.open(u) } }
                    Button(T("Obchodné podmienky")) { NSWorkspace.shared.open(URL(string: "https://marvtechnologies.sk/kai-mayday/" + (Nastavenia.o.jazyk == "sk" ? "podmienky" : "terms") + ".html")!) }.buttonStyle(.link)
                    Text(T("Otvorí sa e-mail na info@marvtechnologies.sk s kódom zariadenia. Odošleš ho sám, aplikácia nič neposiela.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                if s.predaj {
                    Text(T("Licenčný kľúč")); SecureField("KAI-…", text: $k.a).font(.body.monospaced())
                    Button(T("Vložiť kľúč")) { l.vloz(k.a) }.disabled(l.robi || k.a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Text(T("Kúpený kľúč sa raz overí na stránke marvtechnologies.sk. Kľúč sa zašifruje už v prehliadači, odošle sa iba jeho odtlačok a kód zariadenia. Potom platí iba v tomto zariadení.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else { Text(T("Kľúče sa v tejto verzii ešte nevydávajú.")).foregroundStyle(.secondary) }
            } else if l.odpoved.isEmpty { Text(T("Zisťujem stav licencie.")).foregroundStyle(.secondary) }
            if !l.odpoved.isEmpty { Text(l.odpoved).font(.callout.bold()).fixedSize(horizontal: false, vertical: true) }
            HStack { Spacer(); Button(T("Zavrieť")) { zavri() }.keyboardShortcut(.cancelAction) }
        }.padding(20).frame(width: 460).onAppear { l.obnov() }
    }
}

/// Prvé spustenie balíka: kam má ísť text. Opýta sa raz, predvolená je schránka.
struct Kam: View {
    @ObservedObject var n: Nastavenia
    @Environment(\.dismiss) private var zavri
    private func volba(_ k: String, _ a: String, _ b: String) -> some View {
        Button { n.uloz("pomocnik", k); zavri() } label: { VStack(alignment: .leading, spacing: 3) { Text(a).font(.headline); Text(b).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading).padding(12).background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10)).contentShape(Rectangle()) }.buttonStyle(.plain)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text(T("Kam má ísť tvoj text?")).font(.title2.bold()); Spacer()
                Picker("", selection: Binding(get: { n.jazyk }, set: { n.uloz("jazyk", $0); n.uloz("rec", $0) })) { ForEach(Nastavenia.okna, id: \.self) { Text(n.nazov($0)).tag($0) } }.labelsHidden().fixedSize() }
            volba("schranka", T("Kamkoľvek"), T("Text sa skopíruje a ty ho vložíš cez ⌘V."))
            volba("chatgpt", "ChatGPT", T("Text sa skopíruje a otvorí sa ChatGPT."))
            volba("claude", "Claude", T("Treba agenta Claude Code, inak text nikto neprečíta."))
            Text(T("Zmeníš to kedykoľvek v Nastaveniach.")).font(.callout).foregroundStyle(.secondary)
        }.padding(20).frame(width: 440).onDisappear { if Nastavenia.citaj()["pomocnik"] == nil { n.uloz("pomocnik", "schranka") } }
    }
}

/// Diktáty od spustenia okna, keď text ide do schránky: dá sa znova skopírovať, aj keď schránku medzitým prepísalo niečo iné.
struct Diktaty: View {
    @ObservedObject var s: Stav
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 10) {
            if s.diktaty.isEmpty { Text(T("Tu uvidíš svoje diktáty, kým je okno otvorené.")).foregroundStyle(.secondary) }
            ForEach(Array(s.diktaty.enumerated()), id: \.offset) { _, t in HStack(alignment: .top) { Text(t).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading); Button(T("Kopírovať")) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(t, forType: .string) }.controlSize(.small) }.padding(10).background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10)) }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading) }.defaultScrollAnchor(.bottom)
    }
}
