import AppKit
import AVFoundation
import NaturalLanguage
import PDFKit
import SwiftUI

/// Textové súbory v okne: txt, md, csv, kód a pdf. Súbor sa iba číta, nikdy sa nemení ani nemaže.
struct Dokument: Identifiable, Equatable { let u: URL; var id: String { u.path }; var nazov: String { u.lastPathComponent } }

enum Citanie {
    static let kod: Set<String> = ["py", "swift", "js", "ts", "tsx", "jsx", "json", "jsonl", "html", "htm", "css", "sh", "zsh", "bash", "ps1", "cmd", "bat", "c", "h", "cpp", "hpp", "m", "java", "kt", "go", "rs", "rb", "php", "sql", "xml", "yml", "yaml", "toml", "ini", "cfg", "conf", "plist", "log", "r", "lua", "pl", "tex", "svg"]
    static let text: Set<String> = ["txt", "md", "markdown", "csv", "tsv", "pdf", "srt", "vtt"]
    static func vie(_ c: String) -> Bool { let p = (c as NSString).pathExtension.lowercased(); return kod.contains(p) || text.contains(p) }
    static let najviac = 3_000_000
    /// UTF-8, UTF-16 so značkou, inak Windows-1250; binárny súbor = nil
    static func nacitaj(_ u: URL) -> (t: String, skratene: Bool)? {
        guard let f = try? FileHandle(forReadingFrom: u), var d = try? f.read(upToCount: najviac + 1) else { return nil }; try? f.close()
        let dlhy = d.count > najviac; if dlhy { d = d.prefix(najviac) }
        if d.starts(with: [0xFF, 0xFE]) || d.starts(with: [0xFE, 0xFF]) { return String(data: d, encoding: .utf16).map { ($0, dlhy) } }
        guard !d.prefix(8000).contains(0) else { return nil }
        if dlhy { for k in 0..<4 { if let s = String(data: d.dropLast(k), encoding: .utf8) { return (s, true) } } }
        return (String(data: d, encoding: .utf8) ?? String(data: d, encoding: .windowsCP1250)).map { ($0.hasPrefix("\u{FEFF}") ? String($0.dropFirst()) : $0, dlhy) }
    }
    static func csv(_ t: String) -> [[String]] {
        let prvy = t.prefix { !$0.isNewline }, o: Character = [";", "\t", ","].max { a, b in prvy.filter { $0 == a }.count < prvy.filter { $0 == b }.count }!
        var R: [[String]] = [], r: [String] = [], b = "", uv = false, i = t.startIndex
        while i < t.endIndex { let c = t[i]; let n = t.index(after: i)
            if uv { if c == "\"" { if n < t.endIndex, t[n] == "\"" { b.append("\""); i = t.index(after: n); continue }; uv = false } else { b.append(c) } }
            else if c == "\"", b.isEmpty { uv = true } else if c == o { r.append(b); b = "" } else if c.isNewline { r.append(b); R.append(r); r = []; b = "" } else { b.append(c) }
            i = n }
        if !b.isEmpty || !r.isEmpty { r.append(b); R.append(r) }; return R
    }
    static func pismo(_ v: Double, _ hr: NSFont.Weight = .regular, kod: Bool = false) -> NSFont { kod ? .monospacedSystemFont(ofSize: v * 0.92, weight: hr) : .systemFont(ofSize: v, weight: hr) }
    static func odsek(_ v: Double, _ pred: Double = 0, odsad: Double = 0) -> NSParagraphStyle { let p = NSMutableParagraphStyle(); p.lineSpacing = v * 0.28; p.paragraphSpacingBefore = pred; p.headIndent = odsad; return p }
    static func riadok(_ t: String, _ v: Double, _ hr: NSFont.Weight = .regular) -> NSMutableAttributedString {
        let m = NSMutableAttributedString(); guard let a = try? AttributedString(markdown: t, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) else { return NSMutableAttributedString(string: t, attributes: [.font: pismo(v, hr), .foregroundColor: NSColor.labelColor]) }
        for r in a.runs { let d = r.inlinePresentationIntent ?? []; var f = pismo(v, d.contains(.stronglyEmphasized) ? .bold : hr, kod: d.contains(.code)); if d.contains(.emphasized) { f = NSFontManager.shared.convert(f, toHaveTrait: .italicFontMask) }
            var x: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: NSColor.labelColor]; if let l = r.link, l.scheme == "https" { x[.link] = l }; m.append(NSAttributedString(string: String(a[r.range].characters), attributes: x)) }
        return m
    }
    /// text pripravený na obrazovku
    static func vykresli(_ t: String, _ pr: String, _ v: Double) -> NSAttributedString {
        let m = NSMutableAttributedString()
        func pridaj(_ s: NSMutableAttributedString, _ p: NSParagraphStyle) { s.append(NSAttributedString(string: "\n", attributes: [.font: pismo(v)])); s.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: s.length)); m.append(s) }
        switch pr {
        case "md", "markdown":
            var blok = false
            for l in t.components(separatedBy: .newlines) { let o = l.trimmingCharacters(in: .whitespaces)
                if o.hasPrefix("```") || o.hasPrefix("~~~") { blok.toggle(); continue }
                if blok || o.hasPrefix("|") { pridaj(NSMutableAttributedString(string: l, attributes: [.font: pismo(v, kod: true), .foregroundColor: NSColor.labelColor]), odsek(v * 0.6)); continue }
                let n = o.prefix { $0 == "#" }.count
                if (1...6).contains(n), o.dropFirst(n).first == " " { pridaj(riadok(String(o.dropFirst(n + 1)), v * [1.7, 1.4, 1.2, 1.1, 1, 1][n - 1], .bold), odsek(v, v * 0.7)); continue }
                if ["---", "***", "___"].contains(o) { pridaj(NSMutableAttributedString(string: "———", attributes: [.font: pismo(v), .foregroundColor: NSColor.tertiaryLabelColor]), odsek(v)); continue }
                if let c = o.first, "-*+".contains(c), o.dropFirst().first == " " { let z = Double(l.prefix { $0 == " " }.count) * v * 0.4; let s = NSMutableAttributedString(string: "•  ", attributes: [.font: pismo(v), .foregroundColor: NSColor.labelColor]); s.append(riadok(String(o.dropFirst(2)), v)); let p = NSMutableParagraphStyle(); p.lineSpacing = v * 0.28; p.firstLineHeadIndent = z; p.headIndent = z + v; pridaj(s, p); continue }
                pridaj(riadok(o.hasPrefix("> ") ? "„ " + o.dropFirst(2) : l, v), odsek(v)) }
        case "csv", "tsv":
            let R = csv(t).prefix(5000), n = R.map(\.count).max() ?? 0, s = (0..<n).map { k in min(40, R.prefix(500).map { $0.count > k ? $0[k].count : 0 }.max() ?? 0) }
            for (i, r) in R.enumerated() { let l = r.enumerated().map { k, b in let b = b.replacingOccurrences(of: "\n", with: " "); let x = b.count > 40 ? b.prefix(39) + "…" : b; return k == r.count - 1 ? String(x) : x.padding(toLength: s[k], withPad: " ", startingAt: 0) }.joined(separator: "  │  ")
                pridaj(NSMutableAttributedString(string: l, attributes: [.font: pismo(v, i == 0 ? .bold : .regular, kod: true), .foregroundColor: NSColor.labelColor]), odsek(v * 0.6)) }
        default: m.append(NSAttributedString(string: t, attributes: [.font: pismo(v, kod: kod.contains(pr)), .foregroundColor: NSColor.labelColor, .paragraphStyle: odsek(v)]))
        }
        return m
    }
    /// časti na čítanie nahlas, celé vety do 300 znakov
    static func casti(_ t: String) -> [String] {
        let t = [("[ \\t]*\\n[ \\t]*\\n\\s*", "\u{2029}"), ("[ \\t]*\\n[ \\t]*", " "), ("[│•—]+", " ")].reduce(t) { $0.replacingOccurrences(of: $1.0, with: $1.1, options: .regularExpression) }; var C: [String] = [], b = ""
        t.enumerateSubstrings(in: t.startIndex..., options: .bySentences) { s, _, _, _ in
            for var v in [(s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)] where v.contains(where: { $0.isLetter || $0.isNumber }) {
                while v.count > 300 { let k = v.prefix(300).lastIndex(of: " ") ?? v.index(v.startIndex, offsetBy: 300); if !b.isEmpty { C.append(b); b = "" }; C.append(String(v[..<k])); v = v[k...].trimmingCharacters(in: .whitespaces) }
                if b.count + v.count > 300 { C.append(b); b = "" }; b += (b.isEmpty ? "" : " ") + v } }
        if !b.isEmpty { C.append(b) }; return C
    }
    static func jazyk(_ t: String) -> String { let r = NLLanguageRecognizer(); r.processString(String(t.prefix(1500))); return r.dominantLanguage?.rawValue ?? "" }
}

@MainActor final class Citac: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var subory: [Dokument] = []
    @Published var vybrany: String?
    @Published var hladaj = ""
    @Published var najdi = 0
    @Published var nalez = ""
    @Published var cast: (i: Int, n: Int)?
    @Published var chyba = ""
    @Published var velkost = UserDefaults.standard.object(forKey: "pismo") as? Double ?? 16 { didSet { UserDefaults.standard.set(velkost, forKey: "pismo") } }
    /// vráti označený text, inak celý; nastaví ho práve zobrazený súbor
    var obsah: (() -> String)?
    weak var hrac: Hrac?
    private var uloha: Task<Void, Never>?, proces: Process?, dohovoril: [ObjectIdentifier: CheckedContinuation<Void, Never>] = [:]; private let ust = AVSpeechSynthesizer()
    override init() { super.init(); ust.delegate = self }
    #if SKUSKA
    nonisolated static let znacka = FileManager.default.temporaryDirectory.appendingPathComponent("mayday_citanie.lock")
    #else
    nonisolated static let znacka = MODUL.appendingPathComponent("citanie.lock")
    #endif
    /// podľa tejto značky jadro vie, kedy „prečítaj to“, „zavri súbor“ a „stop“ patria oknu a nie Claudovi
    private func oznam() { if subory.isEmpty { Self.uvolni() } else { try? "\(getpid()) \(cast == nil ? "otvorene" : "cita")\n".write(to: Self.znacka, atomically: true, encoding: .utf8) } }
    nonisolated static func uvolni() { try? FileManager.default.removeItem(at: znacka) }
    var teraz: Dokument? { subory.first { $0.id == vybrany } }
    func otvor(_ u: URL) {
        let u = u.standardizedFileURL; stop(); hladaj = ""; nalez = ""; chyba = ""; if !subory.contains(where: { $0.u == u }) { subory.append(Dokument(u: u)) }; vybrany = u.path; oznam() }
    func vyber() { let p = NSOpenPanel(); p.allowsMultipleSelection = true; p.message = T("Vyber textový súbor. Otvorí sa iba na čítanie."); if p.runModal() == .OK { p.urls.forEach(otvor) } }
    func prepni(_ d: Dokument) { guard d.id != vybrany else { return }; stop(); hladaj = ""; nalez = ""; chyba = ""; vybrany = d.id }
    func zavri() { guard let i = subory.firstIndex(where: { $0.id == vybrany }) else { return }; stop(); subory.remove(at: i); vybrany = subory.isEmpty ? nil : subory[min(i, subory.count - 1)].id; hladaj = ""; nalez = ""; chyba = ""; if subory.isEmpty { obsah = nil }; oznam() }
    func zavriVsetky() { stop(); subory = []; vybrany = nil; obsah = nil; oznam() }
    func povel(_ p: String) { switch p { case "zavri_subor": zavri(); case "zavri_vsetky": zavriVsetky(); case "precitaj": citaj(); case "stop": stop(); default: break } }

    func citaj() {
        stop(); let t = obsah?() ?? "", C = Citanie.casti(t); guard !C.isEmpty else { chyba = T("V tomto súbore nie je text na čítanie."); return }
        let j = { let x = Citanie.jazyk(t); return x.isEmpty ? Nastavenia.o.rec : x }(); chyba = ""; hrac?.zastav()
        uloha = Task { for (i, c) in C.enumerated() { guard !Task.isCancelled else { return }; cast = (i + 1, C.count); oznam()
                hrac?.cita = true; let dobre = await povedz(c, j); guard !Task.isCancelled else { return }; hrac?.cita = false; if dobre == nil { break }; if dobre == false { chyba = T("Čítanie sa nepodarilo."); break }
                if i + 1 < C.count { try? await Task.sleep(for: .seconds(1.8)) } }      // prestávka, v ktorej mikrofón počuje „stop“
            if !Task.isCancelled { cast = nil; oznam() } }
    }
    func stop() {
        guard cast != nil else { return }; uloha?.cancel(); uloha = nil; cast = nil; ust.stopSpeaking(at: .immediate)
        if let p = proces { proces = nil; if p.isRunning { p.terminate() }; Stav.umlc() }
        hrac?.cita = false; oznam()
    }
    /// nil = zastavil to „stop“ inde. Slovenčina hlasom KAI Voice Emotion, iné jazyky systémovým hlasom. Obsah súboru sa nezapisuje medzi odpovede.
    private func povedz(_ t: String, _ j: String) async -> Bool? {
        let c = KOREN.appendingPathComponent("odpoved/povedz_odpoved.py")
        if j == "sk", let py = Nastavenia.python, (try? String(contentsOf: c, encoding: .utf8))?.contains("--bez-zaznamu") == true {
            let p = Process(), v = Pipe(), o = Pipe(); p.executableURL = URL(fileURLWithPath: py); p.arguments = ["-B", c.path, "--pockaj", "--bez-zaznamu"]; p.standardInput = v; p.standardOutput = o; p.standardError = FileHandle.nullDevice
            return await withCheckedContinuation { k in p.terminationHandler = { p in let d = (try? JSONSerialization.jsonObject(with: o.fileHandleForReading.availableData)) as? [String: Any]; k.resume(returning: d?["zastavene"] as? Bool == true ? nil : p.terminationStatus == 0) }
                do { try p.run(); proces = p; try? v.fileHandleForWriting.write(contentsOf: Data(t.utf8)); try? v.fileHandleForWriting.close() } catch { p.terminationHandler = nil; k.resume(returning: false) } } }
        let H = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(j) && !$0.voiceTraits.contains(.isNoveltyVoice) }
        guard let h = H.max(by: { $0.quality.rawValue < $1.quality.rawValue }).flatMap({ n in AVSpeechSynthesisVoice(language: n.language).flatMap { $0.quality.rawValue >= n.quality.rawValue ? $0 : nil } ?? n }) else { chyba = T("Pre tento jazyk nemá Mac hlas."); return false }
        let u = AVSpeechUtterance(string: t); u.voice = h
        #if SKUSKA
        u.volume = 0
        #endif
        await withCheckedContinuation { k in dohovoril[ObjectIdentifier(u)] = k; ust.speak(u) }; return true
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { let i = ObjectIdentifier(u); Task { @MainActor in self.dohovoril.removeValue(forKey: i)?.resume() } }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { let i = ObjectIdentifier(u); Task { @MainActor in self.dohovoril.removeValue(forKey: i)?.resume() } }
}

struct Citacka: View {
    @ObservedObject var c: Citac
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if c.subory.count > 1 { ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(c.subory) { d in Button { c.prepni(d) } label: { Text(d.nazov).lineLimit(1) }.buttonStyle(.bordered).tint(d.id == c.vybrany ? .accentColor : nil) }; Button(T("Zavrieť všetky")) { c.zavriVsetky() } } } }
            HStack { Text(c.teraz?.nazov ?? "").font(.headline).lineLimit(1).truncationMode(.middle).help(c.teraz?.id ?? ""); Spacer()
                if let x = c.cast { Text(T("Čítam {0} z {1}", x.i, x.n)).font(.callout).monospacedDigit(); Button { c.stop() } label: { Label(T("Zastaviť"), systemImage: "stop.fill") } } else { Button { c.citaj() } label: { Label(T("Prečítať nahlas"), systemImage: "speaker.wave.2") }.help(T("Prečíta označený text, inak celý súbor")) }
                Button(T("Zavrieť")) { c.zavri() }.keyboardShortcut(.cancelAction) }
            HStack { TextField(T("Hľadať v texte"), text: $c.hladaj).textFieldStyle(.roundedBorder).frame(maxWidth: 260).onSubmit { c.najdi += 1 }.onChange(of: c.hladaj) { c.nalez = "" }; Button(T("Ďalej")) { c.najdi += 1 }.disabled(c.hladaj.isEmpty); Text(c.nalez).font(.callout).foregroundStyle(.secondary); Spacer()
                Button { c.velkost = max(10, c.velkost - 2) } label: { Image(systemName: "textformat.size.smaller") }.accessibilityLabel(T("Menšie písmo")).keyboardShortcut("-"); Button { c.velkost = min(40, c.velkost + 2) } label: { Image(systemName: "textformat.size.larger") }.accessibilityLabel(T("Väčšie písmo")).keyboardShortcut("+")
                Button { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(c.obsah?() ?? "", forType: .string); c.nalez = T("Skopírované") } label: { Label(T("Kopírovať"), systemImage: "doc.on.doc") }.help(T("Skopíruje označený text, inak celý súbor")) }
            if !c.chyba.isEmpty { Text(c.chyba).font(.callout).foregroundStyle(.orange) }
            if let d = c.teraz { Group { if d.u.pathExtension.lowercased() == "pdf" { Pdf(u: d.u, c: c, v: c.velkost, najdi: c.najdi) } else { Textik(u: d.u, c: c, v: c.velkost, najdi: c.najdi) } }.id(d.id).clipShape(RoundedRectangle(cornerRadius: 6)) }
        }.padding(16)
    }
}

struct Textik: NSViewRepresentable {
    let u: URL, c: Citac, v: Double, najdi: Int
    @MainActor final class K: NSObject, NSTextViewDelegate { var t = "", v = 0.0, najdi = 0
        func textView(_ w: NSTextView, clickedOnLink l: Any, at i: Int) -> Bool { if let u = l as? URL { otvorVonku(u) }; return true } }
    func makeCoordinator() -> K { K() }
    func makeNSView(context: Context) -> NSScrollView {
        let s = NSTextView.scrollableTextView(), w = s.documentView as! NSTextView; w.isEditable = false; w.isSelectable = true; w.isRichText = true; w.textContainerInset = NSSize(width: 14, height: 12); w.delegate = context.coordinator; w.isAutomaticLinkDetectionEnabled = false
        let r = Citanie.nacitaj(u); context.coordinator.t = r?.t ?? ""; context.coordinator.najdi = najdi
        let c = c; Task { if r == nil { c.chyba = T("Tento súbor sa nedá prečítať ako text.") } else if r!.skratene { c.chyba = T("Súbor je veľký, vidno iba jeho začiatok.") } }
        c.obsah = { [weak w] in guard let w else { return "" }; let o = w.selectedRange(); return o.length > 0 ? (w.string as NSString).substring(with: o) : w.string }; return s
    }
    func updateNSView(_ s: NSScrollView, context: Context) {
        let w = s.documentView as! NSTextView, k = context.coordinator
        if k.v != v { k.v = v; let o = w.selectedRange(); w.textStorage?.setAttributedString(Citanie.vykresli(k.t, u.pathExtension.lowercased(), v)); w.setSelectedRange(NSRange(location: min(o.location, w.string.utf16.count), length: 0)) }
        if k.najdi != najdi { k.najdi = najdi; let t = w.string as NSString, o = w.selectedRange(), h = c.hladaj; guard !h.isEmpty else { return }; let z = o.location + (o.length > 0 ? 1 : 0), m: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
            var r = t.range(of: h, options: m, range: NSRange(location: min(z, t.length), length: max(0, t.length - z))); if r.location == NSNotFound { r = t.range(of: h, options: m) }
            let c = c; if r.location == NSNotFound { Task { c.nalez = T("Nenájdené") } } else { w.setSelectedRange(r); w.scrollRangeToVisible(r); w.showFindIndicator(for: r); Task { c.nalez = T("Nájdené") } } }
    }
}

struct Pdf: NSViewRepresentable {
    let u: URL, c: Citac, v: Double, najdi: Int
    @MainActor final class K: NSObject, @MainActor PDFViewDelegate { var najdi = 0, v = 16.0, zaklad = 0.0
        func pdfViewWillClick(onLink s: PDFView, with u: URL) { otvorVonku(u) } }
    func makeCoordinator() -> K { K() }
    func makeNSView(context: Context) -> PDFView {
        let w = PDFView(); w.autoScales = true; w.document = PDFDocument(url: u); w.delegate = context.coordinator; context.coordinator.najdi = najdi
        let c = c; if w.document == nil || w.document!.isLocked { Task { c.chyba = T("Toto PDF sa nedá otvoriť.") } }
        c.obsah = { [weak w] in w?.currentSelection?.string ?? w?.document?.string ?? "" }; return w
    }
    func updateNSView(_ w: PDFView, context: Context) {
        let k = context.coordinator
        if v == 16 { if k.v != 16 { w.autoScales = true } } else if k.v != v { w.autoScales = false; w.scaleFactor = min(6, max(0.3, w.scaleFactorForSizeToFit * v / 16)) }
        k.v = v
        if k.najdi != najdi { k.najdi = najdi; guard !c.hladaj.isEmpty, let d = w.document else { return }; let m: NSString.CompareOptions = [.caseInsensitive, .diacriticInsensitive], c = c
            if let r = d.findString(c.hladaj, fromSelection: w.currentSelection, withOptions: m) ?? d.findString(c.hladaj, fromSelection: nil, withOptions: m) { w.setCurrentSelection(r, animate: true); w.go(to: r); Task { c.nalez = T("Nájdené") } } else { Task { c.nalez = T("Nenájdené") } } }
    }
}

@MainActor final class Dvojica: ObservableObject { @Published var a = ""; @Published var b = "" }
/// Spúšťacie a koncové slovo pre zvolený jazyk reči.
/// nastavenia.json: slovnik; jadro ho použije hneď na ďalší text
struct Slovnik: View {
    @ObservedObject var n: Nastavenia
    @Environment(\.dismiss) private var zavri
    @StateObject private var p = Dvojica()
    static func text(_ s: [String: String]) -> String { s.sorted { $0.key.localizedCompare($1.key) == .orderedAscending }.map { "\($0.key) = \($0.value)" }.joined(separator: "\n") }
    static func citaj(_ t: String) -> [String: String] {
        var v: [String: String] = [:]
        for r in t.components(separatedBy: .newlines) { let c = r.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }; if c.count == 2, !c[0].isEmpty, !c[1].isEmpty { v[c[0]] = c[1] } }
        return v
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(T("Slovník")).font(.headline)
            Text(T("Na každý riadok jedna dvojica: čo počítač píše zle = čo má napísať. Platia celé slová, tvary slova pridaj zvlášť.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            TextEditor(text: $p.a).font(.body.monospaced()).frame(height: 180).border(.separator)
            HStack { Spacer(); Button(T("Zrušiť")) { zavri() }.keyboardShortcut(.cancelAction); Button(T("Uložiť")) { if n.uloz("slovnik", Self.citaj(p.a)) { zavri() } }.keyboardShortcut(.return, modifiers: .command) }
        }.padding(20).frame(width: 440).onAppear { p.a = Self.text(Nastavenia.citaj()["slovnik"] as? [String: String] ?? [:]) }
    }
}
struct Slova: View {
    @ObservedObject var n: Nastavenia
    @Environment(\.dismiss) private var zavri
    @StateObject private var p = Dvojica()
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(T("Slová pre reč: {0}", n.nazov(n.rec))).font(.headline)
            LabeledContent(T("Začiatok")) { TextField("", text: $p.a).frame(width: 220) }; LabeledContent(T("Koniec")) { TextField("", text: $p.b).frame(width: 220) }
            Text(T("Krátke alebo bežné slovo môže diktát ukončiť omylom. Najlepšie je slovo alebo spojenie, ktoré inak nehovoríš.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack { Button(T("Pôvodné slová")) { n.slova(nil, nil); zavri() }; Spacer(); Button(T("Zrušiť")) { zavri() }.keyboardShortcut(.cancelAction); Button(T("Uložiť")) { n.slova(p.a, p.b); zavri() }.keyboardShortcut(.defaultAction).disabled([p.a, p.b].contains { !$0.contains(where: \.isLetter) }) }
        }.padding(20).frame(width: 420).onAppear { p.a = n.zaciatok; p.b = n.koniec }
    }
}
