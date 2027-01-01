import Foundation

/// Pravidlá pre „Mayday“ a „koniec“, rovnaké ako v kod/mayday.py a v Androide.
enum Slova {
    static let start: Set<String> = ["mayday", "mejdej", "majdaj", "mejday", "majdej", "meday", "maidei", "mejdei", "medzej", "mayde"]
    static let koniec: Set<String> = ["koniec", "koniek", "konec", "konjec", "koniecz", "koniac", "konies", "koniecc", "konietz", "konic", "kones"]
    static func bez(_ s: String) -> String { String(s.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { CharacterSet.letters.contains($0) && !CharacterSet.nonBaseCharacters.contains($0) }.map(Character.init)) }
    static func poMayday(_ t: String) -> String {
        let s = t.split(whereSeparator: \.isWhitespace).map(String.init)
        for i in s.indices.prefix(3) {
            if start.contains(bez(s[i])) { return s[(i + 1)...].joined(separator: " ") }
            if i + 1 < s.count, start.contains(bez(s[i]) + bez(s[i + 1])) { return s[(i + 2)...].joined(separator: " ") }
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    /// text pred koncovým slovom, inak nil
    static func predKoncom(_ t: String, en: Bool) -> String? {
        let s = t.split(whereSeparator: \.isWhitespace).map(String.init)
        if en { return s.suffix(3).map(bez) == ["over", "and", "out"] ? s.dropLast(3).joined(separator: " ") : nil }
        return s.last.map { koniec.contains(bez($0)) } == true ? s.dropLast().joined(separator: " ") : nil
    }
}
