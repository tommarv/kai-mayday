import SwiftUI

struct LicenciaOkno: View {
    let l: Licencovanie
    @State private var kluc = ""
    @Environment(\.dismiss) private var zavri
    @Environment(\.openURL) private var otvor
    var body: some View {
        NavigationStack {
            Form {
                Section { Text(l.veta).foregroundStyle(l.s.upozorni ? .orange : .primary) }
                Section("Kód zariadenia") { Text(l.kod.isEmpty ? "Nedá sa zistiť" : l.kod).font(.body.monospaced()).textSelection(.enabled); Button("Kopírovať kód") { UIPasteboard.general.string = l.kod; l.odpoved = "Skopírované." }.disabled(l.kod.isEmpty) }
                Section { Button("Kúpiť licenciu, 10 € na rok") { if let u = l.mail { otvor(u) { if !$0 { l.odpoved = "V telefóne nie je e-mail. Napíš na info@marvtechnologies.sk a pridaj kód zariadenia." } } } }.disabled(l.kod.isEmpty); Link("Obchodné podmienky", destination: URL(string: "https://marvtechnologies.sk/kai-mayday/podmienky.html")!) } footer: { Text("Otvorí sa e-mail s kódom zariadenia. Odošleš ho ty, aplikácia nič neposiela.") }
                Section { SecureField("KAI-…", text: $kluc).font(.body.monospaced()); Button("Vložiť kľúč") { if let u = Licencia.aktivacia(kluc, kod: l.kod) { l.odpoved = "Over kľúč na stránke a ťukni na Vrátiť sa do KAI Mayday."; otvor(u); return }; l.vloz(kluc); if l.odpoved.isEmpty { kluc = "" } }.disabled(kluc.isEmpty) } header: { Text("Licenčný kľúč") } footer: { Text("Kúpený kľúč sa raz overí na stránke marvtechnologies.sk. Kľúč sa zašifruje už v prehliadači, odošle sa iba jeho odtlačok a kód zariadenia. Potom platí iba v tomto zariadení.") }
                if !l.odpoved.isEmpty { Section { Text(l.odpoved) } }
            }.navigationTitle("Licencia").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Zavrieť") { zavri() } } }
        }.preferredColorScheme(.dark).onAppear { l.odpoved = ""; l.obnov() }
    }
}
