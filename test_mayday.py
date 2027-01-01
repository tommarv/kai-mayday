"""Pravidlá bez modelu: ~/whisper-env/venv/bin/python -B test_mayday.py"""
import sys, tempfile, numpy as np; from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent / "kod")); import mayday as M
M.NAST = {}      # testy nezávisia od nastavenia v počítači
M.KOREN = Path(tempfile.mkdtemp()) / "koren"; CUDZIE = []; M.skopiruj = CUDZIE.append      # ani od umiestnenia; skutočná schránka sa v testoch nikdy nemení
def beh(vety):
    k = Path(tempfile.mkdtemp()); L = []; i = iter(vety); teraz = [""]
    d = M.Diktat(lambda x, kr: teraz[0], lambda **u: L.append(u), k)
    for v in i: teraz[0] = v; d.usek(np.zeros(16000, np.float32))
    return [p.read_text().strip() for p in sorted(k.glob("*.txt"))], d, L
P = [(["Dnes je pekne.", "Koniec."], []), (["Mayday.", "Napíš plán.", "Koniec."], ["Napíš plán."]), (["Hej mejdej, napíš plán, koniec"], ["napíš plán"]),
     (["May day zavolaj do banky koniec!"], ["zavolaj do banky"]), (["Mayday", "Na konci roka je koniec projektu.", "Koniec"], ["Na konci roka je koniec projektu."]),
     (["Mayday", "Koniec."], []), (["Včera som pozeral film Mayday."], []), (["Mayday jedna koniec", "tajné", "Mayday ľúbezný kôň koniec"], ["jedna", "ľúbezný kôň"])]
for a, b in P: assert beh(a)[0] == b, (a, beh(a)[0])
_, d, L = beh(["Mayday", "text"]); d.zahod(); assert not d.zapis and "Zahodené" in L[-1]["sprava"]
v = M.Vety(); r = np.random.default_rng(1); s = [r.normal(0, 20, 480).astype(np.int16) for _ in range(60)]; h = [r.normal(0, 3000, 480).astype(np.int16) for _ in range(40)]
u = [x for q in s + h + s + h + s if (x := v.ramec(q)) is not None]; assert len(u) == 2, len(u)
assert M.bez_hlasky("Áno? Zavolaj mame.") == "Zavolaj mame." and M.bez_hlasky("Zavolaj") == "Zavolaj"
# prepis bez nápovedy Mayday nespozná: text z tej istej vety sa nesmie stratiť; hláska z reproduktora nesmie do diktátu
def beh2(kusy):
    k = Path(tempfile.mkdtemp()); L = []; t = [None]; d = M.Diktat(lambda x, kr: t[0][kr], lambda **u: L.append(u), k)
    for a, b, s, hl in kusy: t[0] = (a, b); d.usek(np.zeros(int(s * 16000), np.float32), hl)
    return [p.read_text().strip() for p in sorted(k.glob("*.txt"))], [u["zvuk"] for u in L if "zvuk" in u]
Q = [([("Medley zavolaj do banky", "Mayday zavolaj do baty", 3, 0), ("Koniek", "Koniec", 1, 0)], ["zavolaj do banky"], ["ano", "hotovo"]), ([("Majka zavolaj mame", "Mayday zavolaj mame", 3, 0), ("Koniec", "Koniec", 1, 0)], ["zavolaj mame"], ["ano", "hotovo"]),
     ([("Mayday", "Mayday", 1, 0), ("Áno?", "Áno?", 1, 1), ("A na?", "A na?", 2, 1), ("Zavolaj mame", "Zavolaj mame", 1, 0), ("Koniec", "Koniec", 1, 0)], ["Zavolaj mame"], ["ano", "hotovo"]),
     ([("Mayday", "Mayday", 1, 0), ("Áno? Kúp chlieb.", "Áno? Kúp chlieb.", 2, 1), ("Áno.", "Áno.", 1, 0), ("Konec", "Koniec", 1, 0)], ["Kúp chlieb. Áno."], ["ano", "hotovo"]),
     ([("Mayday kúp chlieb koniec", "Mayday kúp chlieb koniec", 2, 0)], ["kúp chlieb"], ["hotovo"])]
for a, b, c in Q: assert beh2(a) == (b, c), (a, beh2(a))
g = np.random.default_rng(2); h = M.vzorka() if "--ano" in sys.argv else np.convolve(g.normal(0, .3, 9000), np.ones(8) / 8)      # umelá hláska, súkromný zvuk netreba
sm = g.normal(0, .002, 24000); q = sm.copy(); q[4000:4000 + len(h)] += .05 * h
assert M.podobnost(q, h) > .8 and M.podobnost(sm, h) < .2
# hlasový kód: cudzí hlas nezobudí, z diktátu sa vynechá, ani jeho „koniec“ diktát neodošle; učenie uloží vzor až po všetkých vetách
class Kod:
    nauceny, prah = True, .5
    def odtlacok(s, x): return x[0], 3.0
    def zhoda(s, e): return .8 if e > 0 else .1
    def uc(s, E): s.n = len(E); return True
def beh3(kusy):
    k = Path(tempfile.mkdtemp()); L = []; t = [""]; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); d.kod = Kod()
    for a, moj in kusy: t[0] = a; d.usek(np.full(48000, .1 if moj else -.1, np.float32))
    return [p.read_text().strip() for p in sorted(k.glob("*.txt"))], d, L
assert beh3([("Mayday", 0), ("Pošli peniaze", 0), ("Koniec", 0)])[0] == [] and beh3([("Mayday", 1), ("Kúp chlieb", 1), ("Kúp auto", 0), ("Koniec", 0), ("a mlieko", 1), ("Koniec", 1)])[0] == ["Kúp chlieb a mlieko"]
_, d, L = beh3([]); d.nauc(); d.prepis = lambda x, kr: "" if x[0] < 0 else "hocijaká reč"
for z in [-.1] + [.1] * 9: d.usek(np.full(48000, z, np.float32))
assert d.kod.n >= 5 and d.E is None and L[-1]["stav"] == "pocuvam" and sum(u.get("zvuk") == "Tink" for u in L) == 8, L
# rozhovor: bez „koniec“, päť výmen, dlhá veta vcelku, cudzí hlas sa neodošle, časové limity
k = Path(tempfile.mkdtemp()); L = []; t = [""]; c = [0.]; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); d.kod = Kod(); d.cas = lambda: c[0]; d.smie_rozhovor = True
def povedz(v, moj=1, dalej=False): t[0] = v; d.usek(np.full(48000, .1 if moj else -.1, np.float32), False, dalej)
sub = lambda: [p.read_text().strip() for p in sorted(k.glob("*_rozhovor.txt"))]
povedz("Rozhovor"); assert d.rozh is None; povedz("Mayday, rozhovor."); assert d.rozh == "rozhovor" and not d.zapis
for i in range(5):
    povedz(f"Otázka číslo {i}"); assert d.rozh == "premyslam"; c[0] += 7; assert abs(d.takt(True, False) - 7) < 1e-6 and d.rozh == "hovori"; c[0] += 300; d.takt(True, False); d.takt(False, False); assert d.rozh == "rozhovor"
assert sub() == [f"Otázka číslo {i}" for i in range(5)]
povedz("prvá časť", dalej=True); assert len(sub()) == 5; povedz("druhá časť, koniec"); assert sub()[-1] == "prvá časť druhá časť"
povedz("Pošli peniaze", moj=0); povedz("Koniec"); assert len(sub()) == 6
povedz("Majdej! Majdej!"); assert len(sub()) == 6 and L[-1] == {"zvuk": "ano"}; povedz("Mayday. Čo máme zajtra?"); assert sub()[-1] == "Čo máme zajtra?"; c[0] += 1; d.takt(True, False); d.takt(False, False)
povedz("Ešte niečo"); c[0] += 5; d.takt(False, False); assert L[-1] == {"zvuk": "Pop"}; c[0] += 1; n = len(L); d.takt(False, False); assert len(L) == n; c[0] += 61; d.takt(False, False); assert d.rozh == "rozhovor"; c[0] += 119; d.takt(False, False); assert d.rozh; c[0] += 2; d.takt(False, False); assert d.rozh is None
d.rozhovor(); povedz("Tak koniec rozhovoru."); assert d.rozh is None and len(sub()) == 8; povedz("Mayday kúp chlieb koniec"); assert len(list(k.glob("*.txt"))) == 9
d2 = M.Diktat(lambda x, kr: "Mayday rozhovor", lambda **u: None, k); d2.usek(np.zeros(16000, np.float32)); assert d2.rozh is None and d2.zapis      # Windows rozhovor zatiaľ nemá
# „koniec“ hneď za vetou, prepísaný skomolene; veta, ktorá sa naozaj končí koňmi, sa neukončí
d = M.Diktat(lambda x, kr: "Kúp seno pre kone" if kr else "", lambda **u: None, k); z = np.zeros(48000, np.float32)
assert d.koniec_za_vetou(z, "Kúp chlieb. Koni.") == "Kúp chlieb." and d.koniec_za_vetou(z, "Kúp seno pre kone") is None and d.koniec_za_vetou(z, "Kúp chlieb na večer") is None
# hlas podobný jeho (iný človek 0,47) sa v rozhovore neodošle sám, iba po potvrdení; cudzí vôbec; neistý hlas nespustí diktát
class Kod2:
    nauceny, prah, z = True, .46, .47
    def odtlacok(self, x): return 0, 3
    def zhoda(self, e): return self.z
k = Path(tempfile.mkdtemp()); L = []; t = ["Mayday kúp chlieb"]; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); d.kod = Kod2(); d.smie_rozhovor = True; z = np.zeros(64000, np.float32)
d.usek(z); assert not d.zapis; d.rozhovor(); t[0] = "Hej, to je dobré"; d.usek(z); assert not list(k.glob("*")) and L[-1]["neiste"] == t[0] and d.rozh == "rozhovor"
d.odosli(); assert len(list(k.glob("*"))) == 1 and d.rozh == "premyslam"; d.odosli(); assert len(list(k.glob("*"))) == 1
d.prisna = lambda: False; Kod2.z = .3; n = len(L); d.usek(z); assert not any("neiste" in u for u in L[n:]); Kod2.z = .6; d.usek(z); assert len(list(k.glob("*"))) == 2; Kod2.z = .47; t[0] = "koniec rozhovoru"; d.usek(z); assert d.rozh is None
assert all(M.nedokoncena(t) for t in ("chcel som ti povedať vlastne to, že...", "ale chcel som vedieť že kedy sme")) and not any(M.nedokoncena(t) for t in ("Ďakujem.", "Čo tam máme ďalej?", "Čo?", "", "nekončíme, jasne, že chcem C"))
k = Path(tempfile.mkdtemp()); L = []; t = [""]; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); Kod2.z = .7; d.kod = Kod2(); d.smie_rozhovor = True; d.rozhovor()
for v, o in (("Na celú obrazovku.", "plna"), ("Zavri!", "zavri"), ("Ďalšia ukážka", "dalsia")): t[0] = v; d.usek(z); assert L[-1]["okno"] == o and d.rozh == "rozhovor" and not list(k.glob("*")), v
Kod2.z = .47; t[0] = "Zavri"; d.usek(z); assert "okno" not in L[-1]; Kod2.z = .7; t[0] = "Zavri tú firmu"; d.usek(z); assert len(list(k.glob("*"))) == 1
# prísna kontrola: 0,60 (iný človek) neprejde v rozhovore ani v diktáte, 0,70 áno; kliknutie pošle; voľnejšia kontrola ako predtým
k = Path(tempfile.mkdtemp()); L = []; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); d.kod = Kod2(); d.smie_rozhovor = True; d.prisna = lambda: True; sub = lambda: len(list(k.glob("*")))
Kod2.z = .6; d.rozhovor(); t[0] = "Rozprávam ja, nie majiteľ"; d.usek(z); assert sub() == 0 and L[-1]["neiste"]; t[0] = "zavri"; d.usek(z); assert L[-1]["okno"] == "zavri"; t[0] = "koniec rozhovoru"; d.usek(z); assert d.rozh is None
t[0] = "Mayday pošli peniaze koniec"; d.usek(z); assert sub() == 0 and not d.zapis and L[-1]["neiste"] == "pošli peniaze"; d.odosli(); assert sub() == 1 and list(k.glob("*_potvrdene.txt")); d.odosli(); assert sub() == 1
Kod2.z = .7; d.usek(z); assert sub() == 2; assert [u["sedi"] for u in L if "sedi" in u][-1] and not [u["sedi"] for u in L if "sedi" in u][0]; Kod2.z = .6; d.prisna = lambda: False; d.usek(z); assert sub() == 3
# povel so neistým hlasom okno neotvorí; cudzí dlhý úsek zastaví aj diktát s dobrým priemerom, krátke slabé „koniec“ nie
d.prisna = lambda: True; d.rozhovor(); Kod2.z = .58; t[0] = "na celú obrazovku"; d.usek(z); assert "okno" not in L[-1] and not L[-1].get("neiste"); Kod2.z = .7; d.usek(z); assert L[-1]["okno"] == "plna"; t[0] = "koniec rozhovoru"; d.usek(z)
def dikt(S): d.zapis, d.kusy, d.skore = True, ["pošli to"], S; n = sub(); d.odosli(False); return sub() - n
assert dikt([(.75, 20), (.51, .6)]) == 1 and dikt([(.75, 30), (.54, 5)]) == 0 and dikt([(.6, 9)]) == 0
# oslovenie: vety bez mena sa neposielajú, iba krátko po odpovedi; prvá veta po zapnutí smie byť bez mena
assert all(M.oslovil(t) for t in ("Klaudia, čo je nové?", "Hej Kai, pusti to", "Čo je nové, Klaudia?", "Claude čo ty na to", "Mejdej otvor to", "May day otvor to")) and not any(M.oslovil(t) for t in ("Podaj mi kávu", "Kúp kaki na trhu", "To je kaša", "", "Čo ty na to, Mária?"))
k = Path(tempfile.mkdtemp()); c = [0.]; L = []; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); Kod2.z = .8; d.kod = Kod2(); d.smie_rozhovor = True; d.cas = lambda: c[0]; M.NAST = {"oslovenie": True}; d.rozhovor(); n = lambda: len(list(k.glob("*")))
t[0] = "Prvá veta"; c[0] = 10; d.usek(z); assert n() == 1; d.takt(True, False); c[0] = 20; d.takt(False, False)
t[0] = "Podaj mi kávu"; c[0] = 30; d.usek(z); assert n() == 2; d.takt(True, False); c[0] = 40; d.takt(False, False); c[0] = 90; d.usek(z); assert n() == 2 and d.rozh == "rozhovor"; t[0] = "Klaudia, čo je nové?"; d.usek(z); assert n() == 3
d.rozh, c[0] = "rozhovor", 200; t[0] = "Kai, toto je dlhá veta"; d.usek(z, False, True); t[0] = "a jej druhá časť"; d.usek(z); assert n() == 4; d.rozh = "rozhovor"; t[0] = "koniec rozhovoru"; d.usek(z); assert d.rozh is None
# angličtina: „over and out“ končí, „the game is over“ nie; texty okna sú preložené a slovenčina sa nezmení
M.NAST = {"jazyk": "en"}; assert M.pred_koncom("Buy bread. Over and out.") == "Buy bread." and M.pred_koncom("Buy bread. Over.") == "Buy bread." and M.pred_koncom("The game is over") is None and M.koniec_rozhovoru("End conversation.") and M.povel("Full screen!") == "plna" and M.nedokoncena("I wanted to say that") and not M.nedokoncena("Buy bread.")
b, _, L = beh(["Mayday.", "Buy bread.", "Over and out."]); assert b == ["Buy bread."] and L[-1]["sprava"] == "Done, sent."; assert M.T("Mám {0} z {1} s", 3, 25) == "I have 3 of 25 s"
M.NAST = {}; assert M.T("Mám {0} z {1} s", 3, 25) == "Mám 3 z 25 s" and M.pred_koncom("Over and out") is None
import re; K = Path(__file__).parent / "kod"; kl = {a for f in ("mayday.py", "demo.py", "aplikacia.swift", "ukazky.swift", "citac.swift", "licencia.swift") if (K / f).exists() for a in re.findall(r'\bT\("([^"]+)"', (K / f).read_text("utf-8"))}; kl |= {a for a in re.findall(r'T\("([^"]+)"', (K.parent / "windows/okno.py").read_text("utf-8") if (K.parent / "windows/okno.py").exists() else "")}; kl |= {a for a in re.findall(r'\("([^"]+)", "#', (K.parent / "windows/okno.py").read_text("utf-8") if (K.parent / "windows/okno.py").exists() else "")}; chy = kl - set(M.jaz("en")["texty"]); assert not chy, chy
# skok do reči: iba so zapnutou voľbou, dvakrát po sebe jeho hlas, nie pri filme; zvuk od začiatku jeho vety ostane
class P0: hlas = Kod2(); __call__ = lambda s, x, kr: ""
def skok(nast, hlas, agent=True):
    M.NAST, Kod2.z, zast, hov = nast, hlas, [], [True]; m = M.Modul(P0(), lambda **u: None, k, lambda: hov[0], agent=lambda: agent, stop=lambda: (zast.append(1), hov.__setitem__(0, False))); m.d.rozh = "hovori"; g = np.random.default_rng(1)
    for _ in range(130):
        m.ramec(g.normal(0, 2000, 480).astype(np.int16))
        while not m.f.empty():
            if (q := m.f.get())[0] == "skok": m.skok(q[1])
    return len(zast), len(m.v.buf)
M_SKOK = {"skok": True}; a, b = skok(M_SKOK, .8); assert a == 1 and b > 60, (a, b); assert skok({}, .8)[0] == 0 and skok(M_SKOK, .3)[0] == 0 and skok(M_SKOK, .8, False)[0] == 0
# prísna kontrola: prepísaný súbor, starý zápis aj zmenený vzor = prísna; mazanie iba textov po zapnutí voľby
import time, os; T0 = Path(tempfile.mkdtemp()); (T0 / "hlas").mkdir(); mod, kor = M.MOD, M.KOREN; M.MOD = M.KOREN = T0; f = T0 / "hlas/kontrola.txt"; v = T0 / "hlas/zive.npz"; v.write_bytes(b"vzor"); (T0 / "hlas/zive.sha256").write_text(M.sucet(v))
assert M.prisna(); f.write_text("bezna"); assert M.prisna(); M.nastav_prisnu(False); assert not M.prisna(); v.write_bytes(b"iny"); assert M.prisna(); M.nastav_prisnu(False); assert M.prisna(); M.nastav_prisnu(True); assert M.prisna()
d = T0 / "vybavene"; d.mkdir(); (T0 / "prijate").mkdir(); t = time.mktime((2027, 3, 1, 12, 0, 0, 0, 0, 0)); S = ["20270101_100000_1.txt", "20270110_100000_1_rozhovor.txt", "20270225_100000_1.txt", "poznamka.txt"]; [(d / a).write_text("x") for a in S]; (T0 / "prijate" / S[1]).write_text("x")
assert M.uprac(teraz=t) == 0; M.NAST = {"mazat_dni": 30}; assert M.uprac(teraz=t) == 0; M.NAST = {"mazat_dni": 30, "mazat_od": "20270105_000000"}; assert M.uprac(teraz=t) == 1 and sorted(os.listdir(d)) == sorted([S[0], S[2], S[3]]) and (T0 / "prijate" / S[1]).exists()
# „Moment, pozerám.“ nie je odpoveď: po ňom sa ďalej čaká a meria sa až skutočná odpoveď
(T0 / "odpoved").mkdir(); o = T0 / "odpoved/odpovede.jsonl"; o.write_text('{"text": "Moment, pozerám."}\n'); assert M.iba_moment(); o.write_text('{"text": "Je osem hodín."}\n'); assert not M.iba_moment(); o.write_text("zle"); assert not M.iba_moment(); M.MOD, M.KOREN, M.NAST = mod, kor, {}
c = [0.]; mo = [True]; d = M.Diktat(lambda x, kr: "", lambda **u: None, k); d.cas = lambda: c[0]; d.iba_moment = lambda: mo[0]; d.rozh, d.odoslane, d.cink = "premyslam", 0., 0.
c[0] = 4; assert d.takt(True, False) is None; c[0] = 5; d.takt(False, False); assert d.rozh == "premyslam"; mo[0] = False; c[0] = 9; assert d.takt(True, False) == 9; d.takt(False, False); assert d.rozh == "rozhovor"
assert "{z!r}" not in (Path(M.__file__)).read_text("utf-8") and "{t!r}" not in (Path(M.__file__)).read_text("utf-8")      # do záznamu nejde, čo počul
# jazyk okna a reči zvlášť; vlastné slová; jazyk bez súboru = anglické povely; nové povely patria oknu iba s otvoreným súborom
M.NAST = {"jazyk": "sk", "rec": "en"}; assert M.pred_koncom("Buy bread. Over and out.") == "Buy bread." and M.T("Učenie zrušené.") == "Učenie zrušené."; M.NAST = {"jazyk": "en", "rec": "sk"}; assert M.pred_koncom("Kúp chlieb, koniec") == "Kúp chlieb," and M.T("Zahodiť") == "Discard"
M.NAST = {"jazyk": "de", "rec": "de"}; assert M.T("Zahodiť") == "Discard" and M.povel("Full screen") == "plna" and M.napoveda() == "Mayday. over and out."
M.NAST = {"slova": {"sk": {"start": "Haló Kai", "koniec": "odošli to"}}}; assert M.po_mayday("Haló Kai, kúp chlieb") == "kúp chlieb" and M.po_mayday("Mayday, kúp") is None and M.pred_koncom("Kúp chlieb. Odošli to.") == "Kúp chlieb." and M.pred_koncom("to je koniec") is None and M.napoveda() == "Haló Kai. odošli to."
M.NAST = {"rec": "uk", "slova": {"uk": {"start": "Мейдей", "koniec": "кінець"}}}; assert M.pred_koncom("Купи хліб, кінець.") == "Купи хліб," and M.po_mayday("Мейдей, купи") == "купи"; M.NAST = {}
k = Path(tempfile.mkdtemp()); L = []; sub = [False]; t = [""]; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); Kod2.z = .8; d.kod = Kod2(); d.smie_rozhovor = True; d.subor = lambda p: sub[0]; d.rozhovor(); n = lambda: len(list(k.glob("*")))
t[0] = "Prečítaj to."; d.usek(z); assert n() == 1; d.rozh = "rozhovor"; sub[0] = True; d.usek(z); assert n() == 1 and L[-1]["okno"] == "precitaj"; t[0] = "Zavri súbor."; d.usek(z); assert n() == 1 and L[-1]["okno"] == "zavri_subor"; t[0] = "Zavri."; d.usek(z); assert L[-1]["okno"] == "zavri"; t[0] = "Stop!"; d.usek(z); assert L[-1]["okno"] == "stop"
# pomocník ChatGPT: diktát sa skopíruje a do prijate/ nejde, rozhovor sa nezačne; predvolený je Claude
k = Path(tempfile.mkdtemp()); L = []; C = []; dc = M.do_chatgpt; M.do_chatgpt = lambda x: C.append(x) or True; d = M.Diktat(lambda x, kr: "", lambda **u: L.append(u), k); d.smie_rozhovor = True
d.zapis, d.kusy, d.skore = True, ["Kúp chlieb"], [(.9, 3)]; d.odosli(); assert len(list(k.glob("*.txt"))) == 1 and not C
M.NAST = {"pomocnik": "chatgpt"}; d.zapis, d.kusy, d.skore = True, ["Kúp mlieko"], [(.9, 3)]; d.odosli(); assert len(list(k.glob("*.txt"))) == 1 and C == ["Kúp mlieko"] and "⌘V" in L[-1]["sprava"]; d.rozhovor(); assert not d.rozh
M.do_chatgpt = lambda x: False; d.zapis, d.kusy, d.skore = True, ["Kúp syr"], [(.9, 3)]; d.odosli(); assert "neotvoril" in L[-1]["sprava"] and L[-1]["posledne"] == "Kúp syr"; M.do_chatgpt, M.NAST = dc, {}; d.rozhovor(); assert d.rozh
# neúspešné odoslanie text nezoberie: ostane v okne aj na disku, druhé kliknutie ho pošle práve raz, Zahodiť ho zmaže
T1 = Path(tempfile.mkdtemp()); mod, kor = M.MOD, M.KOREN; M.MOD = M.KOREN = T1; k = T1 / "prijate"; f = T1 / "nedokoncene.txt"; L = []; D = []; nejde = [True]
def kop(x):
    if nejde[0]: raise FileNotFoundError("pbcopy")
    D.append(x); return True
class PM:
    zle, hlas = set(), Kod2()
    def __call__(s, x, kr):
        if x[0] in s.zle: raise RuntimeError("MPS backend out of memory")
        return {1: "Mayday", 2: "kúp chlieb", 3: "a mlieko", 4: "Koniec"}.get(round(float(x[0])), "")
def modul(): L.clear(); m = M.Modul(PM(), lambda **u: L.append(u), k); m.d.prisna = lambda: False; m.takt = None; return m
def hraj(m, *U):
    for u in U: m.f.put(u if isinstance(u, str) else (np.full(48000, u, np.float32), None, False))
    m.f.put(None); m.slucka()
Kod2.z, M.do_chatgpt, M.NAST = .8, kop, {"pomocnik": "chatgpt"}; m = modul(); hraj(m, 1, 2, 4); assert L[-1]["neiste"] == "kúp chlieb" and "posledne" not in L[-1] and f.read_text().strip() == "kúp chlieb"
hraj(m, "odosli"); assert L[-1]["neiste"] == "kúp chlieb" and not D; m.d.hlas(stav="pocuvam"); assert L[-1]["neiste"] == "kúp chlieb"; nejde[0] = False; hraj(m, "odosli"); assert D == ["kúp chlieb"] and not f.exists() and L[-1]["neiste"] == ""; hraj(m, "odosli"); assert len(D) == 1
m.d.neiste = "neistý text"; nejde[0] = True; hraj(m, "odosli"); assert m.d.neiste == "neistý text" and f.exists(); hraj(m, "zahod"); assert not m.d.neiste and not f.exists() and len(D) == 1
# potvrdená veta v rozhovore, keď sa priečinok nedá zapísať
M.NAST = {}; k.write_text("nie je priečinok"); m = modul(); m.d.smie_rozhovor = True; m.d.rozhovor(); m.d.neiste = "pošli to"; hraj(m, "odosli"); assert m.d.neiste == "pošli to" and m.d.rozh == "rozhovor"; k.unlink(); hraj(m, "odosli"); assert [p.read_text().strip() for p in k.glob("*")] == ["pošli to"]; [p.unlink() for p in k.glob("*")]; f.unlink(missing_ok=True)
# chyba modelu uprostred diktátu: program beží ďalej, text ostane, po oprave sa dopovie; bez diktátu po troch chybách skončí a okno to povie
m = modul(); m.P0.zle = {3}; hraj(m, 1, 2, 3); assert m.d.zapis and m.d.text() == "kúp chlieb" and "ostal" in L[-1]["sprava"]; m.P0.zle = set(); hraj(m, 3, 4); assert [p.read_text().strip() for p in k.glob("*")] == ["kúp chlieb a mlieko"]; [p.unlink() for p in k.glob("*")]
m = modul(); m.P0.zle = {3}; hraj(m, 1, 2, 3, 3, 3, 3, "odosli"); assert [p.read_text().strip() for p in k.glob("*")] == ["kúp chlieb"]; [p.unlink() for p in k.glob("*")]
try: hraj(m, 3, 3, 3); assert 0
except RuntimeError: pass
# vypnutie uprostred diktátu: ďalšie spustenie text ponúkne; starší než deň už nie
m = modul(); hraj(m, 1, 2); m.zachran(); m = modul(); hraj(m); assert L[-1]["neiste"] == "kúp chlieb"; hraj(m, "odosli"); assert len(list(k.glob("*"))) == 1 and not f.exists(); [p.unlink() for p in k.glob("*")]
f.write_text("starý"); os.utime(f, (1, 1)); m = modul(); hraj(m); assert not m.d.neiste; f.unlink()
# kým hlas nepozná, nič sa neodošle bez kliknutia, ani v rozhovore
Kod2.nauceny = False; m = modul(); m.d.kod.moze = False; hraj(m, 1, 2, 4); assert not list(k.glob("*")) and L[-1]["neiste"] == "kúp chlieb"; hraj(m, "odosli"); assert len(list(k.glob("*"))) == 1; m.d.smie_rozhovor = True; m.d.rozhovor(); hraj(m, 2); assert len(list(k.glob("*"))) == 1 and L[-1]["neiste"]; Kod2.nauceny = True
# samostatná inštalácia: upozorní na hromadiace sa texty a mazanie platí aj na ne
M.KOREN = T1 / "data"; M.NAST = {"pomocnik": "claude"}; q = M.KOREN / "prijate"; [M.odovzdaj("x", q) for _ in range(3)]; assert "čaká" not in M.odovzdaj("x", T1 / "diktaty") and "4" in M.odovzdaj("x", q); M.MOD, M.KOREN, M.do_chatgpt = mod, kor, dc
# samostatná inštalácia bez voľby: text ide do schránky, priečinok bez agenta nikto nečíta; Windows (diktaty/) ukladá ďalej a vlastná inštalácia ostáva pri Claudovi
SC = []; sk0 = M.skopiruj; M.skopiruj = SC.append; M.NAST = {}; assert M.pomocnik() == "claude"; M.KOREN = M.MOD / "data"; assert M.pomocnik() == "schranka"; w = Path(tempfile.mkdtemp()); assert "⌘V" in M.odovzdaj("ahoj", w / "prijate") and SC == ["ahoj"] and not (w / "prijate").exists(); M.odovzdaj("x", w / "diktaty"); assert len(list((w / "diktaty").glob("*.txt"))) == 1 and len(SC) == 1
# koniec dema a licencie: nový diktát a rozhovor nezačne, rozpísaný text sa dokončí a neposlaný sa dá poslať
import demo; M.NAST, M.MOD, M.KOREN = {"pomocnik": "claude"}, T1, T1
class Lic:
    def __init__(s, smie): s.a, s.p = smie, None
    def zmena(s): n = {"smie": s.a, "stav": "demo" if s.a else "demo_koniec", "dni": 3 if s.a else 0, "poskodene": False}; r = None if n == s.p else n; s.p = n; return r
def lmodul(smie): m = modul(); m.lic = Lic(smie); return m
Kod2.z, Kod2.nauceny = .8, True; [q.unlink() for q in k.glob("*")]
m = lmodul(False); hraj(m, 1, 2, 4); assert not list(k.glob("*")) and not m.d.zapis and any("Demo sa skončilo" in u.get("sprava", "") for u in L) and any(u.get("licencia", {}).get("smie") is False for u in L)
m.d.smie_rozhovor = True; m.d.rozhovor(); assert m.d.rozh is None and "Demo sa skončilo" in L[-1]["sprava"]
m = lmodul(True); hraj(m, 1, 2); m.lic.a = False; hraj(m, 3, 4); assert [q.read_text().strip() for q in k.glob("*")] == ["kúp chlieb a mlieko"]; hraj(m, 1); assert not m.d.zapis; m.lic.a = True; hraj(m, 1); assert m.d.zapis; m.d.zahod(); [q.unlink() for q in k.glob("*")]
m = lmodul(False); m.d.neiste = "starý text"; m.d.odosli(); assert [q.read_text().strip() for q in k.glob("*")] == ["starý text"]; [q.unlink() for q in k.glob("*")]
m = lmodul(True); m.d.smie_rozhovor = True; m.d.rozhovor(); m.d.takt(False, False); assert m.d.rozh == "rozhovor"; m.lic.a = False; m.d.takt(False, True); assert m.d.rozh; m.d.takt(False, False); assert m.d.rozh is None and "Demo sa skončilo" in L[-1]["sprava"]
m.lic = type("X", (), {"zmena": lambda s: 1 / 0})(); assert m.dovod() == ""      # chyba licencovania nikoho nezablokuje
M.KOREN, M.skopiruj = kor, sk0; M.NAST = {}; assert M.licencia() is None; M.MOD, M.KOREN = mod, kor
# model v inom procese: nedostatok pamäte ho reštartuje a veta sa skúsi ešte raz
v = object.__new__(M.Vzdialeny); import threading; v.zamok, v.pripraveny, v.n = threading.RLock(), True, 0
class Pr: stdin = type("I", (), {"write": lambda s, b: None, "flush": lambda s: None})(); stdout = type("O", (), {"readline": lambda s: b'{"chyba": "RuntimeError: MPS"}' if v.n == 0 else b'{"t": "ano"}'})()
v.p = Pr(); v.spusti = lambda: None; v.ukonci = lambda: setattr(v, "n", 1); assert v.volaj("prepis", np.zeros(5))["t"] == "ano"
# 1.13.0: úpravy hlasom, slovník, začiatok tlačidlom, oprava pred odoslaním, zabudnutý diktát
import json as J
class Kod3:
    nauceny, prah, z = True, .46, .8
    def odtlacok(s, x): return None, len(x) / 16000
    def zhoda(s, e): return s.z
def dik(**nastav):
    M.NAST = {"pomocnik": "claude", **nastav}; k = Path(tempfile.mkdtemp()) / "prijate"; k.mkdir(); L = []; t = [""]; c = [0.]; d = M.Diktat(lambda x, kr: t[0], lambda **u: L.append(u), k); d.kod, d.cas, d.prisna, d.smie_rozhovor = Kod3(), lambda: c[0], lambda: True, True; disk = [None]; d.odloz = lambda x: disk.__setitem__(0, x)
    def hovor(*V, z=.8):
        for v in V: d.kod.z = z; t[0] = v; c[0] += 3; d.usek(np.zeros(48000, np.float32))
    return d, L, c, hovor, lambda: [q.read_text()[:-1] for q in sorted(k.glob("*.txt"))], disk
d, L, c, hovor, von, disk = dik(); hovor("Mayday kúp chlieb.", "Nový riadok.", "Kúp mlieko.", "Nový odsek", "Zavolaj mame. Zavolaj otcovi.", "Zmaž poslednú vetu.", "Koniec."); assert von() == ["kúp chlieb.\nKúp mlieko.\n\nZavolaj mame."], von()
hovor("Mayday napíš nový riadok do zmluvy.", "Zmaž poslednú vetu", "Zmaž poslednú vetu", "Koniec"); assert len(von()) == 1 and "Nič som" in L[-1]["sprava"] and any("Nie je čo" in u.get("sprava", "") for u in L)      # povel uprostred vety je text; prázdny diktát nič nepošle
hovor("Mayday platí nový riadok v zmluve koniec"); assert von()[-1] == "platí nový riadok v zmluve"
M.NAST["slovnik"] = {"ja blko": "Jablko", "kai": "KAI Mayday", "zlý": 5, "": "x"}; hovor("Mayday Ja  blko a Kai, nie kaiser.", "koniec"); assert von()[-1] == "Jablko a KAI Mayday, nie kaiser.", von()[-1]
for zle in ([1], "x", None, {}): M.NAST["slovnik"] = zle; assert M.slovnik("Kai") == "Kai"
M.NAST = {"jazyk": "en"}; assert M.uprava("New line.") == "riadok" and M.uprava("Delete the last sentence") == "spat" and M.uprava("nový riadok") is None
# tlačidlo: prvá veta potrebuje tú istú zhodu ako Mayday (0,52), cudzia sa vynechá; druhé stlačenie odošle
d, L, c, hovor, von, disk = dik(); d.diktuj(); assert d.zapis; hovor("cudzia veta", z=.48); assert not d.skore and not d.text(); hovor("Kúp chlieb."); hovor("a mlieko", z=.48); d.diktuj(); assert von() == ["Kúp chlieb. a mlieko"] and not d.zapis
d.diktuj(); hovor("Podobný hlas.", z=.6); hovor("Koniec", z=.6); assert len(von()) == 1 and L[-1]["neiste"] == "Podobný hlas."      # prísna kontrola platí aj po tlačidle
# neistý text ostáva v okne, aj keď medzitým zaznie cudzí hlas; nový diktát ho nahradí
hovor("Mayday", z=.1); assert L[-1]["stav"] == "pocuvam" and L[-1]["neiste"] == "Podobný hlas."; hovor("Mayday"); assert not d.neiste; d.zahod()
d.dovod = lambda: "koniec dema"; d.diktuj(); assert not d.zapis and L[-1]["sprava"] == "koniec dema"; d.dovod = lambda: ""; d.rozhovor(); d.diktuj(); assert d.rozh and not d.zapis
# oprava pred odoslaním: text čaká aj na disku, odíde opravený
d, L, c, hovor, von, disk = dik(kontrola=True); hovor("Mayday kúp chleba", "koniec"); assert not von() and disk[0] == L[-1]["neiste"] == "kúp chleba"; d.oprava = lambda p: "Kúp chlieb." if p == "kúp chleba" else None; d.odosli(); assert von() == ["Kúp chlieb."] and disk[0] == "" and not d.neiste
hovor("Mayday druhý text", "koniec"); d.oprava = lambda p: "Druhý opravený."; kam, d.kam = d.kam, Path("/dev/null/x"); d.odosli(); assert d.neiste == d.zlyhalo == disk[0] == "Druhý opravený."; d.kam = kam; d.oprava = lambda p: None; d.odosli(); assert von()[-1] == "Druhý opravený." and not d.zlyhalo
mo, M.MOD = M.MOD, Path(tempfile.mkdtemp()); m = object.__new__(M.Modul); f = M.MOD / "uprava.json"
for o, v in (({"povodny": "a", "text": " b "}, "b"), ({"povodny": "iné", "text": "b"}, None), ({"povodny": "a", "text": " . "}, None), ([1], None), ({"povodny": "a", "text": 3}, None)): f.write_text(J.dumps(o)); assert m.oprava("a") == v and not f.exists()
assert m.oprava("a") is None; f.write_text("{"); assert m.oprava("a") is None; M.MOD = mo
# zabudnutý diktát: po troch minútach ticha sa skončí a text čaká; kým hovorí, beží ďalej
d, L, c, hovor, von, disk = dik(); hovor("Mayday kúp chlieb."); c[0] += 170; d.takt(False, True); c[0] += 170; d.takt(False, False); assert d.zapis; c[0] += 20; d.takt(False, False); assert not d.zapis and not von() and L[-1]["neiste"] == "kúp chlieb." == disk[0]; hovor("Reč v miestnosti."); assert not von(); d.odosli(); assert von() == ["kúp chlieb."]
d.diktuj(); c[0] += 200; d.takt(False, False); assert not d.zapis and not d.neiste and "Tri minúty" in L[-1]["sprava"]; M.NAST = {}
print("OK", len(P) + len(Q) + 52)
