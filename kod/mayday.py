"""Mayday: zo zvuku na vstupe (16 kHz, 16 bit, mono) spraví diktát. Všetko beží v tomto počítači, zvuk sa nikam neukladá.
Pred slovom „Mayday“ (na začiatku vety) sa nič nezapisuje. „Koniec“ ako posledné slovo pred odmlkou diktát odošle do prijate/.
Po „Mayday“ sa ozve hláska zvuky/ano.wav; ak ju mikrofón zachytí, z diktátu sa vynechá. Keď v tej chvíli ďalej hovorí, iba cinkne.
Berie iba naučený hlas (hlas.py): cudzí hlas ho nezobudí a z diktátu sa vynechá. SIGHUP = naučiť hlas cez tento mikrofón.
Hlási riadky JSON: {"stav": pripravujem|pocuvam|zapisujem, "text", "sprava", "posledne"}. SIGUSR1 = odošli teraz, SIGUSR2 = zahoď."""
import sys, os, json, re, difflib, hashlib, time, signal, subprocess, unicodedata, threading, queue
from pathlib import Path
import numpy as np
MOD = Path(__file__).resolve().parents[1]      # priečinok modulu, nech sa volá akokoľvek
KOREN = MOD.parent if (MOD.parent / "odpoved").is_dir() else MOD / "data"      # správy ležia vedľa hlasovej časti; samostatná inštalácia má vlastné data/
NAST, _n = None, [0, {}]                   # NAST = pevné nastavenia v testoch
def nast(k, d=None):
    """nastavenia.json: jazyk sk|en, oslovenie, skok, oslovenia [mená], agenti, weby; zmena platí hneď"""
    if NAST is not None: return NAST.get(k, d)
    try:
        p = MOD / "nastavenia.json"; m = p.stat().st_mtime_ns
        if m != _n[0]: _n[1] = json.loads(p.read_text("utf-8")); _n[0] = m
    except (OSError, ValueError): pass
    return _n[1].get(k, d) if isinstance(_n[1], dict) else d
_j = {}
def jaz(k):
    """jazyky/<kód>.json: texty okna, slová a povely pre reč. Ďalší jazyk = ďalší súbor, kód sa nemení."""
    if k not in _j:
        try: _j[k] = json.loads((Path(__file__).resolve().parent / "jazyky" / f"{k}.json").read_text("utf-8")) if re.fullmatch(r"[a-z]{2,3}", k or "") else {}
        except (OSError, ValueError): _j[k] = {}
    return _j[k]
okno_jazyk = lambda: nast("jazyk", "sk")
rec_jazyk = lambda: nast("rec") or okno_jazyk()      # jazyk reči zvlášť; kým ho nezvolí, platí jazyk okna
def rec(k, d=()):
    """slová jazyka reči; čo v jeho súbore chýba, vezme sa z angličtiny. Spúšťacie a koncové slovo sa dá prepísať v nastavenia.json: slova.<kód>.start|koniec"""
    j = rec_jazyk(); v = (nast("slova") or {}).get(j, {}).get(k) if k in ("start", "koniec") else None
    if v: return [v] if isinstance(v, str) else v
    if k in ("koniec_podobne", "samostatne") and (nast("slova") or {}).get(j, {}).get("koniec"): return ()      # platí iba jeho vlastné slovo
    a = jaz(j).get("rec", {}); return a[k] if k in a else d if a else jaz("en").get("rec", {}).get(k, d)
def T(s, *a):
    """text pre okno v zvolenom jazyku, chýbajúci po anglicky; {0} sú doplnené hodnoty"""
    k = okno_jazyk()
    if k != "sk": s = jaz(k).get("texty", {}).get(s) or jaz("en").get("texty", {}).get(s, s)
    for i, x in enumerate(a): s = s.replace("{%d}" % i, str(x))
    return s
PRAH = .3                                  # od akej podobnosti je v úseku naša hláska
SR, RAM = 16000, 480                       # rámec 30 ms
START = {"mayday", "mejdej", "majdaj", "mejday", "majdej", "meday", "maidei", "mejdei", "medzej", "mayde"}
VYMYSLY = re.compile(r"titulky|podnapisy|dakujem za pozornost|za sledovanie|www\.|amara|thanks for watching|subtitles by", re.I)
bez = lambda s: "".join(c for c in unicodedata.normalize("NFD", s.lower()) if c.isalpha())      # bez dĺžňov, mäkčeňov a znamienok, aj v iných písmach
slova = lambda t: [w for w in map(bez, t.split()) if w]

def zaciatky():
    """spúšťacie slová bez medzier; „Mayday“ aj tak, ako ho Whisper prepočuje"""
    Z = {"".join(slova(w)) for w in rec("start", ["Mayday"])}; return Z | START if "mayday" in Z else Z
def po_mayday(t, navyse=()):
    """Text za slovom Mayday, ak je medzi prvými tromi slovami; inak None."""
    s = t.split(); Z = zaciatky() | set(navyse if "mayday" in zaciatky() else ())
    for i in range(min(3, len(s))):
        if bez(s[i]) in Z: return " ".join(s[i + 1:])
        if i + 1 < len(s) and bez(s[i]) + bez(s[i + 1]) in Z: return " ".join(s[i + 2:])

def pred_koncom(t):
    """Text pred koncovým slovom alebo spojením, inak None. Slová zo „samostatne“ platia iba za skončenou vetou („the game is over“ nie je koniec)."""
    s = t.split()
    for k in [*rec("koniec"), *rec("koniec_podobne")]:
        k = slova(k)
        if k and [bez(w) for w in s[-len(k):]] == k: return " ".join(s[:-len(k)])
    if s and bez(s[-1]) in map(bez, rec("samostatne")) and (len(s) == 1 or s[-2][-1] in ".?!"): return " ".join(s[:-1])

def vzorka():
    import wave
    if not (MOD / "zvuky/ano.wav").exists(): return None      # bez vlastnej hlásky iba cinkne
    with wave.open(str(MOD / "zvuky/ano.wav")) as w: x, sr = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768, w.getframerate()
    return np.interp(np.arange(int(len(x) * SR / sr)) * sr / SR, np.arange(len(x)), x)

def podobnost(x, h):
    """Ako veľmi je v prvých 2 s úseku počuť hlásku h: 0 vôbec, 1 presne tá istá vlna."""
    x = np.concatenate([np.zeros(len(h) // 2), x[:2 * SR], np.zeros(len(h) // 2)]).astype(np.float64); n = 1 << (len(x) + len(h)).bit_length()
    k = np.fft.irfft(np.fft.rfft(x, n) * np.conj(np.fft.rfft(h, n)), n)[:len(x) - len(h)]
    e = np.concatenate([[0], np.cumsum(x * x)]); e = (e[len(h):] - e[:-len(h)])[:len(k)]
    return float(np.max(np.abs(k) / np.sqrt((e + 1e-3 * e.max() + 1e-9) * (h @ h))))

def chvost(x):
    """Posledné slovo za krátkou medzerou (0,3 až 1,3 s zvuku), alebo None."""
    n = SR // 50; e = np.sqrt(np.mean(x[:len(x) // n * n].reshape(-1, n) ** 2, axis=1)); h = np.where(e > .08 * np.percentile(e, 95))[0]
    if len(h) < 2: return None
    m = np.where(np.diff(h) > 5)[0]      # medzera nad 0,1 s
    m = [i for i in m if .3 <= (h[-1] - h[i + 1]) * .02 <= 1.3]      # kratší kúsok je iba posledná hláska slova
    return x[max(0, h[m[-1] + 1] - 5) * n:] if m else None

def bez_hlasky(t):
    s = t.split(); A = {"ano", "anno", "hano", "jano", "ani", "ana", "no"}
    if len(s) > 1 and bez(s[0]) + bez(s[1]) in A: return " ".join(s[2:])
    return " ".join(s[1:]) if s and bez(s[0]) in A else t

def povel(t):
    b = bez(t); return next((p for p, V in dict(rec("povely", {})).items() if b and b in map(bez, V)), None)
def uprava(t):
    """riadok | odsek | spat, keď je celý úsek medzi odmlkami iba tento povel; uprostred vety je to obyčajný text"""
    b = bez(t); return next((p for p, V in dict(rec("upravy", {})).items() if b and b in map(bez, V)), None)
def slovnik(t):
    """nastavenia.json: slovnik {čo počuje: čo má napísať}. Celé slová, na veľkosti písmen nezáleží, všetko naraz, takže sa náhrady nereťazia."""
    S = nast("slovnik"); S = {" ".join(k.lower().split()): v for k, v in S.items() if isinstance(v, str) and k.strip()} if isinstance(S, dict) else {}
    if not S: return t
    return re.sub(r"(?<!\w)(?:" + "|".join(r"\s+".join(map(re.escape, k.split())) for k in sorted(S, key=len, reverse=True)) + r")(?!\w)", lambda m: S.get(" ".join(m[0].lower().split()), m[0]), t, flags=re.I)
SUBOROVE = {"zavri_subor", "zavri_vsetky", "precitaj", "stop"}
ZATVARA = {"zavri", "zavri_subor", "zavri_vsetky", "stop"}      # smie aj neistý hlas, nič nespúšťajú

OSLOVENIA = {"klaudia": ("klaudie", "klaudio", "claudia", "klaudi", "klaudija", "klod", "klaud", "klaude", "claude", "cloud", "clod"), "kai": ("kaj", "kay", "khai"), "mayday": tuple(START)}
def oslovil(t):
    """Je v prvých troch alebo posledných dvoch slovách meno agenta?"""
    s = [w for w in map(bez, t.split()) if w]; M = set()
    for m in nast("oslovenia", ["Klaudia", "Kai", "Mayday"]): m = bez(m); M |= {m, *OSLOVENIA.get(m, ())} if m else set()
    return any(w in M or len(w) > 4 and any(len(m) > 4 and difflib.SequenceMatcher(None, w, m).ratio() >= .8 for m in M) for w in s[:3] + s[-2:]) or any(a + b in M for a, b in zip(s[:2], s[1:3]))

def nedokoncena(t):
    """Veta, pri ktorej iba premýšľa („chcel som povedať, že…“): v rozhovore sa na pokračovanie čaká 2,4 s namiesto 1,2 s."""
    t = t.rstrip(); return t.endswith(("...", "…", ",", "-", "–")) or bool(t) and t[-1] not in ".?!" and bez(t.split()[-1]) in set(map(bez, rec("pokracuje")))

def koniec_rozhovoru(t):
    s = slova(t); return any(s[-len(k):] == k for k in map(slova, rec("koniec_rozhovoru")) if k) or rec_jazyk() == "sk" and len(s) > 1 and (s[-2] in {"koniec", *map(bez, rec("koniec_podobne"))} or s[-2].startswith(("skonc", "ukonc"))) and s[-1].startswith("rozhovor")

def uloz(text, kam, pripona=""):
    kam.mkdir(parents=True, exist_ok=True); n = time.strftime("%Y%m%d_%H%M%S") + f"_{time.time_ns() % 10**9:09d}"
    d = kam / f".{n}.cast"; d.write_text(text + "\n", encoding="utf-8"); c = kam / f"{n}{pripona}.txt"; d.rename(c); return c

def samostatna(): return KOREN == MOD / "data"      # inštalácia z balíka, bez hlasovej časti a jej agentov
def pomocnik():
    """claude | chatgpt | schranka. V samostatnej inštalácii je bez voľby schránka: priečinok bez agenta nikto nečíta."""
    p = nast("pomocnik"); return p if p in ("claude", "chatgpt", "schranka") else "schranka" if samostatna() else "claude"
def chatgpt(): return pomocnik() == "chatgpt"
def skopiruj(t): subprocess.run(["/usr/bin/pbcopy"], input=t.encode(), check=True, env={**os.environ, "LC_CTYPE": "UTF-8"}, timeout=5)
def do_chatgpt(t):
    """Text sa skopíruje a otvorí sa ChatGPT; vloží ho až človek cez ⌘V, aby neskončil v inom okne. Do prijate/ vtedy nejde, Claude ho nedostane."""
    skopiruj(t)
    try: return subprocess.run(["/usr/bin/open", "-a", "ChatGPT"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15).returncode == 0
    except (OSError, subprocess.SubprocessError): return False      # text už v schránke je
def odovzdaj(t, kam, pripona=""):
    """Odovzdá diktát zvolenému pomocníkovi a vráti správu pre okno."""
    if pomocnik() == "claude" or kam.name == "diktaty":      # diktaty/ = Windows, do schránky dáva text okno
        uloz(t, kam, pripona); n = len(list(kam.glob("*.txt"))) if kam.name == "prijate" and samostatna() else 0
        return T("Hotovo, odoslané.") + (" " + T("V priečinku čaká {0} textov. Bez nastaveného agenta ich Claude nedostane.", n) if n > 3 else "")
    try:
        if pomocnik() == "schranka": skopiruj(t); return T("Skopírované. Klikni, kam text patrí, a stlač ⌘V.")
        return T("Skopírované. V ChatGPT stlač ⌘V.") if do_chatgpt(t) else T("Skopírované. ChatGPT sa neotvoril, vlož text cez ⌘V.")
    except subprocess.SubprocessError as e: raise OSError(str(e)) from e

ODOSLI = .65                               # prísna kontrola: pod touto zhodou sa nič neodošle bez kliknutia; 1. 1. 2027 mal iný človek 0,60
def sucet(p):
    try: return hashlib.sha256(p.read_bytes()).hexdigest()
    except OSError: return "-"
def podpis_beznej(): return "bezna " + hashlib.sha256(("bezna " + sucet(MOD / "hlas/zive.npz")).encode()).hexdigest()
def vzor_sedi():
    """Súčet chráni pred náhodnou zmenou alebo výmenou vzoru, nie pred programom, ktorý ho vie prepočítať."""
    try: return (MOD / "hlas/zive.sha256").read_text().strip() == sucet(MOD / "hlas/zive.npz")
    except OSError: return not (MOD / "hlas/zive.npz").exists()
def prisna():
    """Voľnejšia platí, iba keď ju zapísalo okno a hlasový vzor sa odvtedy nezmenil. Chýbajúci, prepísaný alebo starý zápis = prísna."""
    try: return (MOD / "hlas/kontrola.txt").read_text().strip() != podpis_beznej() or not vzor_sedi()
    except (OSError, ValueError): return True
def nastav_prisnu(z): p = MOD / "hlas/kontrola.txt"; p.parent.mkdir(parents=True, exist_ok=True); p.write_text("prisna" if z else podpis_beznej(), "utf-8")

def uprac(kde=(), teraz=None):
    """Zmaže texty rozhovorov staršie ako zvolený počet dní. Iba tie, čo vznikli po zapnutí voľby (mazat_od); predvolene vypnuté."""
    dni, od = nast("mazat_dni", 0), str(nast("mazat_od", "")); n = 0
    if type(dni) is not int or dni < 1 or not re.fullmatch(r"\d{8}_\d{6}", od): return 0
    hranica = time.strftime("%Y%m%d_%H%M%S", time.localtime((teraz or time.time()) - dni * 86400))
    for d in (KOREN / "vybavene", *kde):      # prijate/ iba v samostatnej inštalácii, inde tam texty ešte čakajú na agenta
        for p in d.glob("*.txt"):
            if re.match(r"\d{8}_\d{6}", p.name) and od <= p.name[:15] < hranica and not p.is_symlink(): p.unlink(missing_ok=True); n += 1
    return n

ZABUDNUTY = 180                            # po koľkých sekundách ticha sa diktát bez slova koniec skončí sám
UCENIE = 25                                # koľko sekúnd jeho reči treba na naučenie hlasu

class Diktat:
    """prepis(zvuk, kratky) -> text; hlas(**udaje) = správa oknu."""
    def __init__(self, prepis, hlas, kam):
        self.oprava = lambda t: None; self.zlyhalo, self.odloz, self.von = "", lambda t: None, hlas      # text, ktorý sa nepodarilo odoslať: ostáva v okne aj na disku, kým ho nepošle alebo nezahodí
        self.prepis, self.hlas, self.kam, self.zapis, self.kusy, self.ozvi, self.hotovo = prepis, self.povedz, kam, False, [], lambda: "ano", lambda: "hotovo"; self.kod, self.E, self.vyn = None, None, 0; self.neiste, self.skore, self.prisna = "", [], prisna; self.smie_rozhovor, self.rozh, self.cas = False, None, time.time; self.volno, self.osl, self.iba_moment, self.subor = 0, False, lambda: False, lambda p: False; self.dovod = lambda: ""      # kod = hlas.Hlas; None iba v testoch bez modelu; rozh = None | rozhovor | premyslam | hovori
    def povedz(self, **u):
        if "stav" in u and "neiste" not in u and self.neiste and (self.zlyhalo == self.neiste or u["stav"] == "pocuvam"): u["neiste"] = self.neiste      # okno pri zmene stavu neposlaný text skryje
        self.von(**u)
    def nesmie(self): self.hlas(stav="pocuvam", sprava=self.dovod(), zvuk="Funk")      # dovod() = prázdne, alebo prečo sa nediktuje (skončené demo či licencia)
    def cudzi_zatial(self): return self.kod is not None and not self.kod.nauceny      # hlas ešte nepozná: nič sa neodošle bez kliknutia
    def neslo(self, t, e):
        """Odoslanie zlyhalo: text sa nestratí a dá sa poslať znova tlačidlom."""
        self.nechaj(t, T("Neuložilo sa: {0}", e) + " " + T("Text ostal tu, skús Poslať znova."), "Basso")
    def nechaj(self, t, sprava, zvuk):
        """Text ostane v okne aj na disku, kým ho človek nepošle alebo nezahodí."""
        t = t if not self.zlyhalo or self.zlyhalo == t else self.zlyhalo + "\n" + t; self.neiste = self.zlyhalo = t
        try: self.odloz(t)
        except OSError: pass
        self.hlas(**({} if self.rozh else {"stav": "pocuvam", "text": ""}), neiste=t, sprava=sprava, zvuk=zvuk)
    def vybav(self):
        """neistý alebo neposlaný text je odoslaný či zahodený"""
        if self.zlyhalo and self.zlyhalo == self.neiste:
            self.zlyhalo = ""
            try: self.odloz("")
            except OSError: pass
        self.neiste = self.zlyhalo      # starší neposlaný text sa znova ukáže
    def zlyhal_usek(self):
        """Prepis jednej vety zlyhal. Čo už je zapísané, ostáva a dá sa odoslať aj bez modelu."""
        pise = self.zapis or self.rozh or self.E is not None
        self.hlas(sprava=T("Túto vetu sa nepodarilo prepísať, povedz ju znova.") + (" " + T("Predošlý text ostal.") if self.zapis and self.text() else ""), **({"zvuk": "Basso"} if pise else {}))
    def koniec_za_vetou(self, x, t):
        """„koniec“ hneď za vetou sa prepíše aj ako „Koni“: podobné posledné slovo si vypočuje ešte raz samo. Vráti text pred ním, alebo None."""
        s = t.split()
        if rec_jazyk() != "sk" or "koniec" not in rec("koniec"): return None
        if len(s) < 2 or difflib.SequenceMatcher(None, bez(s[-1]), "koniec").ratio() < .6: return None
        if s[-2][-1] in ".?!" or bez(s[-1]) == "konek": return " ".join(s[:-1])      # „… vetu. Koni.“: samostatné slovo nie je veta
        c = chvost(x); k = None if c is None else pred_koncom(self.prepis(c, True))
        if k is None or re.search(r"\w", k): k = pred_koncom(self.prepis(x, True))      # bez jasnej medzery rozhodne celý úsek s nápovedou
        return " ".join(s[:-1]) if k is not None else None
    def surovy(self): return re.sub(r" *\n *", "\n", " ".join(self.kusy)).strip(" ,;:-–\n")
    def text(self): return slovnik(self.surovy())
    def pridaj(self, t):
        """Kus diktátu, alebo povel na úpravu. Vráti správu pre okno."""
        p = uprava(t)
        if p is None: self.kusy.append(" ".join(t.split())); return ""
        if p != "spat": self.kusy.append("\n" if p == "riadok" else "\n\n"); return T("Nový riadok.") if p == "riadok" else T("Nový odsek.")
        s = self.surovy(); i = max([m.end() for m in re.finditer(r"[.?!…]\s+|\n+", s)], default=0); self.kusy = [s[:i]]; return T("Zmazané: {0}", s[i:]) if s else T("Nie je čo zmazať.")
    def diktuj(self):
        """Tlačidlo alebo klávesová skratka: začne diktát bez slova Mayday, druhé stlačenie ho odošle. Prvá veta musí hlasom sedieť rovnako prísne ako Mayday."""
        if self.zapis: return self.odosli()
        if self.rozh or self.E is not None: return
        if self.dovod(): return self.nesmie()
        self.zapis, self.kusy, self.skore, self.vyn, self.neiste, self.naposledy = True, [], [], 0, self.zlyhalo, self.cas(); self.hlas(stav="zapisujem", text="", sprava="", zvuk=self.ozvi())
    def moj(self, x, prisne=False):
        """Je to jeho hlas? Zároveň povie oknu, ako veľmi sedí. prisne = začiatok diktátu a každá veta v rozhovore: pri 0,46 prešiel pri skúške iný človek (0,47)."""
        self.z, self.s = 1, len(x) / SR
        if self.kod is None or not self.kod.nauceny: return True
        e, s = self.kod.odtlacok(x); z, p = self.kod.zhoda(e), max(self.kod.prah, .52) - (.04 if s < 1.2 else 0) if prisne else self.kod.prah - (.06 if s < 1.2 else 0); self.z, self.s = z, s; ok = z >= p      # krátke slovo nesie menej hlasu
        print(time.strftime("%H:%M:%S"), f"hlas: zhoda {z:.2f}, prah {p:.2f}, {'jeho' if ok else 'neistý' if z >= .4 else 'cudzí'}, prísna {'áno' if self.prisna() else 'nie'}{self.tien(x, z, s)}", file=sys.stderr, flush=True); self.hlas(zhoda=round(z, 2), sedi=bool(ok and not (self.prisna() and z < ODOSLI - (.04 if len(x) / SR < 1.2 else 0)))); return ok
    def tien(self, x, z, s):
        try: return self.kod.tien(x, z, s) if hasattr(self.kod, "tien") else ""
        except Exception as e: return f", ecapa chyba {e}"
    def nauc(self):
        if self.zapis or self.rozh or self.kod is None: return
        if not getattr(self.kod, "moze", True): return self.hlas(stav="pocuvam", sprava=T("Chýba model na rozoznanie hlasu, každý diktát potvrdíš tlačidlom Poslať."))
        self.E, self.Et, self.dl = [], [], 0.; self.hlas(stav="ucim", text=T("Rozprávaj asi pol minúty čokoľvek, normálnym hlasom. Povedz pri tom párkrát aj {0} a {1}.", *zk()), sprava=T("Mám {0} z {1} s", 0, UCENIE))
    def ucenie(self, x):
        from hlas import orez
        y = orez(x); s = len(y) / SR; t = self.prepis(x, len(x) < 2.2 * SR)
        print(f"učenie: úsek {s:.1f} s, slov {len(t.split())}", file=sys.stderr, flush=True)
        if s < .5 or not re.search(r"\w", t): return
        for k in np.array_split(y, max(1, round(s / 3))): self.E.append(self.kod.odtlacok(k)[0]); self.Et += [e for e in [self.kod.ecapa(k) if hasattr(self.kod, "ecapa") else None] if e is not None]      # vzorky asi po 3 s
        self.dl += s
        if self.dl < UCENIE or len(self.E) < 5: return self.hlas(stav="ucim", sprava=T("Mám {0} z {1} s", int(min(self.dl, UCENIE)), UCENIE), zvuk="Tink")
        E, self.E = self.E, None; j = self.kod.uc(E)
        if j and len(self.Et) >= 5: self.kod.t, self.kod.tn = None, 0; self.kod.uloz_tien(self.Et); self.kod.tn = max(8, self.kod.tn)
        print("učenie hlasu, podobnosť vzoriek", np.round(getattr(self.kod, "vzorky", 0), 2), file=sys.stderr, flush=True)
        self.hlas(stav="pocuvam", text="", sprava=T("Hlas som sa naučil. Teraz povedz {0}.", zk()[0]) if j else T("Vzorky sa na seba málo podobali, učenie neplatí. Skús to v tichu znova."), zvuk="Glass" if j else "Basso")
    def rozhovor(self):
        """Začne alebo skončí rozhovor: veta sa odošle sama po tichu, po odpovedi sa počúva ďalej bez Mayday."""
        if self.rozh: return self.skonci_rozhovor(T("Rozhovor sa skončil."))
        if not self.smie_rozhovor or self.zapis or self.E is not None: return
        if self.dovod(): return self.nesmie()
        if pomocnik() != "claude": return self.hlas(stav="pocuvam", sprava=T("Rozhovor vie zatiaľ iba Claude. Pomocníka zmeníš v Nastaveniach."), zvuk="Funk")
        self.neiste = self.zlyhalo; self.rozh, self.kusy, self.naposledy = "rozhovor", [], self.cas(); self.volno, self.osl = self.cas() + 20, False; self.hlas(stav="rozhovor", text="", sprava=T("Hovor, po krátkom tichu sa veta odošle sama."), zvuk=self.ozvi())
    def skonci_rozhovor(self, sprava): self.rozh, self.kusy, self.neiste = None, [], self.zlyhalo; self.hlas(stav="pocuvam", text="", sprava=sprava, zvuk="Glass")
    def rec(self, x, hlaska, dalej):
        """úsek reči v rozhovore; dalej = ešte hovorí, úsek sa iba rozdelil pre dĺžku"""
        zac = self.cas() - len(x) / SR; ok = self.moj(x, True); t = self.prepis(x, False) if ok or self.z >= .4 else ""; t = bez_hlasky(t) if hlaska else t
        p = povel(t); p = p if p not in SUBOROVE or self.subor(p) else None      # bez otvoreného súboru je „prečítaj to“ bežná veta pre Clauda
        if self.z < .6 and bez(t) in map(bez, rec("z_ticha")): return      # Whisper si to vymýšľa zo šumu
        if koniec_rozhovoru(t) or (len(x) < 3 * SR and re.search(r"\w", t) and koniec_rozhovoru(self.prepis(x, True))): return self.skonci_rozhovor(T("Rozhovor sa skončil."))
        if ok and not self.kusy and not dalej and p and p not in ZATVARA and self.prisna() and self.z < ODOSLI - (.04 if self.s < 1.2 else 0):
            return self.hlas(sprava=T("Nie som si istý, že hovoríš ty. Použi tlačidlo v okne."), zvuk="Funk")      # iba zatváranie a „koniec rozhovoru“ smie aj neistý hlas
        if ok and not self.kusy and not dalej and p: self.naposledy = self.cas(); return self.hlas(okno=p, zvuk="Tink")      # povel pre okno, Claudovi sa neposiela
        if nast("oslovenie", False) and re.search(r"\w", t) and not self.osl:      # reči v miestnosti: bez oslovenia iba krátko po odpovedi
            if zac > self.volno and not oslovil(t): return self.hlas(sprava=T("Nebolo to pre mňa, nič som neposlal. Začni oslovením."))
            self.osl = dalej
        elif not dalej: self.osl = False
        if self.cudzi_zatial() or self.prisna() and self.z < ODOSLI - (.04 if self.s < 1.2 else 0): ok = False
        if not ok:      # neistý hlas sa nikdy neodošle sám
            if re.search(r"\w", t): self.neiste = t; self.hlas(neiste=t, sprava=T("Tvoj hlas ešte nepoznám. Ak si to ty, klikni Poslať.") if self.cudzi_zatial() else T("Nie som si istý, že hovoríš ty. Povedz to znova, alebo klikni Poslať."), zvuk="Funk")
            t = ""
        volal = False
        while not self.kusy and (z := po_mayday(t)) is not None: t, volal = z, True      # „Mayday“ zo zvyku: bez ďalšieho textu iba odpovie „Áno?“
        if volal and not re.search(r"\w", t): self.naposledy = self.cas(); return self.hlas(zvuk=self.ozvi())
        k = pred_koncom(t); k = self.koniec_za_vetou(x, t) if k is None else k; self.kusy.append(" ".join((t if k is None else k).split()))      # „koniec“ zo zvyku sa vynechá
        if dalej: return
        t = self.text(); self.kusy = []; povedal = k is not None
        if not re.search(r"\w", t): return
        self.naposledy = self.cas()
        try: uloz(t, self.kam, "_rozhovor"); self.rozh, self.odoslane = "premyslam", self.cas(); self.cink = self.odoslane; self.hlas(stav="premyslam", text="", sprava=T("Hotovo, odoslané.") if povedal else "", posledne=t, zvuk=self.hotovo() if povedal else "Tink")
        except OSError as e: self.neslo(t, e)
    def takt(self, hovori, prave_hovori):
        """volá sa niekoľkokrát za sekundu: prechody počúvam, premýšľam, Claude hovorí; vráti čas čakania, keď odpoveď začala"""
        c = self.cas()
        if self.zapis:
            if hovori or prave_hovori: self.naposledy = c
            elif c - self.naposledy > ZABUDNUTY:      # zabudol povedať koniec: ďalšia reč v miestnosti sa už nezapíše, text sa nestratí
                t = self.text(); self.zapis, self.kusy = False, []; s = T("Tri minúty bolo ticho, diktát sa skončil.")
                self.nechaj(t, s + " " + T("Text čaká, pošli ho tlačidlom."), "Funk") if re.search(r"\w", t) else self.hlas(stav="pocuvam", text="", sprava=s, zvuk="Funk")
        if not self.rozh: return
        if self.rozh == "rozhovor" and not self.kusy and not prave_hovori and self.dovod(): return self.skonci_rozhovor(self.dovod())      # licencia sa skončila počas rozhovoru; vyslovená veta ešte odíde
        if hovori or prave_hovori: self.naposledy = c
        if hovori and self.rozh != "hovori":
            z = c - self.odoslane if self.rozh == "premyslam" and not self.iba_moment() else None; self.rozh = "hovori"; self.hlas(stav="hovori", sprava=""); return z
        if not hovori and self.rozh == "hovori" and self.iba_moment(): self.rozh, self.cink = "premyslam", c; self.hlas(stav="premyslam", sprava="")      # „Moment, pozerám.“ nie je odpoveď
        elif not hovori and self.rozh == "hovori": self.rozh, self.volno = "rozhovor", c + 12; self.hlas(stav="rozhovor", sprava="")
        elif self.rozh == "premyslam" and c - self.odoslane > 60: self.rozh, self.naposledy, self.volno = "rozhovor", c, c + 12; self.hlas(stav="rozhovor", sprava=T("Odpoveď neprišla do minúty. Počúvam ďalej."))
        elif self.rozh == "premyslam" and not prave_hovori and c - self.cink > 4: self.cink = c; self.hlas(zvuk="Pop")      # počas čakania tiché znamenie, že pracuje
        elif self.rozh == "rozhovor" and c - self.naposledy > 120: self.skonci_rozhovor(T("Dve minúty bolo ticho, rozhovor sa skončil."))
    def usek(self, x, hlaska=False, dalej=False):
        """hlaska = v tomto úseku znie naša hláska z reproduktora."""
        if self.E is not None: return self.ucenie(x)
        if hlaska and len(x) < 1.6 * SR: return      # iba samotná hláska a ticho okolo nej
        if self.rozh: return self.rec(x, hlaska, dalej)
        kr = len(x) < 2.2 * SR; cisty = (lambda t: bez_hlasky(t)) if hlaska else (lambda t: t)
        if not self.zapis:
            z = po_mayday(self.prepis(x[:int(2.2 * SR)], True))                      # mimo diktátu sa číta iba začiatok vety
            if z is None: return
            if not self.moj(x, True): return self.hlas(stav="pocuvam", sprava=T("Povedal to cudzí alebo neistý hlas, nereagujem."))
            if self.dovod(): return self.nesmie()      # iba začiatok: rozpísaný diktát sa vždy dokončí
            self.vyn = 0
            if not kr or z:                                                          # presnejší text je bez nápovedy; ak v ňom Mayday nie je, platí ten s nápovedou
                p = po_mayday(self.prepis(x, False), {"medley", "medlej"})
                if p is None and not kr: p = po_mayday(self.prepis(x, True))
                z = z if p is None or (kr and pred_koncom(z) is not None and pred_koncom(p) is None) else p
            if self.smie_rozhovor and len(z.split()) < 4 and any(bez(w).startswith(tuple(map(bez, rec("rozhovor")))) for w in z.split()): return self.rozhovor()      # „Mayday, rozhovor“
            self.neiste = self.zlyhalo; self.zapis, self.kusy, self.skore, self.naposledy = True, [], [(self.z, self.s)], self.cas(); k = pred_koncom(z)
            self.hlas(stav="zapisujem", text="", sprava="", **({"zvuk": self.ozvi()} if k is None else {}))
        elif not self.moj(x, not self.skore):      # po spustení tlačidlom je prvá veta tá, ktorá rozhoduje
            self.vyn += 1; return self.hlas(stav="zapisujem", sprava=T("Cudzí hlas som vynechal."))
        else:
            self.naposledy = self.cas(); self.skore.append((self.z, self.s)); z = cisty(self.prepis(x, False)); k = pred_koncom(z)
            if k is None and kr: k = pred_koncom(cisty(self.prepis(x, True))); k = k if k is None else " ".join(z.split()[:len(k.split())])
            if k is None: k = self.koniec_za_vetou(x, z)
        s = self.pridaj(z if k is None else k)
        print(f"diktát: {len(x)/SR:.1f} s, slov {len(z.split())}, koniec {'áno' if k is not None else 'nie'}", file=sys.stderr, flush=True)
        if k is not None: self.odosli(False)
        else: self.hlas(stav="zapisujem", text=self.text(), **({"sprava": s, "zvuk": "Tink"} if s else {}))
    def opraveny(self):
        """text, ktorý človek pred kliknutím na Poslať opravil v okne"""
        n = self.oprava(self.neiste) if self.neiste else None
        if n: self.zlyhalo, self.neiste = n if self.zlyhalo == self.neiste else self.zlyhalo, n
        return self.neiste
    def odosli(self, kliknute=True):
        if self.rozh:      # potvrdil tlačidlom vetu s neistým hlasom
            t = self.opraveny()
            if t:
                try: uloz(t, self.kam, "_rozhovor_potvrdene")
                except OSError as e: return self.neslo(t, e)
                self.vybav(); self.rozh, self.odoslane = "premyslam", self.cas(); self.cink = self.naposledy = self.odoslane; self.hlas(stav="premyslam", neiste=self.neiste, sprava="", posledne=t, zvuk="Tink")
            return
        if not self.zapis:
            t = self.opraveny() if kliknute else ""
            if t:
                try: s = odovzdaj(t, self.kam, "_potvrdene")
                except OSError as e: return self.neslo(t, e)
                self.vybav(); self.hlas(stav="pocuvam", neiste=self.neiste, sprava=s, posledne=t, zvuk="Glass")
            return
        t = self.text(); self.zapis, self.kusy = False, []; z = sum(a * b for a, b in self.skore) / max(.01, sum(b for _, b in self.skore))
        cudzi = any(a < .57 and b >= 2.5 for a, b in self.skore)      # dlhší úsek iného človeka sa nesmie schovať v diktáte majiteľa; pri skúške mal iný človek 0,50 až 0,54
        if not kliknute and self.cudzi_zatial() and re.search(r"\w", t): self.neiste = t; return self.hlas(stav="pocuvam", text="", neiste=t, sprava=T("Tvoj hlas ešte nepoznám. Ak si to ty, klikni Poslať."), zvuk="Funk")
        if not kliknute and self.prisna() and (z < ODOSLI or cudzi) and re.search(r"\w", t):
            self.neiste = t; print(f"diktát nepotvrdený, zhoda spolu {z:.2f}{', v ňom neistý úsek' if cudzi else ''}", file=sys.stderr, flush=True)
            return self.hlas(stav="pocuvam", text="", neiste=t, sprava=T("Nie som si istý, že hovoríš ty. Ak áno, klikni Poslať."), zvuk="Funk")
        if not re.search(r"\w", t): return self.hlas(stav="pocuvam", text="", sprava=T("Nič som nezapísal."), zvuk="Funk")
        if nast("kontrola", False) and self.kam.name != "diktaty": return self.nechaj(t, T("Prečítaj si text, oprav ho a klikni Poslať."), "Glass")      # Windows má vlastné okno bez opráv
        try: s = odovzdaj(t, self.kam); self.hlas(stav="pocuvam", text="", sprava=s + (" " + T("Vynechané úseky s cudzím hlasom: {0}.", self.vyn) if self.vyn else ""), posledne=t, zvuk=self.hotovo())
        except OSError as e: self.neslo(t, e)
    def zahod(self):
        if self.rozh: return self.rozhovor()
        if self.E is not None: self.E = None; return self.hlas(stav="pocuvam", text="", sprava=T("Učenie zrušené.") + ("" if self.kod.nauceny else " " + T("Kým ho nespoznám, každý diktát potvrdíš tlačidlom Poslať.")))
        if self.zapis: self.zapis, self.kusy = False, []; self.hlas(stav="pocuvam", text="", sprava=T("Zahodené, nič sa neodoslalo.")); return
        if self.neiste: self.vybav(); self.hlas(stav="pocuvam", neiste=self.neiste, sprava=T("Zahodené, nič sa neodoslalo."))

class Vety:
    """Delí prúd zvuku na úseky reči podľa hlasitosti nad šumom miestnosti."""
    def __init__(self, ticho=0.6, najviac=25): self.sum, self.buf, self.rec, self.hluche, self.pred, self.dalej, self.skus = 60.0, [], 0, 0, [], False, None; self.t, self.n = int(ticho / .03), int(najviac / .03)
    def ramec(self, r):
        e = float(np.sqrt(np.mean(r.astype(np.float32) ** 2))); self.e = e; hovori = e > max(3.0 * self.sum, 45)
        self.sum = min(self.sum * 1.004, 2000) if e > self.sum else self.sum * .9 + e * .1
        if not self.buf:
            self.pred = (self.pred + [r])[-10:]
            if hovori: self.buf, self.rec, self.hluche = list(self.pred), 1, 0
            return None
        self.buf.append(r); self.rec += hovori; self.hluche = 0 if hovori else self.hluche + 1
        if hovori: self.skus = None
        elif self.hluche == 10 and self.rec >= 7: self.skus = np.concatenate(self.buf).astype(np.float32) / 32768      # asi dohovoril, prepis môže začať skôr, než to je isté
        if self.hluche >= self.t or len(self.buf) >= self.n:
            return self.uzavri()
    def uzavri(self):
        if not self.buf: return None
        self.dalej = self.hluche < self.t and len(self.buf) >= self.n; x, ok, s = np.concatenate(self.buf), self.rec >= 7, self.skus; self.buf, self.pred, self.skus = [], [], None
        return None if not ok else x.astype(np.float32) / 32768 if s is None else s

zk = lambda: (rec("start", ["Mayday"])[0], rec("koniec")[0])
def napoveda():
    j = rec_jazyk(); return rec("napoveda") if not (nast("slova") or {}).get(j) and jaz(j).get("rec") else f'{rec("start", ["Mayday"])[0]}. {rec("koniec")[0]}.'
def nahraj(z):
    """Na čipe Apple sa váhy čítajú rovno zo súboru, bez druhej kópie v pamäti. Keď to nová verzia knižnice nedovolí, pôvodnou cestou."""
    import torch, whisper
    p = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "whisper/large-v3-turbo.pt"
    if z == "mps" and p.exists():
        riedke = torch.Tensor.to_sparse
        try:
            c = torch.load(p, map_location="cpu", mmap=True, weights_only=True); torch.Tensor.to_sparse = lambda s, *a, **k: s
            with torch.device("meta"): m = whisper.model.Whisper(whisper.model.ModelDimensions(**c["dims"]))
            m.load_state_dict({k: v.half().to(z) for k, v in c["model_state_dict"].items()}, assign=True, strict=False); n = c["dims"]["n_text_ctx"]
            m.decoder.register_buffer("mask", torch.full((n, n), -np.inf).triu_(1).half().to(z), persistent=False); m.register_buffer("alignment_heads", None, persistent=False)
            if not [k for k, v in (*m.named_parameters(), *m.named_buffers()) if v.is_meta]: return m.eval()
        except Exception as e: print("úsporné nahratie nejde:", type(e).__name__, file=sys.stderr, flush=True)
        finally: torch.Tensor.to_sparse = riedke
    m = whisper.load_model("large-v3-turbo", device="cpu"); return m.half().to(z) if z != "cpu" else m
def whisper_prepis():
    import torch, whisper
    from whisper.audio import log_mel_spectrogram, pad_or_trim
    z = "cuda" if torch.cuda.is_available() else "mps" if torch.backends.mps.is_available() else "cpu"; m = nahraj(z)
    def prepis(x, kratky):
        x = x * min(20, .5 / max(float(np.abs(x).max()), 1e-4))
        r = whisper.decode(m, log_mel_spectrogram(pad_or_trim(torch.from_numpy(x)), 128).to(z).to(next(m.parameters()).dtype),
            whisper.DecodingOptions(language=rec_jazyk() if rec_jazyk() in whisper.tokenizer.LANGUAGES else "en", without_timestamps=True, fp16=z != "cpu", temperature=0, prompt=napoveda() if kratky else None, sample_len=min(220, int(12 + len(x) / SR * 11))))
        t = r.text.strip(); return "" if r.avg_logprob < -1 or VYMYSLY.search(unicodedata.normalize("NFD", t).encode("ascii", "ignore").decode()) else t
    import hlas as h; prepis.zar = z; prepis.hlas = h.Hlas(m.encoder, z); prepis.hlas.odtlacok(np.random.default_rng(0).normal(0, .1, SR)); prepis(np.zeros(SR, np.float32), True); return prepis

class Vzdialeny:
    """Prepis a odtlačok hlasu v samostatnom procese (kod/model.py). Po tichu sa ukončí a pamäť sa vráti, pri ďalšej reči sa spustí znova; zvuk medzitým čaká v rade."""
    def __init__(self, sprava=lambda s: None):
        import hlas as h; S = self
        class Hlas(h.Hlas):
            def odtlacok(self, x): o = S.volaj("odtlacok", x); return np.array(o["e"], np.float32), o["s"]
            def ecapa(self, x): e = S.volaj("ecapa", x)["e"]; return None if e is None else np.array(e, np.float32)
        self.p, self.zamok, self.sprava, self.naposledy, self.pripraveny = None, threading.RLock(), sprava, time.time(), False; self.hlas = Hlas(None, None); self.volaj("prepis", np.zeros(SR, np.float32), kratky=True)
    def bdie(self): return self.p is not None and self.p.poll() is None
    def spusti(self):
        with self.zamok:
            if not self.bdie(): self.pripraveny = False; self.p = subprocess.Popen([sys.executable, "-B", str(Path(__file__).resolve().parent / "model.py")], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
    def zobud(self):
        """volá sa zo zvukového vlákna hneď pri prvom hlase; nesmie čakať"""
        if not self.bdie() and self.zamok.acquire(blocking=False):
            try: self.spusti()
            except OSError: pass      # skúsi to ešte volaj(); zvukové vlákno nesmie skončiť
            finally: self.zamok.release()
    def volaj(self, co, x, **q):
        x = np.asarray(x, np.float32)
        with self.zamok:
            for pokus in (0, 1):
                try:
                    self.spusti()
                    if not self.pripraveny:
                        t = time.time(); self.sprava(True)
                        if not self.p.stdout.readline(): raise OSError("model sa nespustil")
                        self.pripraveny = True; self.sprava(False); print(time.strftime("%H:%M:%S"), f"model nahratý za {time.time() - t:.1f} s", file=sys.stderr, flush=True)
                    self.p.stdin.write(json.dumps({"co": co, "n": len(x), "nast": NAST, **q}).encode() + b"\n" + x.tobytes()); self.p.stdin.flush(); r = self.p.stdout.readline()
                    if not r: raise OSError("model sa zastavil")
                    o = json.loads(r); self.naposledy = time.time()
                    if "chyba" in o: raise RuntimeError(o["chyba"])
                    return o
                except (OSError, ValueError, RuntimeError):      # aj nedostatok pamäte: nový proces začne s čistou
                    self.ukonci()
                    if pokus: raise
    def __call__(self, x, kratky): return self.volaj("prepis", x, kratky=bool(kratky))["t"]
    def ukonci(self):
        with self.zamok:
            p, self.p, self.pripraveny = self.p, None, False
            if p is None: return
            try: p.stdin.close()
            except OSError: pass
            try: p.wait(3)
            except subprocess.TimeoutExpired: p.kill(); p.wait()
            p.stdout.close()
    def spi(self):
        """po zvolenom počte minút bez reči (spanok_min, 0 = nikdy)"""
        try: m = float(nast("spanok_min", 15))
        except (TypeError, ValueError): m = 15
        if m > 0 and self.bdie() and self.pripraveny and time.time() - self.naposledy > m * 60: self.ukonci(); return True
        return False

def hovori_claude():
    """Keď Claude práve hovorí z reproduktora, nepočúvame, aby sa nezapísala jeho odpoveď."""
    for z in (KOREN / "hovori.lock", MOD / "hra.lock"):      # druhý: v okne hrá zvuková ukážka alebo video
        try: os.kill(int(z.read_text().split()[0]), 0); return True
        except (OSError, ValueError, IndexError): pass
    return False

def hovori_agent():
    """zámok drží hlasník, nie prehrávač filmu"""
    try: return (KOREN / "hovori.lock").read_text().split()[0] == (KOREN / "odpoved/hlasnik.pid").read_text().split()[0]
    except (OSError, IndexError): return False
def iba_moment():
    """posledné, čo zaznelo, je „Moment, pozerám.“ a skutočná odpoveď ešte len príde"""
    try:
        with open(KOREN / "odpoved/odpovede.jsonl", "rb") as f: f.seek(max(0, f.seek(0, 2) - 4000)); return json.loads(f.read().splitlines()[-1])["text"].startswith("Moment, ")
    except (OSError, ValueError, IndexError, KeyError, AttributeError): return False
def subor(p):
    """okno má otvorený textový súbor; „stop“ patrí oknu, iba kým číta nahlas"""
    try: a, b = (MOD / "citanie.lock").read_text().split(); os.kill(int(a), 0); return p != "stop" or b == "cita"
    except (OSError, ValueError): return False
def umlc(): subprocess.Popen([sys.executable, str(KOREN / "odpoved/povedz_odpoved.py"), "stop"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
SKOK = .5

class Modul:
    """Spoločné jadro pre Mac aj Windows: ramec() dostáva zvuk z mikrofónu, slucka() prepisuje, prikaz() = diktuj | odosli | zahod | nauc | rozhovor | koniec."""
    def __init__(self, P0, hlas, kam, hovori=lambda: False, denn=lambda *a: None, ladenie=False, agent=lambda: False, stop=None, lic=None):
        """agent() = hovorí práve agent (nie film); stop() ho umlčí. Bez stop sa do reči skočiť nedá."""
        self.agent, self.stop, self.sk, self.skn, self.skz, self.skoc_od = agent, stop, [], 0, 0, 0
        self.hlas, self.hovori, self.denn, self.lad = hlas, hovori, denn, ladenie; self.f, self.v, self.h, self.okno = queue.Queue(), Vety(), vzorka(), [0, 0]; self.do = self.zac = 0; self.U = []; self.pam, self.konci, self.nedok = {}, None, None
        def P(x, kr):
            if self.pam.get("x") is x and kr in self.pam: return self.pam[kr]
            t = P0(x, kr)
            if ladenie: denn(f"prepis {len(x)/SR:.1f} s, hlasitosť {np.sqrt(np.mean(x*x))*32768:.0f}, nápoveda {int(kr)}, slov {len(t.split())}")
            return t
        self.P0 = P0; self.d = Diktat(P, hlas, kam); self.d.ozvi, self.d.hotovo, self.d.kod, self.d.odloz, self.chyb = self.ozvi, self.hotovo, P0.hlas, self.odloz, 0; self.d.oprava = self.oprava; self.lic = lic; self.d.dovod = self.dovod
    def dovod(self):
        """Demo a licencia (demo.py); lic = None pri vlastnej inštalácii autora a v testoch. Pri nečakanej chybe sa diktovať dá, chyba je v zázname."""
        if self.lic is None: return ""
        try: n = self.lic.zmena()
        except Exception as e: self.denn("licencia:", type(e).__name__, str(e)[:120]); return ""
        if n: self.hlas(licencia=n)
        import demo; return "" if self.lic.p["smie"] else demo.sprava(self.lic.p, T)
    def hotovo(self):
        if self.v.buf or not self.f.empty(): return "Tink"
        if okno_jazyk() != "sk" or not (MOD / "zvuky/hotovo.wav").exists(): return "Glass"
        self.do = time.time() + 1.2; return "hotovo"      # vlastné „Hotovo“ sa nesmie zapísať ako reč
    def vopred(self, x):
        """Prepíše úsek už po 0,3 s ticha; keď naozaj dohovoril, výsledok je hneď hotový."""
        if x is not self.v.skus: return      # medzitým hovorí ďalej
        m = {"x": x}; m[False] = self.d.prepis(x, False); k = pred_koncom(m[False])
        if k is None and len(x) < 2.2 * SR: m[True] = self.d.prepis(x, True); k = pred_koncom(m[True])
        if k is None: k = self.d.koniec_za_vetou(x, m[False])
        self.pam = m; self.konci = x if k is not None else None; self.nedok = x if k is None and nedokoncena(m[False]) else None
    def prikaz(self, u): self.f.put(None if u == "koniec" else u)
    def ozvi(self):
        if self.v.buf or not self.f.empty(): return "Tink"      # už hovorí ďalej, neskáčeme mu do reči
        self.okno[:] = time.time(), time.time() + 1.5; return "Tink" if okno_jazyk() != "sk" or self.h is None else "ano"
    def zachran(self):
        """vypnuté uprostred diktátu: neodošle sa, ale nestratí sa"""
        t = self.d.text() if self.d.zapis or self.d.rozh else ""
        if t: self.odloz("\n".join(x for x in (self.d.zlyhalo, t) if x))
    def odloz(self, t):
        p = MOD / "nedokoncene.txt"
        if t: d = p.with_suffix(".cast"); d.write_text(t + "\n", encoding="utf-8"); os.replace(d, p)
        else: p.unlink(missing_ok=True)
    def oprava(self, povodny):
        """uprava.json zapisuje okno tesne pred Poslať; platí iba pre text, ktorý je v okne práve teraz"""
        p = MOD / "uprava.json"
        try: o = json.loads(p.read_text("utf-8")); p.unlink()
        except (OSError, ValueError): return None
        t = o.get("text") if isinstance(o, dict) and o.get("povodny") == povodny else None; return t.strip() if isinstance(t, str) and re.search(r"\w", t) else None
    def obnov(self):
        """text, ktorý ostal z minula (najviac deň starý), ponúkne na odoslanie"""
        p = MOD / "nedokoncene.txt"
        try: t = p.read_text("utf-8").strip() if time.time() - p.stat().st_mtime < 86400 else ""
        except (OSError, ValueError): return
        if t: self.d.neiste = self.d.zlyhalo = t; self.d.hlas(neiste=t, sprava=T("Z minula ostal neposlaný text."))
    def skok(self, R):
        """Skočil mi do reči? Ozvena reproduktora má hlas agenta, nie majiteľa: zastaví až dvakrát po sebe rozoznaný jeho hlas. Zvuk mikrofónu sa nemení."""
        if self.skoc_od or not self.hovori(): return
        x = np.concatenate(R[-50:]).astype(np.float32) / 32768
        if np.sqrt(np.mean(x * x)) * 32768 < max(3 * self.v.sum, 45): self.skz = 0; return
        e, s = self.d.kod.odtlacok(x); z = self.d.kod.zhoda(e); self.skz = self.skz + 1 if z >= SKOK and s > .8 else 0
        if self.skz >= 2: self.skz, self.skoc_od = 0, time.time(); self.denn(f"skočil do reči, zhoda {z:.2f}"); self.stop()
    def ramec(self, r):
        """480 vzoriek int16 = 30 ms"""
        v, d, U = self.v, self.d, self.U
        h = self.hovori()
        if h and self.stop and d.rozh and nast("skok", False) and d.kod.nauceny and self.agent():
            self.sk = (self.sk + [r])[-(270 if self.skoc_od else 80):]; self.skn += 1
            if self.skn % 12 == 0 and len(self.sk) >= 50 and not self.skoc_od and self.f.empty(): self.f.put(("skok", list(self.sk)))
        elif self.sk:
            if not h and self.skoc_od and time.time() - self.skoc_od < 4: v.buf, v.rec, v.hluche, v.pred, v.skus, self.do = self.sk + [], 10, 0, [], None, 0; self.zac = time.time() - 2      # začiatok jeho vety sa nestratí
            self.sk, self.skn, self.skz, self.skoc_od = [], 0, 0, 0
        if h:
            if time.time() > self.do and (x := v.uzavri()) is not None and (d.zapis or d.rozh): self.f.put((x, None, False))      # čo stihol povedať pred odpoveďou, sa nestratí
            self.do = time.time() + (.5 if d.rozh else .8)
        if time.time() < self.do: v.buf, v.pred = [], []; return
        v.t = 20 if v.skus is not None and v.skus is self.konci else 80 if d.rozh and v.skus is not None and v.skus is self.nedok else 40 if d.rozh else 20 if d.zapis or d.E is not None else 13; bol, bs = bool(v.buf), v.skus; x = v.ramec(r)      # Mayday spozná po 0,4 s ticha, diktát delí po 0,6 s
        if v.skus is not None and v.skus is not bs and (d.zapis or d.rozh) and d.E is None and self.f.empty(): self.f.put(("vopred", v.skus))
        U.append(v.e)
        if len(U) % 8 == 0:
            w = round(min(1, max(0, (20 * np.log10(max(U[-8:]) + 1) - 20) / 55)) * 20) / 20      # ukazovateľ v okne, posiela sa iba zmena
            if w != getattr(self, "ur", None): self.ur = w; self.hlas(uroven=w)
        if len(U) >= 160:
            if self.lad: self.denn(f"mikrofón: najviac {max(U):.0f}, stred {np.median(U):.0f}, šum {v.sum:.0f}")
            U.clear()
        if v.buf and not bol: self.zac = time.time() - .3
        if v.rec == 4 and v.buf and hasattr(self.P0, "zobud"): self.P0.zobud()      # kým dohovorí „Mayday“, model sa už nahráva
        if x is not None: self.f.put((x, self.zac - self.okno[0] if self.zac < self.okno[1] and time.time() > self.okno[0] else None, v.dalej))
    def slucka(self):
        if not self.d.kod.nauceny and getattr(self.d.kod, "moze", True): self.f.put("nauc")      # prvé spustenie: najprv sa naučí jeho hlas
        upr = 0; self.obnov()
        while True:
            self.dovod()      # oknu povie nový stav po polnoci aj po vložení kľúča
            if time.time() - upr > 3600:
                upr = time.time()
                try: n = uprac([self.d.kam] if self.d.kam.name == "diktaty" or samostatna() else [])
                except OSError as e: n = 0; self.denn("mazanie textov:", type(e).__name__)
                if n: self.denn(f"zmazané staré texty: {n}")
            z = self.d.takt(self.hovori(), bool(self.v.buf) or not self.f.empty())
            if z is not None and z > .5: self.denn(f"rozhovor: odpoveď zaznela {z:.1f} s po odoslaní, asi {z + 1.2:.1f} s po konci vety")
            try: u = self.f.get(timeout=.2)
            except queue.Empty:
                if hasattr(self.P0, "spi") and not (self.d.zapis or self.d.rozh or self.d.E is not None or self.v.buf) and self.P0.spi(): self.denn("model spí, pamäť je voľná")
                continue
            if u is None: return
            try: self.sprav(u); self.chyb = 0
            except Exception as e:      # chyba jednej vety nesmie zhodiť program ani zobrať rozpísaný text
                self.denn("chyba:", type(e).__name__, str(e)[:200])
                if isinstance(u, tuple) and len(u) == 2: continue      # prepis vopred a skok do reči: celá veta ešte len príde
                self.chyb += 1; self.d.zlyhal_usek()
                if self.chyb >= 3 and not (self.d.zapis or self.d.rozh or self.d.E is not None): raise      # model nejde vôbec, okno to povie
    def sprav(self, u):
            if isinstance(u, str): getattr(self.d, u)()
            elif len(u) == 2: getattr(self, u[0])(u[1])
            else:
                x, blizko, dalej = u; p = 0 if blizko is None or self.h is None else podobnost(x, self.h)
                if blizko is not None: self.denn(f"úsek po hláske: začal {blizko:+.2f} s, podobnosť {p:.2f}")
                self.d.usek(x, p > PRAH and blizko < .25, dalej)      # človek na hlásku odpovie najskôr po pol sekunde, ozvena príde hneď

def licencia(denn=lambda *a: None):
    """licencovanie tohto počítača, None pri vlastnej inštalácii autora"""
    if not samostatna(): return None
    try: import demo; return demo.tento()
    except Exception as e: denn("licencia:", type(e).__name__, str(e)[:120]); return None

def main():
    def hlas(**u):
        if u.get("zvuk") == "hotovo": del u["zvuk"]; subprocess.Popen(["/usr/bin/afplay", str(MOD / "zvuky/hotovo.wav")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        posli(**u)
    posli = lambda **u: (sys.stdout.write(json.dumps(u, ensure_ascii=False) + "\n"), sys.stdout.flush())
    denn = lambda *a: print(time.strftime("%H:%M:%S"), *a, file=sys.stderr, flush=True)
    hlas(stav="pripravujem"); m = Modul(Vzdialeny(lambda z: hlas(sprava=T("Zobúdzam sa, chvíľu to trvá.") if z else "")), hlas, KOREN / "prijate", hovori_claude, denn, bool(os.environ.get("MAYDAY_LADENIE")), hovori_agent, umlc if (KOREN / "odpoved/povedz_odpoved.py").exists() else None, licencia(denn)); m.d.smie_rozhovor, m.d.iba_moment, m.d.subor = True, iba_moment, subor      # ani ladenie nepíše do chyby.log, čo počul
    signal.signal(signal.SIGTERM, lambda *_: (m.zachran(), denn("prepis skončil na pokyn okna"), os._exit(0)))
    for z, u in ((signal.SIGUSR1, "odosli"), (signal.SIGUSR2, "zahod"), (signal.SIGHUP, "nauc"), (signal.SIGWINCH, "rozhovor"), (signal.SIGINFO, "diktuj")): signal.signal(z, lambda *_, u=u: m.prikaz(u))
    def citaj():
        while len(b := sys.stdin.buffer.read(RAM * 2)) == RAM * 2: m.ramec(np.frombuffer(b, np.int16))
        m.prikaz("koniec")
    threading.Thread(target=citaj, daemon=True).start(); hlas(stav="pocuvam")
    try: m.slucka()
    finally: m.zachran()
if __name__ == "__main__": main()
