import AVFoundation
import Speech
import SwiftUI

@main struct KaiMayday: App {
    @State private var d = Diktat()
    @Environment(\.scenePhase) private var faza
    var body: some Scene {
        WindowGroup { Okno(d: d).preferredColorScheme(.dark)
            .onOpenURL { guard $0.scheme == "kaimayday" else { return }; switch $0.host() { case "diktuj": d.zacni(); case "odoslane": d.odoslane(true); case "neodoslane": d.odoslane(false); case "licencia": d.lic.vloz($0.fragment() ?? ""); d.licOkno = true; default: break } }
            .onChange(of: Ziadost.o.diktuj, initial: true) { _, n in if n { Ziadost.o.diktuj = false; d.zacni() } } }
        .onChange(of: faza) { _, n in if n == .background { d.skonci() } else if n == .active { d.lic.obnov() } }      // na pozadí sa nepočúva
    }
}

/// Mayday, hovor, koniec. Reč prepisuje iba iPhone, zvuk z neho nikdy neodchádza.
@MainActor @Observable final class Diktat: NSObject {
    var text = ""; var stav = "Ťukni na Mayday a hovor"; var uroven = 0.0; var pocuva = false; var licOkno = false      // po jednej: @Observable viac premenných v jednom var neprijme
    let lic = Licencovanie()
    var en = UserDefaults.standard.bool(forKey: "en") { didSet { UserDefaults.standard.set(en, forKey: "en"); if pocuva { skonci() } } }
    var gpt = UserDefaults.standard.bool(forKey: "gpt") { didSet { UserDefaults.standard.set(gpt, forKey: "gpt") } }
    /// po slove „koniec“ spustí skratku Mayday, ktorá si text vypýta
    var posielat = UserDefaults.standard.object(forKey: "posielat") as? Bool ?? true { didSet { UserDefaults.standard.set(posielat, forKey: "posielat") } }
    var meno: String { gpt ? "ChatGPT" : "Claude" }
    private let motor = AVAudioEngine()
    @ObservationIgnored private var ziadost: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var uloha: SFSpeechRecognitionTask?
    @ObservationIgnored private var rozpoznavac: SFSpeechRecognizer?
    @ObservationIgnored private var hotove = ""
    @ObservationIgnored private var posledny = ""
    @ObservationIgnored private var zmena = Date.now
    @ObservationIgnored private var odovzdane = ""
    @ObservationIgnored private var beh = 0
    @ObservationIgnored private var chystaSa = false
    #if DEBUG
    override init() {
        super.init()
        for l in ["sk-SK", "cs-CZ", "en-US"] { let r = SFSpeechRecognizer(locale: Locale(identifier: l)); zapis("\(l): je \(r != nil), dostupny \(r?.isAvailable ?? false), v telefone \(r?.supportsOnDeviceRecognition ?? false)") }
        zapis("povolenie reci \(SFSpeechRecognizer.authorizationStatus().rawValue), mikrofon \(AVAudioApplication.shared.recordPermission.rawValue), demo \(lic.veta), kod \(lic.kod.isEmpty ? "chyba" : "je")")
        if #available(iOS 26, *) { Task { let a = await DictationTranscriber.supportedLocales.map(\.identifier).filter { $0.hasPrefix("sk") || $0.hasPrefix("en_US") }, b = await DictationTranscriber.installedLocales.map(\.identifier); zapis("novy prepis: podporuje \(a), nainstalovane \(b)") } }
    }
    #endif
    func zacni() {
        defer { zapis("zacni: \(stav)") }
        guard !pocuva, !chystaSa else { return }; Hovor.o.ticho(); Odpoved.o.text = ""
        guard lic.obnov().smie else { stav = lic.veta; licOkno = true; Ziadost.o.hotovo(nil); return }      // iba začiatok: rozpísaný diktát sa vždy dokončí a text ostáva
        chystaSa = true
        Task {
            defer { chystaSa = false; if !pocuva { Ziadost.o.hotovo(nil) } }
            guard await AVAudioApplication.requestRecordPermission() else { stav = "Bez mikrofónu sa dá iba písať. Povolíš ho v Nastaveniach."; return }
            guard await withCheckedContinuation({ k in SFSpeechRecognizer.requestAuthorization { @Sendable s in k.resume(returning: s == .authorized) } }) else { stav = "Rozpoznanie reči nie je povolené. Povolíš ho v Nastaveniach."; return }
            guard let r = SFSpeechRecognizer(locale: Locale(identifier: en ? "en-US" : "sk-SK")), r.isAvailable else { stav = "Tento jazyk iPhone práve neprepíše. Diktuj z klávesnice."; return }
            guard r.supportsOnDeviceRecognition else { zapis("jazyk nie je v telefone"); stav = "iPhone tento jazyk ešte nemá stiahnutý. V Nastaveniach → Všeobecné → Klávesnica zapni Diktovanie, pridaj klávesnicu s týmto jazykom a chvíľu počkaj na Wi-Fi."; return }
            do { if Ziadost.o.caka { text = "" }; try spusti(r); if Ziadost.o.caka { strazTicho() } } catch { ukonci(); zapis("mikrofon: \(error)"); stav = "Mikrofón sa nespustil: \(error.localizedDescription)" }
        }
    }
    /// Iba pri diktáte zo Skratky. Hlavný koniec je slovo „koniec“, odmlka je poistka.
    private func strazTicho() {
        zmena = .now
        Task { while pocuva, Ziadost.o.caka { try? await Task.sleep(for: .milliseconds(250)); if Date.now.timeIntervalSince(zmena) > (text.isEmpty ? 8 : 6) { skonci() } } }
    }
    private func spusti(_ r: SFSpeechRecognizer) throws {
        let a = AVAudioSession.sharedInstance(); try a.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]); try a.setActive(true, options: .notifyOthersOnDeactivation)
        let z = SFSpeechAudioBufferRecognitionRequest(); z.shouldReportPartialResults = true; z.requiresOnDeviceRecognition = true; z.addsPunctuation = true; z.contextualStrings = ["Mayday", en ? "over and out" : "koniec"]
        rozpoznavac = r; ziadost = z; hotove = text.trimmingCharacters(in: .whitespacesAndNewlines); beh += 1; let b = beh
        let v = motor.inputNode; v.removeTap(onBus: 0); Self.odber(v, z) { [weak self] u in Task { @MainActor in self?.uroven = u } }
        motor.prepare(); try motor.start(); pocuva = true; zapis("mikrofon bezi, \(v.outputFormat(forBus: 0))"); stav = en ? "Počúvam. Na konci povedz „over and out“." : "Počúvam. Na konci povedz „koniec“."
        uloha = r.recognitionTask(with: z) { @Sendable [weak self] v, e in let t = v?.bestTranscription.formattedString, hotovo = v?.isFinal ?? false, chyba = (e as NSError?).map { "\($0.domain) \($0.code): \($0.localizedDescription)" }; zapis("prepis: znakov \(t?.count ?? 0), hotovo \(hotovo), chyba \(chyba ?? "nie")"); Task { @MainActor in self?.prislo(t, hotovo, chyba, b) } }
    }
    nonisolated private static func odber(_ v: AVAudioInputNode, _ z: SFSpeechAudioBufferRecognitionRequest, _ u: @escaping @Sendable (Double) -> Void) {
        nonisolated(unsafe) let z = z
        v.installTap(onBus: 0, bufferSize: 1024, format: v.outputFormat(forBus: 0)) { b, _ in z.append(b); guard let d = b.floatChannelData?[0], b.frameLength > 0 else { return }; var s: Float = 0; for i in 0..<Int(b.frameLength) { s += d[i] * d[i] }; u(Double(min(1, max(0, (20 * log10(sqrt(s / Float(b.frameLength)) + 1e-6) + 55) / 45)))) }
    }
    private func prislo(_ t: String?, _ hotovo: Bool, _ chyba: String?, _ b: Int) {
        guard b == beh, pocuva else { return }
        if let t, !t.isEmpty { let stare = text; defer { if text != stare { zmena = .now } }; text = (hotove + " " + (hotove.isEmpty ? Slova.poMayday(t) : t)).trimmingCharacters(in: .whitespaces); if Slova.predKoncom(t, en: en) != nil {
                if hotovo || chyba != nil { return skonci(slovom: true) }
                posledny = t; Task { try? await Task.sleep(for: .milliseconds(1100)); if b == beh, pocuva, posledny == t { skonci(slovom: true) } }; return      // „na koniec týždňa“: či veta pokračuje
            }; posledny = t }
        if hotovo || chyba != nil { let malo = text.trimmingCharacters(in: .whitespacesAndNewlines) != hotove; ukonci(); if malo { do { if let r = rozpoznavac { try spusti(r) } } catch { stav = "Mikrofón sa zastavil, ťukni znova." } } else { stav = !text.isEmpty ? "Skontroluj text a pošli ho" : chyba.map { $0.hasSuffix("No speech detected") || $0.contains(" 1110:") ? "Nič som nepočul, ťukni znova." : "iPhone reč neprepísal. \($0)" } ?? "Nič som nepočul, ťukni znova."; Ziadost.o.hotovo(text) } }      // po odmlke sa úsek uzavrie a počúva sa ďalej
    }
    func skonci(slovom: Bool = false) { guard pocuva else { return }; let zoSkratky = Ziadost.o.caka; ukonci(); text = Slova.predKoncom(text, en: en) ?? text; stav = text.isEmpty ? "Ťukni na Mayday a hovor" : "Skontroluj text a pošli ho"; Ziadost.o.hotovo(text)
        if slovom, !zoSkratky, posielat, !text.isEmpty { if gpt { return posli() }; Ziadost.o.odovzdaj.daj(text); odovzdane = text; stav = "Posielam do \(meno)…"; UIApplication.shared.open(Odovzdaj.adresa) { ok in if !ok { Task { @MainActor in self.odoslane(false) } } } }
    }
    func odoslane(_ ok: Bool) {
        _ = Ziadost.o.odovzdaj.vezmi(); guard !pocuva else { return }
        if ok { if text == odovzdane { text = "" }; stav = "Odoslané. Ťukni na Mayday a hovor" } else { stav = "Neodoslalo sa. Skontroluj, či máš skratku s názvom „\(Odovzdaj.meno)“. Text ostal tu." }
    }
    private func ukonci() { beh += 1; pocuva = false; uroven = 0; motor.stop(); motor.inputNode.removeTap(onBus: 0); ziadost?.endAudio(); uloha?.cancel(); ziadost = nil; uloha = nil; do { try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } catch { zapis("zvuk po diktate: \(error)") } }
    /// iPhone nedovolí vložiť text priamo do cudzej aplikácie: skopíruje sa a otvorí sa zvolená. Text sa nedáva do adresy.
    func posli() {
        skonci(); guard !text.isEmpty, let u = URL(string: gpt ? "https://chatgpt.com/" : "https://claude.ai/new") else { return }
        UIPasteboard.general.string = text; stav = "Skopírované. V \(meno) podrž prst a daj Vložiť."; UIApplication.shared.open(u)
    }
    func citaj() {
        skonci(); guard !text.isEmpty else { return }; Task { if !(await Hovor.o.povedz(text, en: en)) { stav = "iPhone nemá hlas pre tento jazyk." } }
    }
}

/// Výpis pri skúške cez kábel, bez textu diktátu. V bežnej verzii nič nerobí.
nonisolated func zapis(_ t: @autoclosure () -> String) {
    #if DEBUG
    print("MAYDAY \(t())"); fflush(stdout)
    #endif
}

struct Okno: View {
    @Bindable var d: Diktat
    private let odp = Odpoved.o
    @State private var navod = false
    @FocusState private var pise: Bool
    let zlta = Color(red: 1, green: 0.77, blue: 0.2)
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack { Text("KAI Mayday").font(.title2.bold()); Spacer(); Picker("Reč", selection: $d.en) { Text("Slovenčina").tag(false); Text("English").tag(true) }.tint(zlta) }
            Picker("Pomocník", selection: $d.gpt) { Text("Claude").tag(false); Text("ChatGPT").tag(true) }.pickerStyle(.segmented)
            Text(d.stav).font(.headline); ProgressView(value: d.uroven).tint(zlta)
            if odp.text.isEmpty {
                TextField("Tu bude tvoj text. Dá sa aj opraviť.", text: $d.text, axis: .vertical).focused($pise).font(.title3).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(16).background(Color(white: 0.11), in: .rect(cornerRadius: 18)).onTapGesture { pise = true }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack { Text("Odpoveď").font(.headline).foregroundStyle(zlta); Spacer(); Button { Hovor.o.ticho(); odp.text = "" } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }.accessibilityLabel("Zavrieť odpoveď") }
                    ScrollView { Text(odp.text).font(.title3).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color(white: 0.11), in: .rect(cornerRadius: 18))
            }
            Button { pise = false; d.pocuva ? d.skonci() : d.zacni() } label: { Text(d.pocuva ? "Koniec" : "Mayday").font(.title.bold()).frame(maxWidth: .infinity, minHeight: 64) }.buttonStyle(.borderedProminent).tint(zlta).foregroundStyle(.black).buttonBorderShape(.roundedRectangle(radius: 24))
            Button { d.posli() } label: { Text("Poslať do \(d.meno)").frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(.bordered).disabled(d.text.isEmpty)
            HStack { ShareLink(item: d.text) { Label("Iná aplikácia", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 36) }; Button { UIPasteboard.general.string = d.text; d.stav = "Skopírované" } label: { Label("Kopírovať", systemImage: "doc.on.doc").frame(maxWidth: .infinity, minHeight: 36) } }.disabled(d.text.isEmpty).buttonStyle(.bordered)
            HStack { Button { d.citaj() } label: { Label("Prečítať", systemImage: "speaker.wave.2").frame(maxWidth: .infinity, minHeight: 36) }; Button(role: .destructive) { d.skonci(); d.text = "" } label: { Label("Vymazať", systemImage: "trash").frame(maxWidth: .infinity, minHeight: 36) } }.disabled(d.text.isEmpty).buttonStyle(.bordered)
            Toggle("Po slove „\(d.en ? "over and out" : "koniec")“ hneď \(d.gpt ? "skopírovať a otvoriť ChatGPT" : "poslať")", isOn: $d.posielat).font(.footnote).tint(zlta)
            if !d.gpt { Button { navod = true } label: { Label("Ako nastaviť skratku pre Claude", systemImage: "questionmark.circle").font(.footnote).frame(minHeight: 32) } }
            if d.pocuva { Text("Reč sa prepisuje iba v iPhone.").font(.footnote).foregroundStyle(.secondary) }
            Button { d.skonci(); d.licOkno = true } label: { Text(d.lic.veta).font(.footnote).multilineTextAlignment(.leading).foregroundStyle(d.lic.s.upozorni ? .orange : .secondary).frame(minHeight: 32) }
        }.padding(20).tint(.white).background(Color(red: 0.03, green: 0.04, blue: 0.06))
        .sheet(isPresented: $navod) { SkratkaNavod() }
        .sheet(isPresented: $d.licOkno) { LicenciaOkno(l: d.lic) }
    }
}
