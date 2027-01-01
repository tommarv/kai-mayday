import AppIntents
import AVFoundation
import Observation

/// Odpoveď z Claude alebo ChatGPT na obrazovke. Nič netreba potvrdiť, zmizne pri ďalšom diktáte. Nikam sa neukladá.
@MainActor @Observable final class Odpoved { static let o = Odpoved(); var text = "" }
/// Ukáže odpoveď v KAI Mayday a prečíta ju nahlas aj so stíšeným iPhonom. Akcia v Skratkách počká, kým dohovorí.
struct Precitaj: AppIntent {
    static let title: LocalizedStringResource = "Prečítať odpoveď nahlas"
    static let description = IntentDescription("Ukáže odpoveď na obrazovke a prečíta ju nahlas, aj keď je stíšené zvonenie. Nič netreba potvrdiť.")
    static let openAppWhenRun = true
    @Parameter(title: "Text") var text: String
    static var parameterSummary: some ParameterSummary { Summary("Prečítať nahlas \(\.$text)") }
    @MainActor func perform() async throws -> some IntentResult { Odpoved.o.text = Slova.naRec(text); await Hovor.o.povedz(text, en: UserDefaults.standard.bool(forKey: "en")); return .result() }
}
@MainActor final class Hovor: NSObject, AVSpeechSynthesizerDelegate {
    static let o = Hovor(); private let ust = AVSpeechSynthesizer(); private var k: CheckedContinuation<Void, Never>?, prerusene = false
    override init() { super.init(); ust.delegate = self }
    /// false = iPhone nemá hlas pre tento jazyk
    @discardableResult func povedz(_ t: String, en: Bool) async -> Bool {
        ticho(); let t = Slova.naRec(t); guard !t.isEmpty, let h = AVSpeechSynthesisVoice(language: en ? "en-US" : "sk-SK") else { return false }
        let a = AVAudioSession.sharedInstance(); do { try a.setCategory(.playback, mode: .spokenAudio, options: .duckOthers); try a.setActive(true) } catch { zapis("zvuk: \(error)") }
        let u = AVSpeechUtterance(string: t); u.voice = h; prerusene = false; await withCheckedContinuation { k = $0; ust.speak(u) }
        if !prerusene { try? a.setActive(false, options: .notifyOthersOnDeactivation) }; return true
    }
    func ticho() { prerusene = true; ust.stopSpeaking(at: .immediate); koniec() }
    private func koniec() { let c = k; k = nil; c?.resume() }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { Task { @MainActor in koniec() } }
}
