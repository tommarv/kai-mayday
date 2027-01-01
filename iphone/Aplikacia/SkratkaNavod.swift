import SwiftUI
import UIKit

/// Ako zložiť skratku Mayday pre Claude. iPhone nedovolí, aby ju appka vytvorila sama.
struct SkratkaNavod: View {
    @Environment(\.dismiss) private var zavri
    @State private var nejde = false
    private let kroky: [(String, String)] = [
        ("Nová skratka", "Ťukni dole na Otvoriť Skratky. Hore ťukni na názov skratky, daj Premenovať a napíš presne Mayday."),
        ("Nadiktovať text", "Do hľadania napíš KAI a pridaj akciu Nadiktovať text."),
        ("Ask Claude", "Do hľadania napíš Claude a pridaj Ask Claude. Ťukni na sivé slovo Message a vyber modrú bublinu Nadiktovať text."),
        ("Bez tlačidla OK", "Pri Ask Claude ťukni na modrú šípku a vypni zobrazenie pri spustení."),
        ("Prečítať odpoveď nahlas", "Do hľadania napíš KAI a pridaj Prečítať odpoveď nahlas. Má v nej byť modrá bublina Ask Claude. Ak nie je, ťukni na Text a vlož ju."),
        ("Skúška", "Ťukni na ▶, spýtaj sa a povedz „koniec“. Pri prvom raze povoľ, čo si iPhone vypýta."),
    ]
    var body: some View {
        NavigationStack {
            List {
                Section { Text("Nastavíš to raz. Otázka potom odíde do Claude sama a odpoveď sa tu ukáže a prečíta. Treba mať nainštalovanú appku Claude a byť v nej prihlásený.") }
                Section("Postup") {
                    ForEach(Array(kroky.enumerated()), id: \.offset) { i, k in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(i + 1)").font(.headline).foregroundStyle(.black).frame(width: 30, height: 30).background(Color(red: 1, green: 0.77, blue: 0.2), in: .circle)
                            VStack(alignment: .leading, spacing: 4) { Text(k.0).font(.headline); Text(k.1).foregroundStyle(.secondary) }
                        }.accessibilityElement(children: .combine)
                    }
                }
                Section {
                    Button("Otvoriť Skratky") { UIApplication.shared.open(URL(string: "shortcuts://create-shortcut")!) { ok in if !ok { Task { @MainActor in nejde = true } } } }
                    if nejde { Text("Skratky sa neotvorili. Nájdi ich na ploche alebo nainštaluj z App Store.").foregroundStyle(.orange) }
                } footer: { Text("S ChatGPT to zatiaľ nejde: jeho akcie v Skratkách odpoveď nevrátia.") }
            }.navigationTitle("Skratka pre Claude").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Hotovo") { zavri() } } }
        }.preferredColorScheme(.dark)
    }
}
