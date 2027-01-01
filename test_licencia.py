"""Demo a licencia bez siete, mikrofónu a skutočnej Kľúčenky: python3 -B test_licencia.py"""
import json, sys, tempfile; from datetime import date, timedelta; from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent / "kod")); import demo as D, licencia as L
n = 0
def ok(x, s):
    global n; assert x, s; n += 1
V = json.loads((Path(__file__).parent / "vektory_skuska.json").read_text("utf-8")); VER = bytes.fromhex(V["verejny_hex"]); DO = D.den(date.fromisoformat(V["plati_do"])); INY = V["iny_kod"]
class Mem:      # náhrada Kľúčenky
    def __init__(s): s.t, s.nejde = None, False
    def citaj(s):
        if s.nejde: raise OSError("zamknutá")
        return s.t
    def zapis(s, t):
        if s.nejde: raise OSError("zamknutá")
        s.t = t
def svet(ver=VER, kod=V["kod"]):
    T = Path(tempfile.mkdtemp()); d = [400]; a, b = D.Subor(T / "u/demo.txt"), Mem()
    return d, a, b, (lambda: D.Licencovanie(kod, [a, b], T / "u/licencia.txt", ver, lambda: d[0])), T
d, a, b, nova, T = svet(); s = nova().stav(); ok(s["stav"] == "demo" and s["dni"] == 30 and s["smie"] and not s["upozorni"], "prvý deň")
d[0] = 400 + 22; ok(not nova().stav()["upozorni"], "8 dní pred koncom ticho"); d[0] += 1; ok(nova().stav()["upozorni"] and nova().stav()["dni"] == 7, "upozornenie 7 dní")
d[0] = 429; s = nova().stav(); ok(s["smie"] and s["dni"] == 1, "30. deň"); d[0] = 430; s = nova().stav(); ok(not s["smie"] and s["stav"] == "demo_koniec" and not s["poskodene"], "31. deň")
d[0] = 405; ok(not nova().stav()["smie"], "vrátené hodiny demo nepredĺžia")
d, a, b, nova, T = svet(); nova().stav(); d[0] = 410; a.p.unlink(); ok(nova().stav()["dni"] == 20 and a.p.exists(), "preinštalovanie: súbor preč, drží Kľúčenka a doplní ho"); b.t = None; ok(nova().stav()["dni"] == 20 and b.t, "a naopak")
b.t = "1.999.999.zle"; ok(nova().stav()["dni"] == 20, "jeden poškodený záznam opraví druhý"); ok(D.rozpecat(b.t, V["kod"]) == (400, 410), "opravený")
a.zapis("nezmysel"); b.t = a.citaj().replace("nez", "x"); s = nova().stav(); ok(not s["smie"] and s["poskodene"], "oba poškodené"); ok("poškodený" in D.sprava(s, lambda t, *q: t), "okno povie prečo")
d, a, b, nova, T = svet(); nova().stav(); a.zapis(a.citaj().replace("1.400.", "1.425.")); b.t = a.citaj(); ok(nova().stav()["poskodene"], "prepísaný dátum sa spozná")
d, a, b, nova, T = svet(); b.nejde = True; ok(nova().stav()["dni"] == 30, "zamknutá Kľúčenka nezablokuje"); d[0] = 420; b.nejde = False; x = nova(); ok(x.stav()["smie"], "po odomknutí ide ďalej")
d, a, b, nova, T = svet(); b.nejde = True; a.p.parent.mkdir(); a.p.mkdir(); ok(nova().stav()["smie"], "nedá sa čítať nič, aplikácia nespadne")
d, a, b, nova, T = svet(); t = D.zapecat(300, 399, INY); a.zapis(t); b.t = t; ok(nova().stav()["dni"] == 30, "záznam prenesený zo starého počítača nový nezablokuje")
# kľúč
d, a, b, nova, T = svet(); d[0] = 500; nova().stav(); d[0] = 540; l = nova(); ok(not l.smie(), "demo skončilo")
r = l.vloz(V["kluc"][:-3] + "AAA"); ok(r["kluc"] == "neplatny" and not r["smie"] and not l.kluc.exists(), "preklep"); ok(l.vloz("")["kluc"] == "neplatny", "prázdny"); ok(l.vloz("KAI1-" + "ž" * 50)["kluc"] == "neplatny", "nezmysel")
r = l.vloz("  " + V["kluc"].lower().replace("-", " ") + "\n"); ok(r["kluc"] == "plati" and r["smie"] and r["do"] == V["plati_do"], "platný kľúč malými písmenami"); ok(l.smie(), "jadro kľúč zbadá bez reštartu"); ok(nova().stav()["stav"] == "plati", "po reštarte platí")
r = l.vloz("KAI1-AAAA"); ok(r["kluc"] == "neplatny" and r["stav"] == "plati", "preklep nezoberie platný kľúč")
d[0] = DO - 14; ok(not nova().stav()["upozorni"], "15 dní vrátane dneška ticho"); d[0] = DO - 13; ok(nova().stav()["upozorni"], "pripomienka 14 dní"); d[0] = DO; ok(l.smie() and nova().stav()["dni"] == 1, "posledný deň roka"); d[0] = DO + 1; s = nova().stav(); ok(not l.smie() and s["stav"] == "skoncila", "deň po")
d2, a2, b2, n2, T2 = svet(kod=INY); ok(n2().vloz(V["kluc"])["kluc"] == "ine_zariadenie", "iné zariadenie"); D.Subor(n2().kluc).zapis(V["kluc"]); ok(n2().stav()["stav"] == "demo", "skopírovaný kľúč neplatí, demo ostáva")
d3, a3, b3, n3, T3 = svet(ver=None); ok(n3().vloz(V["kluc"])["kluc"] == "nevydavame" and n3().stav()["predaj"] is False and n3().stav()["smie"], "bez verejného kľúča iba demo")
p = T3 / "v.hex"; ok(D.verejny(p) is None, "súbor chýba"); p.write_text("zle"); ok(D.verejny(p) is None, "súbor pokazený"); p.write_text(VER.hex() + "\n"); ok(D.verejny(p) == VER, "súbor dobrý")
ok(len(L.kod_zariadenia("x")) == 20 and L.kod_zariadenia(V["id_systemu"]) == V["kod"], "kód zariadenia")
# hodiny pred rokom 2026: demo beží, nič sa nezapíše a po oprave hodín začne naozaj
for zly in (-400, 0, 364):
    d4, a4, b4, n4, T4 = svet(); d4[0] = zly; l = n4(); ok(l.stav()["dni"] == 30 and a4.citaj() is None and b4.t is None, "zlé hodiny sa nezapíšu"); d4[0] = 400; ok(l.stav()["dni"] == 30 and n4().stav()["dni"] == 30 and a4.citaj(), "po oprave hodín celé demo")
d4[0] = -5; ok(n4().stav()["dni"] == 30 and D.rozpecat(a4.citaj(), V["kod"]) == (400, 400), "uložený záznam zlé hodiny nepokazia")
# starší platný kľúč nezoberie novší; podpis je dočasný, vyrobený iba na túto skúšku
import secrets, hashlib
tk = secrets.randbelow(L.N - 1) + 1; Q = L._krat(tk, L.G); VT = Q[0].to_bytes(32, "big") + Q[1].to_bytes(32, "big")
def kluc(do):
    x = bytes([1]) + do.to_bytes(2, "big") + L.odtlacok(V["kod"]) + bytes(4); k = secrets.randbelow(L.N - 1) + 1; r = L._krat(k, L.G)[0] % L.N; s = pow(k, -1, L.N) * (int.from_bytes(hashlib.sha256(x).digest(), "big") + r * tk) % L.N; return "KAI1-" + L.b32(x + r.to_bytes(32, "big") + s.to_bytes(32, "big"))
d5, a5, b5, n5, T5 = svet(ver=VT); l = n5(); A, B = kluc(700), kluc(1000); ok(l.vloz(A)["do"] == D.na_datum(700), "prvý kľúč"); ok(l.vloz(B)["do"] == D.na_datum(1000), "predĺženie"); r = l.vloz(A); ok(r["kluc"] == "plati" and r["do"] == D.na_datum(1000) and l.ulozeny().strip() == B, "starý kľúč nič nezoberie")
d5[0] = 1001; C = kluc(1300); ok(l.vloz(C)["do"] == D.na_datum(1300), "po konci nový kľúč platí"); ok(l.vloz(B)["kluc"] == "skoncila" and l.smie(), "skončený kľúč nezoberie platný")
# vlastná inštalácia autora: nekontroluje sa a nič sa nezapisuje
D.MOD = T3 / "dom/mayday"; (T3 / "dom/odpoved").mkdir(parents=True); D.id_systemu = lambda: 1 / 0; ok(D.vlastna() and D.tento() is None, "vlastná inštalácia")
print("OK licencia", n)
