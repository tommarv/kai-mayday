import AppIntents
import Observation

/// Povel pre widget, tlačidlo Akcia a Skratky: otvorí aplikáciu a začne diktát.
struct Diktuj: AppIntent {
    static let title: LocalizedStringResource = "Mayday"
    static let description = IntentDescription("Otvorí KAI Mayday a začne diktát.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { Ziadost.o.diktuj = true; return .result() }
}
/// Diktát, ktorý vráti text ďalšej akcii v Skratkách, napríklad „Ask Claude“ alebo „Ask ChatGPT“. Skončí slovom koniec alebo odmlkou.
struct Nadiktuj: AppIntent {
    static let title: LocalizedStringResource = "Nadiktovať text"
    static let description = IntentDescription("Vypočuje ťa a odovzdá text ďalšej akcii v skratke.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> { .result(value: try await Ziadost.o.text()) }
}
struct Povely: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] { AppShortcut(intent: Diktuj(), phrases: ["Mayday \(.applicationName)", "\(.applicationName)"], shortTitle: "Mayday", systemImageName: "waveform") }
}
@MainActor @Observable final class Ziadost {
    static let o = Ziadost(); var diktuj = false
    struct BezTextu: Error, CustomLocalizedStringResourceConvertible { var localizedStringResource: LocalizedStringResource { "Nič som nezachytil, preto sa nič neodoslalo." } }
    @ObservationIgnored private var k: CheckedContinuation<String, any Error>?
    @ObservationIgnored var odovzdaj = Odovzdaj()
    var caka: Bool { k != nil }
    func text() async throws -> String { hotovo(nil); if let t = odovzdaj.vezmi() { return t }; return try await withCheckedThrowingContinuation { k = $0; diktuj = true } }
    /// prázdny text skratku zastaví, aby Claude nedostal prázdnu otázku
    func hotovo(_ t: String?) { guard let c = k else { return }; k = nil; if let t, !t.isEmpty { c.resume(returning: t) } else { c.resume(throwing: BezTextu()) } }
}
