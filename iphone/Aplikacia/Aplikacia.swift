import AVFoundation
import Speech
import SwiftUI

@main struct KaiMayday: App {
    @State private var d = Diktat()
    @Environment(\.scenePhase) private var faza
    var body: some Scene {
        WindowGroup { Okno(d: d).preferredColorScheme(.dark)
            .onOpenURL { if $0.scheme == "kaimayday", $0.host() == "diktuj" { d.zacni() } }
            .onChange(of: Ziadost.o.diktuj, initial: true) { _, n in if n { Ziadost.o.diktuj = false; d.zacni() } } }
        .onChange(of: faza) { _, n in if n == .background { d.skonci() } }      // na pozadí sa nepočúva
    }
}

/// Mayday, hovor, koniec. Reč prepisuje iPhone; ak jazyk nevie sám, zvuk ide Applu iba so súhlasom.
@MainActor @Observable final class Diktat: NSObject {
    var text = "", stav = "Ťukni na Mayday a hovor", uroven = 0.0, pocuva = false, pytaSa = false, vTelefone = true
    var en = UserDefaults.standard.bool(forKey: "en") { didSet { UserDefaults.standard.set(en, forKey: "en"); if pocuva { skonci() } } }
    var gpt = UserDefaults.standard.bool(forKey: "gpt") { didSet { UserDefaults.standard.set(gpt, forKey: "gpt") } }
    var meno: String { gpt ? "ChatGPT" : "Claude" }
    private let motor = AVAudioEngine(), ust = AVSpeechSynthesizer(); private var ziadost: SFSpeechAudioBufferRecognitionRequest?, uloha: SFSpeechRecognitionTask?, hotove = "", beh = 0
    func zacni() {
        guard !pocuva else { return }; ust.stopSpeaking(at: .immediate)
        Task {
            guard await AVAudioApplication.requestRecordPermission() else { stav = "Bez mikrofónu sa dá iba písať. Povolíš ho v Nastaveniach."; return }
            guard await withCheckedContinuation({ k in SFSpeechRecognizer.requestAuthorization { @Sendable s in k.resume(returning: s == .authorized) } }) else { stav = "Rozpoznanie reči nie je povolené. Povolíš ho v Nastaveniach."; return }
            guard let r = SFSpeechRecognizer(locale: Locale(identifier: en ? "en-US" : "sk-SK")), r.isAvailable else { stav = "Tento jazyk iPhone práve neprepíše. Diktuj z klávesnice."; return }
            if !r.supportsOnDeviceRecognition, !UserDefaults.standard.bool(forKey: "apple") { pytaSa = true; return }
            do { try spusti(r) } catch { ukonci(); stav = "Mikrofón sa nespustil: \(error.localizedDescription)" }
        }
    }
    func suhlas() { UserDefaults.standard.set(true, forKey: "apple"); zacni() }
    private func spusti(_ r: SFSpeechRecognizer) throws {
        let a = AVAudioSession.sharedInstance(); try a.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]); try a.setActive(true, options: .notifyOthersOnDeactivation)
        let z = SFSpeechAudioBufferRecognitionRequest(); z.shouldReportPartialResults = true; z.requiresOnDeviceRecognition = r.supportsOnDeviceRecognition; z.addsPunctuation = true; z.contextualStrings = ["Mayday", en ? "over and out" : "koniec"]
        ziadost = z; vTelefone = r.supportsOnDeviceRecognition; hotove = text.trimmingCharacters(in: .whitespacesAndNewlines); beh += 1; let b = beh
        let v = motor.inputNode; v.removeTap(onBus: 0); Self.odber(v, z) { [weak self] u in Task { @MainActor in self?.uroven = u } }
        motor.prepare(); try motor.start(); pocuva = true; stav = en ? "Počúvam. Na konci povedz „over and out“." : "Počúvam. Na konci povedz „koniec“."
        uloha = r.recognitionTask(with: z) { @Sendable [weak self] v, e in let t = v?.bestTranscription.formattedString, hotovo = v?.isFinal ?? false, chyba = e != nil; Task { @MainActor in self?.prislo(t, hotovo, chyba, b, r) } }
    }
    nonisolated private static func odber(_ v: AVAudioInputNode, _ z: SFSpeechAudioBufferRecognitionRequest, _ u: @escaping @Sendable (Double) -> Void) {
        nonisolated(unsafe) let z = z
        v.installTap(onBus: 0, bufferSize: 1024, format: v.outputFormat(forBus: 0)) { b, _ in z.append(b); guard let d = b.floatChannelData?[0], b.frameLength > 0 else { return }; var s: Float = 0; for i in 0..<Int(b.frameLength) { s += d[i] * d[i] }; u(Double(min(1, max(0, (20 * log10(sqrt(s / Float(b.frameLength)) + 1e-6) + 55) / 45)))) }
    }
    private func prislo(_ t: String?, _ hotovo: Bool, _ chyba: Bool, _ b: Int, _ r: SFSpeechRecognizer) {
        guard b == beh, pocuva else { return }
        if let t, !t.isEmpty { text = (hotove + " " + (hotove.isEmpty ? Slova.poMayday(t) : t)).trimmingCharacters(in: .whitespaces); if Slova.predKoncom(t, en: en) != nil { return skonci() } }
        if hotovo || chyba { let malo = text.trimmingCharacters(in: .whitespacesAndNewlines) != hotove; ukonci(); if malo { do { try spusti(r) } catch { stav = "Mikrofón sa zastavil, ťukni znova." } } else { stav = text.isEmpty ? "Nič som nepočul, ťukni znova." : "Skontroluj text a pošli ho" } }      // po odmlke sa úsek uzavrie a počúva sa ďalej
    }
    func skonci() { guard pocuva else { return }; ukonci(); text = Slova.predKoncom(text, en: en) ?? text; stav = text.isEmpty ? "Ťukni na Mayday a hovor" : "Skontroluj text a pošli ho" }
    private func ukonci() { beh += 1; pocuva = false; uroven = 0; motor.stop(); motor.inputNode.removeTap(onBus: 0); ziadost?.endAudio(); uloha?.cancel(); ziadost = nil; uloha = nil; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    /// iPhone nedovolí vložiť text priamo do cudzej aplikácie: skopíruje sa a otvorí sa zvolená. Text sa nedáva do adresy.
    func posli() {
        skonci(); guard !text.isEmpty, let u = URL(string: gpt ? "https://chatgpt.com/" : "https://claude.ai/new") else { return }
        UIPasteboard.general.string = text; stav = "Skopírované. V \(meno) podrž prst a daj Vložiť."; UIApplication.shared.open(u)
    }
    func citaj() {
        skonci(); guard !text.isEmpty else { return }; guard let h = AVSpeechSynthesisVoice(language: en ? "en-US" : "sk-SK") else { stav = "iPhone nemá hlas pre tento jazyk."; return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers); let u = AVSpeechUtterance(string: text); u.voice = h; ust.speak(u)
    }
}

struct Okno: View {
    @Bindable var d: Diktat
    @FocusState private var pise: Bool
    let zlta = Color(red: 1, green: 0.77, blue: 0.2)
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack { Text("KAI Mayday").font(.title2.bold()); Spacer(); Picker("Reč", selection: $d.en) { Text("Slovenčina").tag(false); Text("English").tag(true) }.tint(zlta) }
            Picker("Pomocník", selection: $d.gpt) { Text("Claude").tag(false); Text("ChatGPT").tag(true) }.pickerStyle(.segmented)
            Text(d.stav).font(.headline); ProgressView(value: d.uroven).tint(zlta)
            TextField("Tu bude tvoj text. Dá sa aj opraviť.", text: $d.text, axis: .vertical).focused($pise).font(.title3).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(16).background(Color(white: 0.11), in: .rect(cornerRadius: 18)).onTapGesture { pise = true }
            Button { pise = false; d.pocuva ? d.skonci() : d.zacni() } label: { Text(d.pocuva ? "Koniec" : "Mayday").font(.title.bold()).frame(maxWidth: .infinity, minHeight: 64) }.buttonStyle(.borderedProminent).tint(zlta).foregroundStyle(.black).buttonBorderShape(.roundedRectangle(radius: 24))
            Button { d.posli() } label: { Text("Poslať do \(d.meno)").frame(maxWidth: .infinity, minHeight: 40) }.buttonStyle(.bordered).disabled(d.text.isEmpty)
            HStack { ShareLink(item: d.text) { Label("Iná aplikácia", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 36) }; Button { UIPasteboard.general.string = d.text; d.stav = "Skopírované" } label: { Label("Kopírovať", systemImage: "doc.on.doc").frame(maxWidth: .infinity, minHeight: 36) } }.disabled(d.text.isEmpty).buttonStyle(.bordered)
            HStack { Button { d.citaj() } label: { Label("Prečítať", systemImage: "speaker.wave.2").frame(maxWidth: .infinity, minHeight: 36) }; Button(role: .destructive) { d.skonci(); d.text = "" } label: { Label("Vymazať", systemImage: "trash").frame(maxWidth: .infinity, minHeight: 36) } }.disabled(d.text.isEmpty).buttonStyle(.bordered)
            if d.pocuva { Text(d.vTelefone ? "Reč sa prepisuje iba v iPhone." : "Reč prepisuje Apple, zvuk odchádza na jeho server.").font(.footnote).foregroundStyle(.secondary) }
        }.padding(20).tint(.white).background(Color(red: 0.03, green: 0.04, blue: 0.06))
        .alert("Tento jazyk iPhone neprepíše sám", isPresented: $d.pytaSa) { Button("Nie", role: .cancel) {}; Button("Súhlasím") { d.suhlas() } } message: { Text("Prepis môže urobiť Apple. Zvuk pritom odíde na jeho server. Súhlasíš?") }
    }
}
