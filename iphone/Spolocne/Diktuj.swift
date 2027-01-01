import AppIntents
import Observation

/// Povel pre widget, tlačidlo Akcia a Skratky: otvorí aplikáciu a začne diktát.
struct Diktuj: AppIntent {
    static let title: LocalizedStringResource = "Mayday"
    static let description = IntentDescription("Otvorí KAI Mayday a začne diktát.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { Ziadost.o.diktuj = true; return .result() }
}
@MainActor @Observable final class Ziadost { static let o = Ziadost(); var diktuj = false }
