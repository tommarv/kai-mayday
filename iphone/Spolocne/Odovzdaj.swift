import Foundation

/// Text, ktorý čaká na skratku. Do adresy sa nikdy nedáva: skratka si ho vypýta akciou „Nadiktovať text“.
struct Odovzdaj {
    private var text = "", kedy = Date.distantPast
    mutating func daj(_ t: String, _ teraz: Date = .now) { text = t; kedy = teraz }
    /// raz a iba čerstvý, aby sa starý text neodoslal namiesto nového diktátu
    mutating func vezmi(_ teraz: Date = .now) -> String? { defer { text = "" }; let v = teraz.timeIntervalSince(kedy); return text.isEmpty || v < 0 || v > 30 ? nil : text }
    /// Iba pre Claude. ChatGPT (1. 1. 2027) v Skratkách odpoveď nevracia, iba sa otvorí.
    static let meno = "Mayday"
    static var adresa: URL {
        var u = URLComponents(); u.scheme = "shortcuts"; u.host = "x-callback-url"; u.path = "/run-shortcut"
        u.queryItems = [.init(name: "name", value: meno), .init(name: "x-success", value: "kaimayday://odoslane"), .init(name: "x-cancel", value: "kaimayday://neodoslane"), .init(name: "x-error", value: "kaimayday://neodoslane")]; return u.url!
    }
}
extension Slova {
    /// odpoveď bez značiek, aby sa nečítali hviezdičky a mriežky
    static func naRec(_ t: String) -> String {
        t.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]*\)"#, with: "$1", options: .regularExpression).replacingOccurrences(of: #"(?m)^\s*(#{1,6}|[-*•]|>)\s+"#, with: "", options: .regularExpression).replacingOccurrences(of: #"\*\*|__|`+"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
