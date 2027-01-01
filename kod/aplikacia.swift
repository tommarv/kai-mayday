import AppKit
import AVFoundation
import CryptoKit
import SwiftUI

/// Priečinok modulu: tam, kde leží aplikácia; keď ju niekto presunie, cesta z postav.sh.
let MODUL: URL = {
    #if SKUSKA
    return URL(fileURLWithPath: ProcessInfo.processInfo.environment["MAYDAY_MODUL"] ?? ".")
    #else
    let v = Bundle.main.bundleURL.deletingLastPathComponent()
    if FileManager.default.fileExists(atPath: v.appendingPathComponent("kod/mayday.py").path) { return v }
    return URL(fileURLWithPath: Bundle.main.object(forInfoDictionaryKey: "KAIModul") as? String ?? v.path)
    #endif
}()
/// Správy ležia vedľa hlasovej časti; samostatná inštalácia má vlastný priečinok data (rovnako v kod/mayday.py).
let KOREN: URL = { let n = MODUL.deletingLastPathComponent(); return FileManager.default.fileExists(atPath: n.appendingPathComponent("odpoved").path) ? n : MODUL.appendingPathComponent("data") }()

/// nastavenia.json: jazyk, oslovenie, skok, oslovenia, agenti, weby, python. Jadro ho číta samo, zmena platí hneď.
@MainActor final class Nastavenia: ObservableObject {
    static let o = Nastavenia()
    nonisolated private static let u = MODUL.appendingPathComponent("nastavenia.json")
    nonisolated static func citaj() -> [String: Any] { (try? Data(contentsOf: u)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:] }
    nonisolated static let weby = Set((citaj()["weby"] as? [String] ?? []).map { $0.lowercased() })
    nonisolated static let agenti = citaj()["agenti"] as? [String: String] ?? [:]
    nonisolated static var python: String? { ([citaj()["python"] as? String, MODUL.appendingPathComponent("venv/bin/python").path, NSHomeDirectory() + "/whisper-env/venv/bin/python"].compactMap { $0 }).first { FileManager.default.isExecutableFile(atPath: $0) } }
    @Published private(set) var jazyk: String; @Published private(set) var oslovenie: Bool; @Published private(set) var pomocnik: String; @Published private(set) var skok: Bool; @Published private(set) var dni: Int; @Published private(set) var rec: String; @Published private(set) var zaciatok = "Mayday"; @Published private(set) var koniec = "koniec"
    /// čo vie Whisper a oddeľuje slová medzerou; ostatné (čínština, japončina, thajčina…) zatiaľ nie, slovo Mayday by sa v nich nenašlo
    static let reci = "af am ar as az ba be bg bn br bs ca cs cy da de el en es et eu fa fi fo fr gl gu ha haw he hi hr ht hu hy id is it ka kk kn ko la lb ln lt lv mg mi mk ml mn mr ms mt ne nl nn no oc pa pl ps pt ro ru sa sd si sk sl sn so sq sr su sv sw ta te tg tk tl tr tt uk ur uz vi yi yo".split(separator: " ").map(String.init)
    /// jazyky okna = súbory v kod/jazyky s textami; slovenčina je v kóde
    static let okna: [String] = ["sk"] + ((try? FileManager.default.contentsOfDirectory(atPath: MODUL.appendingPathComponent("kod/jazyky").path)) ?? []).filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }.filter { $0 != "sk" && !Jazyk.daj($0).texty.isEmpty }.sorted()
    func nazov(_ k: String) -> String { let n = Jazyk.daj(k).nazov; if !n.isEmpty { return n }; let s = Locale(identifier: k).localizedString(forLanguageCode: k) ?? k; return s.prefix(1).uppercased() + s.dropFirst() }
    private func obnovRec() { let n = Self.citaj(), v = (n["slova"] as? [String: [String: String]])?[rec], j = Jazyk.daj(rec).rec ?? Jazyk.daj("en").rec; zaciatok = v?["start"] ?? j?.start?.first ?? "Mayday"; koniec = v?["koniec"] ?? j?.koniec?.first ?? "over and out" }
    func slova(_ a: String?, _ b: String?) { var v = Self.citaj()["slova"] as? [String: Any] ?? [:]; let t = { (x: String) in x.trimmingCharacters(in: .whitespacesAndNewlines) }; if let a, let b { v[rec] = ["start": t(a), "koniec": t(b)] } else { v[rec] = nil }; uloz("slova", v); obnovRec() }
    private init() { let n = Self.citaj(); jazyk = n["jazyk"] as? String ?? "sk"; oslovenie = n["oslovenie"] as? Bool ?? false; pomocnik = n["pomocnik"] as? String == "chatgpt" ? "chatgpt" : "claude"; skok = n["skok"] as? Bool ?? false; dni = n["mazat_dni"] as? Int ?? 0; rec = n["rec"] as? String ?? n["jazyk"] as? String ?? "sk"; obnovRec() }
    @discardableResult func uloz(_ k: String, _ v: Any) -> Bool {
        var n = Self.citaj(); if n.isEmpty, FileManager.default.fileExists(atPath: Self.u.path) { return false }      // pokazený súbor neprepíše
        n[k] = v
        if k == "mazat_dni" { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd_HHmmss"; if v as? Int == 0 { n["mazat_od"] = nil } else if n["mazat_od"] == nil { n["mazat_od"] = f.string(from: Date()) } }      // staršie texty ostanú
        guard let d = try? JSONSerialization.data(withJSONObject: n, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]), (try? d.write(to: Self.u, options: .atomic)) != nil else { return false }
        switch k { case "jazyk": jazyk = v as? String ?? jazyk; case "rec": rec = v as? String ?? rec; obnovRec(); case "oslovenie": oslovenie = v as? Bool ?? false; case "pomocnik": pomocnik = v as? String ?? "claude"; case "skok": skok = v as? Bool ?? false; case "mazat_dni": dni = v as? Int ?? 0; default: break }; return true
    }
}
/// text v zvolenom jazyku; {0}, {1} sú doplnené hodnoty
@MainActor func T(_ s: String, _ a: CustomStringConvertible...) -> String {
    let k = Nastavenia.o.jazyk; var t = k == "sk" ? s : Jazyk.daj(k).texty[s] ?? Jazyk.daj("en").texty[s] ?? s; for (i, x) in a.enumerated() { t = t.replacingOccurrences(of: "{\(i)}", with: x.description) }; return t }

/// kod/jazyky/<kód>.json; nový jazyk sa pridá súborom, bez zmeny kódu
struct Jazyk: Decodable { var nazov = "", texty: [String: String] = [:], rec: Rec?
    struct Rec: Decodable { var start: [String]?, koniec: [String]? }
    nonisolated(unsafe) private static var pam: [String: Jazyk] = [:]; private static let zamok = NSLock()
    static func daj(_ k: String) -> Jazyk { zamok.withLock { if let j = pam[k] { return j }; let j = (try? Data(contentsOf: MODUL.appendingPathComponent("kod/jazyky/\(k).json"))).flatMap { try? JSONDecoder().decode(Jazyk.self, from: $0) } ?? Jazyk(); pam[k] = j; return j } }
}
struct Hlasenie: Decodable { var stav: String?; var text: String?; var sprava: String?; var posledne: String?; var zvuk: String?; var uroven: Double?; var zhoda: Double?; var sedi: Bool?; var neiste: String?; var okno: String? }

/// Mikrofón → 16 kHz mono → prepis (kod/mayday.py). Zvuk sa nikam neukladá.
final class Mikrofon: @unchecked Sendable {
    private let motor = AVAudioEngine(), rad = DispatchQueue(label: "zvuk")
    private let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
    private var prevod: AVAudioConverter?
    private var sledovac: NSObjectProtocol?
    /// Po pripojení či odpojení slúchadiel sa motor sám zastaví, preto ho treba spustiť znova; ak to nejde, ohlási chybu.
    func spusti(do vystup: FileHandle, chyba: @escaping @MainActor (String) -> Void) throws {
        try nahod(vystup)
        sledovac = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.motor.inputNode.removeTap(onBus: 0); self.motor.stop()
            do { try self.nahod(vystup) } catch { let s = error.localizedDescription; MainActor.assumeIsolated { chyba(s) } }
        }
    }
    private func nahod(_ vystup: FileHandle) throws {
        let vstup = motor.inputNode
        let prijmi: @Sendable (AVAudioPCMBuffer) -> Void = { [self] b in
            if prevod == nil || prevod!.inputFormat != b.format { prevod = AVAudioConverter(from: b.format, to: format) }
            guard let prevod, let o = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(b.frameLength) * 16000 / b.format.sampleRate) + 32) else { return }
            var dane = false
            prevod.convert(to: o, error: nil) { _, s in if dane { s.pointee = .noDataNow; return nil }; dane = true; s.pointee = .haveData; return b }
            guard o.frameLength > 0, let p = o.int16ChannelData else { return }
            let d = Data(bytes: p[0], count: Int(o.frameLength) * 2)
            rad.async { try? vystup.write(contentsOf: d) }
        }
        let f = vstup.outputFormat(forBus: 0)
        guard f.sampleRate > 0, f.channelCount > 0 else { throw NSError(domain: "KAI", code: 1, userInfo: [NSLocalizedDescriptionKey: "0 Hz"]) }
        if #available(macOS 27, *) { try vstup.installAudioTap(onBus: 0, bufferSize: 4096, format: f) { b, _ in prijmi(AVAudioPCMBuffer(copying: b)) } }      // installTap je od macOS 27 zastaraný
        else { vstup.installTap(onBus: 0, bufferSize: 4096, format: f) { @Sendable b, _ in prijmi(b) } }
        motor.prepare(); try motor.start()
    }
    func zastav() { if let s = sledovac { NotificationCenter.default.removeObserver(s); sledovac = nil }; motor.inputNode.removeTap(onBus: 0); motor.stop() }
}

/// zvlášť, aby hodnota mikrofónu neprekresľovala celé okno
@MainActor final class Uroven: ObservableObject { @Published var h = 0.0; @Published var vstup = ""; var kedy = Date.distantPast
    func nova(_ u: Double) { if u != h { h = u }; if Date().timeIntervalSince(kedy) > 5 { kedy = Date(); let n = AVCaptureDevice.default(for: .audio)?.localizedName ?? T("žiadny mikrofón"); if n != vstup { vstup = n } } }
}
struct Hlasitost: View { @ObservedObject var m: Uroven
    var body: some View { ProgressView(value: m.h).tint(m.h > 0.3 ? .green : .gray); Text(T("Mikrofón: {0}", m.vstup)).font(.caption).foregroundStyle(.secondary) }
}

@MainActor final class Stav: ObservableObject {
    enum Rezim: String { case vypnute, pripravujem, pocuvam, zapisujem, ucim, rozhovor, premyslam, hovori, chyba }
    var vRozhovore: Bool { [.rozhovor, .premyslam, .hovori].contains(rezim) }
    @Published var rezim = Rezim.vypnute
    @Published var text = ""
    @Published var sprava = ""
    @Published var posledne = ""
    let mik = Uroven()
    @Published var zhoda: Double?
    @Published var sedi = false
    @Published var neiste = ""
    #if SKUSKA
    static let kontrola = FileManager.default.temporaryDirectory.appendingPathComponent("mayday_skuska_kontrola.txt")
    #else
    private static let kontrola = MODUL.appendingPathComponent("hlas/kontrola.txt")
    #endif
    /// rovnaký zápis ako v kod/mayday.py: voľnejšia platí, iba kým sa nezmení hlasový vzor
    static func podpisBeznej() -> String {
        func h(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }
        return "bezna " + h(Data(("bezna " + ((try? Data(contentsOf: MODUL.appendingPathComponent("hlas/zive.npz"))).map(h) ?? "-")).utf8))
    }
    static func jePrisna() -> Bool { (try? String(contentsOf: kontrola, encoding: .utf8)).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } != podpisBeznej() }
    @Published private(set) var prisna = Stav.jePrisna()
    private func zapisPrisnu(_ z: Bool) { try? (z ? "prisna" : Stav.podpisBeznej()).write(to: Stav.kontrola, atomically: true, encoding: .utf8); prisna = Stav.jePrisna() }
    var naPovel: (String) -> Void = { _ in }
    private let hlaska = NSSound(contentsOf: MODUL.appendingPathComponent("zvuky/ano.wav"), byReference: false)     // „Áno?“ jeho hlasom
    private var proces: Process?
    private var mikrofon: Mikrofon?
    var vypnuty: Bool { rezim == .vypnute || rezim == .chyba }

    func prepni() { vypnuty ? zapni() : vypni() }

    func zapni() {
        rezim = .pripravujem; sprava = T("Načítavam prepis, chvíľu to trvá.")
        Task {
            guard await AVCaptureDevice.requestAccess(for: .audio) else { return zlyhalo(T("Mikrofón nie je povolený. Zapni ho v Nastavenia → Súkromie a bezpečnosť → Mikrofón → KAI Mayday.")) }
            guard let python = Nastavenia.python else { return zlyhalo(T("Chýba Python s knižnicami na prepis. Nastav cestu „python“ v nastavenia.json.")) }
            let p = Process(), dnu = Pipe(), von = Pipe()
            p.executableURL = URL(fileURLWithPath: python); p.arguments = ["-B", MODUL.appendingPathComponent("kod/mayday.py").path]
            p.standardInput = dnu; p.standardOutput = von
            p.standardError = { let u = MODUL.appendingPathComponent("chyby.log"); FileManager.default.createFile(atPath: u.path, contents: nil); return try? FileHandle(forWritingTo: u) }() ?? FileHandle.nullDevice
            fcntl(dnu.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
            p.terminationHandler = { q in Task { @MainActor in if self.proces === q { self.zlyhalo(T("Prepis sa zastavil. Podrobnosti sú v mayday/chyby.log.")) } } }
            do { try p.run() } catch { return zlyhalo(T("Prepis sa nespustil: {0}", error.localizedDescription)) }
            proces = p
            Task.detached {
                do { for try await r in von.fileHandleForReading.bytes.lines { if let h = try? JSONDecoder().decode(Hlasenie.self, from: Data(r.utf8)) { await self.prislo(h, p, dnu.fileHandleForWriting) } } } catch {}
            }
        }
    }

    private func prislo(_ h: Hlasenie, _ p: Process, _ dnu: FileHandle) {
        guard proces === p else { return }
        if let o = h.okno { naPovel(o) }
        if let u = h.uroven { mik.nova(u); return }
        if let z = h.zhoda { zhoda = z; sedi = h.sedi ?? false; return }
        if let s = h.stav.flatMap(Rezim.init) { rezim = s; prisna = Stav.jePrisna() }      // po novom učení platí zasa prísna
        if rezim == .pocuvam, mikrofon == nil {
            sprava = ""; let m = Mikrofon()
            do { try m.spusti(do: dnu) { self.zlyhalo(T("Mikrofón sa po zmene zariadenia nespustil: {0}", $0)) }; mikrofon = m } catch { return zlyhalo(T("Mikrofón sa nespustil: {0}", error.localizedDescription)) }
        }
        if let t = h.text { text = t }
        if let t = h.sprava { sprava = t }
        if let t = h.posledne { posledne = t }
        if let t = h.neiste { neiste = t } else if h.stav != nil { neiste = "" }
        if let z = h.zvuk { let n = z == "ano" ? (hlaska ?? NSSound(named: "Tink")) : NSSound(named: z); n?.stop(); n?.play() }
    }

    func vypni() {
        let p = proces; proces = nil; mikrofon?.zastav(); mikrofon = nil
        if let p, p.isRunning { p.terminate() }
        text = ""; sprava = ""; neiste = ""; rezim = .vypnute
    }
    private func zlyhalo(_ s: String) { vypni(); sprava = s; rezim = .chyba; NSSound(named: "Basso")?.play() }
    func odosli() { if let p = proces { kill(p.processIdentifier, SIGUSR1) } }
    /// zapnúť smie ktokoľvek, vypnúť iba s odtlačkom
    func nastavPrisnu(_ z: Bool) { if z { zapisPrisnu(true) } else { Prst.over(T("vypnúť prísnu kontrolu hlasu"), nie: { self.sprava = $0 }) { self.zapisPrisnu(false) } } }
    var ucilo = 0
    func nauc() { Prst.over(T("naučiť modul nový hlas"), nie: { self.sprava = $0 }) { self.ucilo += 1; self.zacniUcit() } }
    private func zacniUcit() { if let p = proces { kill(p.processIdentifier, SIGHUP) } }
    func rozhovor() { if let p = proces { kill(p.processIdentifier, SIGWINCH) } }
    /// spoľahlivé prerušenie tlačidlom; zahodí aj odpovede, ktoré čakajú
    func prerus() { Stav.umlc() }
    static func umlc() {
        let c = KOREN.appendingPathComponent("odpoved/povedz_odpoved.py").path; guard let py = Nastavenia.python, FileManager.default.fileExists(atPath: c) else { return }
        let p = Process(); p.executableURL = URL(fileURLWithPath: py); p.arguments = ["-B", c, "stop"]; p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice; try? p.run()
    }
    func zahod() { if let p = proces { kill(p.processIdentifier, SIGUSR2) } }
}

struct Okno: View {
    @ObservedObject var s: Stav
    @ObservedObject private var n = Nastavenia.o
    @StateObject private var u = Ukazky()
    @StateObject private var c = Citac()
    @StateObject private var p: Priebeh
    @StateObject private var o: Otazky
    init(s: Stav, koren: URL = KOREN) { self.s = s; _p = StateObject(wrappedValue: Priebeh(koren)); _o = StateObject(wrappedValue: Otazky(koren)) }
    var farba: Color { switch s.rezim { case .zapisujem: .red; case .ucim: .blue; case .rozhovor: .red; case .premyslam: .orange; case .hovori: .purple; case .pocuvam: .green; case .pripravujem, .chyba: .orange; case .vypnute: .gray } }
    var nadpis: String { switch s.rezim { case .zapisujem: T("Zapisujem, na konci povedz „{0}“", n.koniec); case .ucim: T("Učím sa tvoj hlas"); case .rozhovor: T("Rozhovor: hovor, počúvam"); case .premyslam: T("Rozhovor: premýšľam"); case .hovori: T("Rozhovor: odpovedám"); case .pocuvam: T("Čakám na slovo {0}", n.zaciatok); case .pripravujem: T("Pripravujem sa"); case .chyba: T("Nepočúvam"); case .vypnute: T("Vypnuté, nepočúvam") } }
    var body: some View {
        Group { if u.plna { Plna(u: u, h: u.hrac, farba: farba, stav: nadpis, o: o) } else { zaklad } }.id(n.jazyk)
            .onAppear { c.hrac = u.hrac; u.naText = { c.otvor(URL(fileURLWithPath: $0)) }; s.naPovel = { ["zavri_subor", "zavri_vsetky", "precitaj", "stop"].contains($0) ? c.povel($0) : u.povel($0) } }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { _ in u.plna = false }
    }
    var zaklad: some View {
        VStack(spacing: 0) {
            ovladanie; Divider(); Karta(o: o)
            if !c.subory.isEmpty { GeometryReader { g in let m = max(80, g.size.height - 300); VStack(spacing: 0) { Rozhovor(p: p).frame(height: min(u.vyska, m)); Pole(o: o); Hranica(u: u, najviac: m); Citacka(c: c).frame(maxHeight: .infinity) }.coordinateSpace(.named("okno")) } }
            else if u.polozky.isEmpty || !u.vidno { Rozhovor(p: p).frame(maxHeight: .infinity); Pole(o: o); if !u.polozky.isEmpty { Divider(); Panel(u: u, h: u.hrac) } }
            else { GeometryReader { g in let m = max(80, g.size.height - 234); VStack(spacing: 0) { Rozhovor(p: p).frame(height: min(u.vyska, m)); Pole(o: o); Hranica(u: u, najviac: m); Panel(u: u, h: u.hrac).frame(maxHeight: .infinity) }.coordinateSpace(.named("okno")) } }
        }.frame(minWidth: 440, idealWidth: 720, minHeight: 480, idealHeight: 860)
    }
    func uloz(_ k: String, _ v: Any) { if !n.uloz(k, v) { s.sprava = T("Nastavenie sa nepodarilo uložiť.") } }
    var ovladanie: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Circle().fill(farba).frame(width: 12, height: 12); Text(nadpis).font(.headline); Spacer() }
            if !s.text.isEmpty { ScrollView { Text(s.text).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled) }.frame(height: 110) }
            if !s.sprava.isEmpty { Text(s.sprava).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            if !s.neiste.isEmpty { HStack(alignment: .top) { Text(T("Neposlané: {0}", s.neiste)).font(.callout).foregroundStyle(.orange).lineLimit(3); Spacer()
                if s.rezim != .zapisujem { let v = s.neiste; Button { if s.neiste == v { s.odosli() } } label: { Text(T("Poslať")) }.controlSize(.small) }
                if s.rezim == .pocuvam { Button(T("Zahodiť")) { s.zahod() }.controlSize(.small) } } }
            if s.rezim == .pocuvam || s.rezim == .zapisujem || s.rezim == .ucim || s.vRozhovore { VStack(alignment: .leading, spacing: 3) { Hlasitost(m: s.mik); if let z = s.zhoda { Text(T("{0}, zhoda {1}", s.sedi ? T("Podobný tvojmu hlasu") : (z < 0.4 ? T("Iný hlas") : T("Neistý hlas")), String(format: "%.2f", z))).font(.caption).foregroundStyle(s.sedi ? .green : .orange) } } }
            HStack {
                if s.rezim == .zapisujem { Button(T("Odoslať")) { s.odosli() }.keyboardShortcut(.return, modifiers: .command); Button(T("Zahodiť")) { s.zahod() } }
                if s.rezim == .ucim { Button(T("Zrušiť učenie")) { s.zahod() } }
                if s.rezim == .hovori { Button(T("Prerušiť")) { s.prerus() }.keyboardShortcut(".", modifiers: .command) }
                if s.vRozhovore { Button(T("Skončiť rozhovor")) { s.rozhovor() } }
                if s.rezim == .pocuvam { Button(T("Rozhovor")) { s.rozhovor() }; Button(T("Naučiť môj hlas")) { s.nauc() } }
                Spacer()
                Button(s.vypnuty ? T("Zapnúť") : T("Vypnúť")) { s.prepni() }.disabled(s.rezim == .pripravujem)
            }
            HStack {
                Toggle(T("Prísna kontrola hlasu"), isOn: Binding(get: { s.prisna }, set: { s.nastavPrisnu($0) })).toggleStyle(.checkbox).font(.callout).help(T("Zapnutá: vety s neistou zhodou čakajú na tvoje kliknutie"))
                Spacer()
                Button { c.vyber() } label: { Label(T("Otvoriť súbor"), systemImage: "doc.text") }.keyboardShortcut("o")
                Menu {
                    Picker(T("Pomocník"), selection: Binding(get: { n.pomocnik }, set: { uloz("pomocnik", $0) })) { Text("Claude").tag("claude"); Text("ChatGPT").tag("chatgpt") }
                    Picker(T("Jazyk okna"), selection: Binding(get: { n.jazyk }, set: { let r = n.rec; uloz("jazyk", $0); if Nastavenia.citaj()["rec"] == nil { uloz("rec", r) } })) { ForEach(Nastavenia.okna, id: \.self) { Text(n.nazov($0)).tag($0) } }
                    Picker(T("Jazyk reči"), selection: Binding(get: { n.rec }, set: { uloz("rec", $0) })) { ForEach(["sk", "en"] + Nastavenia.reci.filter { !["sk", "en"].contains($0) }.sorted { n.nazov($0).localizedCompare(n.nazov($1)) == .orderedAscending }, id: \.self) { Text(n.nazov($0)).tag($0) } }
                    Button(T("Slovo na začiatok a koniec…")) { u.slova = true }
                    if Jazyk.daj(n.rec).rec == nil { Text(T("Ostatné povely sú v tomto jazyku zatiaľ po anglicky.")) }
                    Toggle(T("V rozhovore iba s oslovením (Klaudia, Kai, Mayday)"), isOn: Binding(get: { n.oslovenie }, set: { uloz("oslovenie", $0) }))
                    Toggle(T("Skočiť do reči hlasom (iba so slúchadlami)"), isOn: Binding(get: { n.skok }, set: { uloz("skok", $0) }))
                    Picker(T("Mazať texty rozhovorov"), selection: Binding(get: { n.dni }, set: { uloz("mazat_dni", $0) })) { Text(T("Nikdy")).tag(0); ForEach([7, 30, 90], id: \.self) { Text(T("Po {0} dňoch", $0)).tag($0) } }
                    Text(T("Mažú sa iba texty, ktoré vzniknú po zapnutí.")); if KOREN == MODUL.appendingPathComponent("data") { Text(T("Maže to aj texty, ktoré si Claude ešte neprevzal.")) }
                } label: { Label(T("Nastavenia"), systemImage: "gearshape") }.fixedSize().sheet(isPresented: $u.slova) { Slova(n: n) }
            }
        }.padding(16)
    }
}

final class Zastupca: NSObject, NSApplicationDelegate {
    var naKonci: (() -> Void)?
    func applicationWillTerminate(_ n: Notification) { naKonci?() }
    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }     // zavreté okno = nepočúva
}

#if !SKUSKA
@main struct Mayday: App {
    @NSApplicationDelegateAdaptor(Zastupca.self) var zastupca
    @StateObject private var s = Stav()
    init() { if CommandLine.arguments.contains("--priprav-kluc") { do { print(try Podpis.priprav()); exit(0) } catch { FileHandle.standardError.write(Data("\(error)\n".utf8)); exit(1) } } }
    var body: some Scene {
        Window("KAI Mayday", id: "okno") { Okno(s: s).onAppear { zastupca.naKonci = { MainActor.assumeIsolated { s.vypni(); Hrac.uvolni(); Citac.uvolni() } }; if s.rezim == .vypnute { s.zapni() } } }
            .windowResizability(.contentMinSize).defaultSize(width: 720, height: 860)
    }
}
#endif
