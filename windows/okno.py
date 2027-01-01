"""KAI Mayday pre Windows: okno, mikrofón a vloženie diktátu do Claude alebo ChatGPT. Prepis a pravidlá sú v spoločnom jadre mayday/kod."""
import sys, os, json, time, threading, queue
from pathlib import Path
KOREN = Path(__file__).resolve().parent; WIN = sys.platform == "win32"
os.environ.setdefault("XDG_CACHE_HOME", str(KOREN / "model"))      # model prepisu ostáva v priečinku aplikácie
if sys.stdout is None or sys.stderr is None: sys.stdout = sys.stderr = open(KOREN / "chyby.log", "w", encoding="utf-8", buffering=1)      # pythonw nemá konzolu
sys.path.insert(0, str(KOREN / "mayday/kod"))
import numpy as np, demo, mayday as M; from mayday import T
NASTAV = M.MOD / "nastavenia.json"      # to isté nastavenie číta aj jadro
ZVUKY = {"Tink": "SystemAsterisk", "Glass": "SystemExclamation", "Funk": "SystemQuestion", "Basso": "SystemHand"}
NADPIS = {"vypnute": ("Vypnuté, nepočúvam", "#888888"), "pripravujem": ("Pripravujem sa, chvíľu to trvá", "#e08a00"), "pocuvam": ("Čakám na slovo {0}", "#1f9d3a"), "zapisujem": ("Zapisujem, na konci povedz „{0}“", "#d62828"), "ucim": ("Učím sa tvoj hlas", "#2266dd"), "chyba": ("Nepočúvam", "#e08a00")}

def ciel(titul, program):
    """Vkladá sa iba do Claude a ChatGPT (aplikácia alebo karta v prehliadači), nikam inam."""
    t, p = titul.lower(), program.lower(); PREHL = ("chrome.exe", "msedge.exe", "firefox.exe", "brave.exe", "opera.exe", "vivaldi.exe")
    return p in ("claude.exe", "chatgpt.exe") or (p in PREHL and ("claude" in t or "chatgpt" in t))

class Windows:
    """volania systému Windows"""
    def __init__(self):
        import ctypes; from ctypes import wintypes as w; self.c, self.w = ctypes, w; self.u, self.k = ctypes.WinDLL("user32", use_last_error=True), ctypes.WinDLL("kernel32", use_last_error=True)
        self.u.GetForegroundWindow.restype = w.HWND; self.u.GetWindowTextW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]; self.u.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]; self.u.SetForegroundWindow.argtypes = [w.HWND]; self.u.GetAncestor.argtypes = [w.HWND, w.UINT]; self.u.GetAncestor.restype = w.HWND
        self.k.OpenProcess.restype = w.HANDLE; self.k.OpenProcess.argtypes = [w.DWORD, w.BOOL, w.DWORD]; self.k.CloseHandle.argtypes = [w.HANDLE]; self.k.QueryFullProcessImageNameW.argtypes = [w.HANDLE, w.DWORD, w.LPWSTR, ctypes.POINTER(w.DWORD)]
        self.k.CreateMutexW.restype = w.HANDLE; self.k.CreateMutexW.argtypes = [ctypes.c_void_p, w.BOOL, w.LPCWSTR]; self.u.keybd_event.argtypes = [w.BYTE, w.BYTE, w.DWORD, ctypes.c_size_t]
    def jediny(self): self.zamok = self.k.CreateMutexW(None, False, "KAI_Mayday_okno"); return self.c.get_last_error() != 183
    def popredie(self):
        """(okno, titul, program) okna, v ktorom práve pracuje"""
        h = self.u.GetForegroundWindow()
        if not h: return None, "", ""
        t = self.c.create_unicode_buffer(512); self.u.GetWindowTextW(h, t, 512); pid = self.w.DWORD(); self.u.GetWindowThreadProcessId(h, self.c.byref(pid)); p = self.k.OpenProcess(0x1000, False, pid.value); n = ""
        if p:
            b, d = self.c.create_unicode_buffer(1024), self.w.DWORD(1024)
            if self.k.QueryFullProcessImageNameW(p, 0, b, self.c.byref(d)): n = b.value.rsplit("\\", 1)[-1]
            self.k.CloseHandle(p)
        return h, t.value, n
    def dopredu(self, h): self.u.SetForegroundWindow(h); time.sleep(.15); return self.u.GetForegroundWindow() == h
    def klaves(self, *k):
        for a in k: self.u.keybd_event(a, 0, 0, 0)
        for a in reversed(k): self.u.keybd_event(a, 0, 2, 0)
    def vloz(self): self.klaves(0x11, 0x56)      # Ctrl+V
    def enter(self): self.klaves(0x0D)
    def zvuk(self, z):
        import winsound
        try:
            if z in ("ano", "hotovo"): winsound.PlaySound(str(KOREN / f"mayday/zvuky/{z}.wav"), winsound.SND_FILENAME | winsound.SND_ASYNC)
            else: winsound.PlaySound(ZVUKY.get(z, "SystemAsterisk"), winsound.SND_ALIAS | winsound.SND_ASYNC)
        except RuntimeError: pass

class Bez:
    """náhrada na skúšanie mimo Windows"""
    def __init__(self): self.stopa, self.okno = [], (1, "Claude", "claude.exe")
    def jediny(self): return True
    def popredie(self): return self.okno
    def dopredu(self, h): return h == self.okno[0]
    def vloz(self): self.stopa.append("vloz")
    def enter(self): self.stopa.append("enter")
    def zvuk(self, z): self.stopa.append("zvuk " + z)

class Mikrofon:
    """predvolený mikrofón → rámce 480 vzoriek, 16 kHz, mono; po odpojení ho skúša nájsť znova"""
    def __init__(self, ramec, chyba): self.ramec, self.chyba, self.bezi, self.nazov, self.rad = ramec, chyba, True, "", queue.Queue(maxsize=400)
    def start(self): threading.Thread(target=self.spracuj, daemon=True).start(); threading.Thread(target=self.strazca, daemon=True).start()
    def spracuj(self):
        while self.bezi:
            try: self.ramec(self.rad.get(timeout=.5))
            except queue.Empty: pass
    def strazca(self):
        import sounddevice as sd; tok, naposledy, zlyhania = None, [0.], 0
        def zvuk(dnu, n, cas, stav):
            naposledy[0] = time.time()
            try: self.rad.put_nowait(np.frombuffer(bytes(dnu), np.int16).copy())
            except queue.Full: pass
        while self.bezi:
            if tok is None or time.time() - naposledy[0] > 3:
                if tok is not None:
                    try: tok.abort(); tok.close()
                    except Exception: pass
                    sd._terminate(); sd._initialize()      # znova načíta zoznam zariadení
                    tok = None
                try:
                    i = sd.query_devices(kind="input"); self.nazov = i["name"]; naposledy[0] = time.time()
                    tok = otvor(sd, zvuk); tok.start(); zlyhania = 0
                except Exception as e:
                    zlyhania += 1; self.nazov = T("žiadny mikrofón"); print("mikrofón:", e, file=sys.stderr, flush=True)
                    if zlyhania == 3: self.chyba(T("Mikrofón sa nedá otvoriť. Pozri Nastavenia → Súkromie a zabezpečenie → Mikrofón a povoľ ho pre aplikácie na ploche."))
                    try: sd._terminate(); sd._initialize()
                    except Exception: pass
            time.sleep(1)
        if tok is not None:
            try: tok.abort(); tok.close()
            except Exception: pass
    def stop(self): self.bezi = False

def otvor(sd, zvuk):
    try: return sd.RawInputStream(samplerate=16000, blocksize=480, channels=1, dtype="int16", callback=zvuk)
    except Exception:      # niektoré ovládače 16 kHz nevedia: Windows (WASAPI) nech prevedie frekvenciu sám
        for a in sd.query_hostapis():
            if "WASAPI" in a["name"] and a["default_input_device"] >= 0: return sd.RawInputStream(samplerate=16000, blocksize=480, channels=1, dtype="int16", callback=zvuk, device=a["default_input_device"], extra_settings=sd.WasapiSettings(auto_convert=True))
        raise

class Aplikacia:
    """Stav a pravidlá okna, bez kreslenia. sys = Windows() alebo Bez(); schranka(text) dá text do schránky."""
    def __init__(self, sys_, schranka, prepis=None, mikrofon=Mikrofon):
        self.s, self.schranka, self.prepis, self.Mik = sys_, schranka, prepis, mikrofon; self.rad = queue.Queue(); self.stav, self.text, self.sprava, self.posledne = "vypnute", "", "", ""; self.uroven, self.zhoda, self.sedi = 0., None, False
        self.neiste, self.caka = "", None; self.m = self.mik = self.cudzie = None; self.beh = 0; self.nacitava = threading.Lock()
        self.enter = bool(M.nast("enter", False)); self.lic, self.licencia = M.licencia(lambda *x: print(*x, file=sys.stderr, flush=True)), None      # lic = None: nekontroluje sa
        if self.lic: self.obnov_licenciu()
    def obnov_licenciu(self):
        try: self.licencia = self.lic.stav()
        except Exception as e: print("licencia:", type(e).__name__, e, file=sys.stderr, flush=True)
    def kluc(self, k):
        """vloží licenčný kľúč a vráti vetu do okna; jadro ho zbadá samo"""
        self.licencia = s = self.lic.vloz(k)
        if s["kluc"] == "aktivovat": import webbrowser; webbrowser.open(demo.L.aktivacia(k, s["kod"], M.okno_jazyk() == "sk")); return T("Otvorila sa stránka marvtechnologies.sk. Kľúč na nej raz over a licenciu vlož sem.")
        return {"plati": T("Licencia platí do {0}.", s["do"]), "ine_zariadenie": T("Tento kľúč patrí inému zariadeniu."), "skoncila": T("Platnosť tohto kľúča sa už skončila."), "nevydavame": T("Kľúče sa v tejto verzii ešte nevydávajú.")}.get(s["kluc"], T("Kľúč nesedí. Skontroluj, či je skopírovaný celý."))
    def uloz(self, k, v):
        try: n = json.loads(NASTAV.read_text("utf-8"))
        except (OSError, ValueError): n = {}
        n[k] = v; d = NASTAV.with_suffix(".cast"); d.write_text(json.dumps(n, ensure_ascii=False, indent=1), "utf-8"); os.replace(d, NASTAV)
    def prisna(self, z): M.nastav_prisnu(z)
    def zapni(self):
        if self.stav not in ("vypnute", "chyba"): return
        self.stav, self.sprava = "pripravujem", T("Načítavam prepis."); self.beh += 1; threading.Thread(target=self.praca, args=(self.beh,), daemon=True).start()
    def praca(self, beh):
        hlas = lambda **u: self.rad.put((beh, u))
        try:
            with self.nacitava:      # aj keď niekto kliká, model sa načíta iba raz
                if self.prepis is None: self.prepis = M.whisper_prepis()
            if beh != self.beh: return
            m = M.Modul(self.prepis, hlas, KOREN / "diktaty", denn=lambda *a: print(time.strftime("%H:%M:%S"), *a, file=sys.stderr, flush=True), lic=M.licencia(lambda *a: print(*a, file=sys.stderr, flush=True))); self.m = m; self.mik = self.Mik(m.ramec, lambda t: hlas(chyba=t)); self.mik.start(); hlas(stav="pocuvam", sprava="" if self.prepis.zar != "cpu" else T("Bez grafickej karty NVIDIA bude prepis pomalší.")); m.slucka()
        except Exception as e:
            import traceback; traceback.print_exc(); hlas(chyba=T("Prepis sa zastavil: {0}. Podrobnosti sú v chyby.log.", e))
    def vypni(self, sprava="", stav="vypnute"):
        self.beh += 1; m, self.m = self.m, None
        if self.mik: self.mik.stop(); self.mik = None
        if m: m.zachran(); m.prikaz("koniec")
        self.stav, self.text, self.sprava, self.uroven, self.neiste = stav, "", sprava, 0., ""
    def prikaz(self, p):
        if self.m: self.m.prikaz(p)
    def sleduj(self, moje):
        """pamätá si posledné cudzie okno, aby diktát neskončil v okne Mayday"""
        o = self.s.popredie()
        if o[0] and o[0] != moje and o[2].lower() not in ("python.exe", "pythonw.exe"): self.cudzie = o
    def spracuj(self):
        while True:
            try: beh, u = self.rad.get_nowait()
            except queue.Empty: return
            if beh != self.beh: continue
            if "chyba" in u: self.s.zvuk("Basso"); self.vypni(u["chyba"], "chyba"); continue
            if "licencia" in u: self.licencia = u["licencia"]; continue
            if "uroven" in u: self.uroven = u["uroven"]; continue
            if "zhoda" in u: self.zhoda, self.sedi = u["zhoda"], u["sedi"]; continue
            self.neiste = u.get("neiste", "" if "stav" in u else self.neiste); self.stav = u.get("stav", self.stav); self.text = u.get("text", self.text); self.sprava = u.get("sprava", self.sprava)
            if u.get("zvuk"): self.s.zvuk(u["zvuk"])
            if u.get("posledne"): self.posledne = u["posledne"]; self.odovzdaj(u["posledne"])
    def odovzdaj(self, t, potvrdene=False):
        """Do aplikácie Claude a ChatGPT sa vloží hneď. Názov karty v prehliadači si stránka zvolí sama, preto tam text počká na kliknutie."""
        self.schranka(t); o = self.caka[1] if potvrdene and self.caka else self.cudzie; self.caka = None
        if o and ciel(o[1], o[2]) and o[2].lower() not in ("claude.exe", "chatgpt.exe") and not potvrdene:
            self.caka = (t, o); self.sprava = T("Text čaká na vloženie. Skontroluj ho a klikni Vložiť."); return
        if o and ciel(o[1], o[2]) and self.s.dopredu(o[0]) and (not potvrdene or self.s.popredie()[:3] == tuple(o[:3])):      # medzitým sa karta mohla zmeniť
            self.s.vloz()
            if self.enter: time.sleep(.4); self.s.enter()
            self.sprava = T("Vložené a odoslané.") if self.enter else T("Vložené, stačí stlačiť Enter.")
        else: self.sprava = T("Text je v schránke. Klikni do Claude alebo ChatGPT a stlač Ctrl+V.")

# čo vie Whisper a oddeľuje slová medzerou
RECI = dict(x.split(":") for x in "af:afrikaans ar:arabic az:azerbaijani be:belarusian bg:bulgarian bs:bosnian ca:catalan cs:czech cy:welsh da:danish de:german el:greek en:english es:spanish et:estonian eu:basque fa:persian fi:finnish fr:french gl:galician he:hebrew hi:hindi hr:croatian hu:hungarian hy:armenian id:indonesian is:icelandic it:italian ka:georgian kk:kazakh ko:korean lt:lithuanian lv:latvian mk:macedonian ms:malay nl:dutch no:norwegian pl:polish pt:portuguese ro:romanian ru:russian sk:slovak sl:slovenian sq:albanian sr:serbian sv:swedish sw:swahili ta:tamil tl:tagalog tr:turkish uk:ukrainian ur:urdu vi:vietnamese".split())
def mail(kod):
    """predvyplnený e-mail; odošle ho až človek"""
    from urllib.parse import quote; return "mailto:info@marvtechnologies.sk?subject=" + quote(T("KAI Mayday: licencia")) + "&body=" + quote("\r\n\r\n".join((T("Dobrý deň, chcem licenciu KAI Mayday na rok."), T("Kód zariadenia: {0}", kod), T("Meno alebo firma:") + " ")))
def podmienky(): return "https://marvtechnologies.sk/kai-mayday/" + ("podmienky" if M.okno_jazyk() == "sk" else "terms") + ".html"
def licencia_okno(r, a, schranka, F):
    import tkinter as tk, webbrowser; from tkinter import ttk
    a.obnov_licenciu(); w = tk.Toplevel(r); w.title(T("Licencia")); w.resizable(False, False); w.transient(r); f = ttk.Frame(w, padding=16); f.grid(); st = {"wraplength": 400, "justify": "left"}; L = a.licencia or {"kod": "", "predaj": False}
    veta = ttk.Label(f, font=(F, 11), **st); veta.grid(sticky="w", pady=(0, 8)); odp = ttk.Label(f, font=(F, 10, "bold"), **st)
    def ukaz(t=""): veta.config(text=demo.sprava(a.licencia, T) if a.licencia else T("Stav licencie sa nedá zistiť.")); odp.config(text=t)
    k = ttk.Frame(f); k.grid(sticky="w", pady=4); ttk.Label(k, text=T("Kód zariadenia")).pack(side="left"); e = ttk.Entry(k, width=22); e.insert(0, L["kod"]); e.config(state="readonly"); e.pack(side="left", padx=6); ttk.Button(k, text=T("Kopírovať"), command=lambda: (schranka(L["kod"]), ukaz(T("Skopírované.")))).pack(side="left")
    ttk.Button(f, text=T("Kúpiť licenciu, 10 € na rok") if L["predaj"] else T("Napísať nám o licenciu"), command=lambda: webbrowser.open(mail(L["kod"]))).grid(sticky="w", pady=(8, 2)); ttk.Button(f, text=T("Obchodné podmienky"), command=lambda: webbrowser.open(podmienky())).grid(sticky="w", pady=2); ttk.Label(f, text=T("Otvorí sa e-mail na info@marvtechnologies.sk s kódom zariadenia. Odošleš ho sám, aplikácia nič neposiela."), font=(F, 9), foreground="#777777", **st).grid(sticky="w")
    if L["predaj"]: ttk.Label(f, text=T("Licenčný kľúč")).grid(sticky="w", pady=(12, 2)); v = ttk.Entry(f, width=50, show="•"); v.grid(sticky="w"); ttk.Button(f, text=T("Vložiť kľúč"), command=lambda: ukaz(a.kluc(v.get()))).grid(sticky="w", pady=6); ttk.Label(f, text=T("Kúpený kľúč sa raz overí na stránke marvtechnologies.sk. Kľúč sa zašifruje už v prehliadači, odošle sa iba jeho odtlačok a kód zariadenia. Potom platí iba v tomto zariadení."), font=(F, 9), foreground="#777777", **st).grid(sticky="w")
    else: ttk.Label(f, text=T("Kľúče sa v tejto verzii ešte nevydávajú."), foreground="#777777").grid(sticky="w", pady=(12, 2))
    odp.grid(sticky="w"); ttk.Button(f, text=T("Zavrieť"), command=w.destroy).grid(sticky="e", pady=(8, 0)); ukaz(); return w
def okno(s=None):
    import tkinter as tk; from tkinter import ttk, messagebox
    if WIN:
        try: s.c.windll.shcore.SetProcessDpiAwareness(1)
        except OSError: pass
    r = tk.Tk(); r.title("KAI Mayday"); WIN and (KOREN / "Mayday.ico").exists() and r.iconbitmap(str(KOREN / "Mayday.ico")); r.resizable(False, False); r.columnconfigure(0, weight=1); F = "Segoe UI" if WIN else "Helvetica"
    def schranka(t): r.clipboard_clear(); r.clipboard_append(t); r.update()
    a = Aplikacia(s, schranka); p = ttk.Frame(r, padding=16); p.grid(sticky="nsew"); st = {"wraplength": 380, "justify": "left"}; jaz = M.nast("jazyk", "sk")
    nad = tk.Label(p, font=(F, 13, "bold"), anchor="w"); txt = ttk.Label(p, font=(F, 11), **st); spr = ttk.Label(p, font=(F, 10), foreground="#555555", **st); pos = ttk.Label(p, font=(F, 9), foreground="#777777", **st); mer = ttk.Progressbar(p, length=380, maximum=1.0); mik = ttk.Label(p, font=(F, 9), foreground="#777777")
    for i, w in zip((0, 1, 2, 3, 4, 11), (nad, txt, spr, pos, mer, mik)): w.grid(row=i, column=0, sticky="w", pady=3)
    ent = tk.BooleanVar(value=a.enter)
    def zmena(): a.enter = ent.get(); a.uloz("enter", a.enter)
    ttk.Checkbutton(p, text=T("Po vložení aj odoslať (Enter)"), variable=ent, command=zmena).grid(row=8, column=0, sticky="w", pady=(6, 0)); b = ttk.Frame(p); b.grid(row=10, column=0, sticky="ew")
    nei = ttk.Frame(p); nei.grid(row=6, column=0, sticky="w"); neit = ttk.Label(nei, font=(F, 10), foreground="#b86200", wraplength=300, justify="left"); neit.pack(side="left"); ttk.Button(nei, text=T("Poslať"), command=lambda: a.prikaz("odosli")).pack(side="left", padx=6); ttk.Button(nei, text=T("Zahodiť"), command=lambda: a.stav == "pocuvam" and a.prikaz("zahod")).pack(side="left")
    cak = ttk.Frame(p); cak.grid(row=5, column=0, sticky="w"); cakt = ttk.Label(cak, font=(F, 11), **st); cakt.pack(anchor="w"); cakb = ttk.Button(cak, command=lambda: a.caka and a.odovzdaj(a.caka[0], True)); cakb.pack(anchor="w", pady=3)
    pri = tk.BooleanVar(value=M.prisna())
    def kontrola():
        if not pri.get() and not messagebox.askyesno("KAI Mayday", T("Prísnu kontrolu naozaj vypnúť? Diktát potom prejde aj podobnému hlasu."), default="no"): pri.set(True)
        a.prisna(pri.get())
    ttk.Checkbutton(p, text=T("Prísna kontrola hlasu"), variable=pri, command=kontrola).grid(row=7, column=0, sticky="w"); jf = ttk.Frame(p); jf.grid(row=9, column=0, sticky="w", pady=6); ttk.Label(jf, text=T("Jazyk okna")).pack(side="left"); okna = ["sk"] + sorted(f.stem for f in (M.MOD / "kod/jazyky").glob("*.json") if f.stem != "sk" and M.jaz(f.stem).get("texty")); jv = ttk.Combobox(jf, values=[M.jaz(k).get("nazov") or k for k in okna], state="readonly", width=12); jv.current(okna.index(jaz) if jaz in okna else 0); jv.pack(side="left", padx=6)
    maz = tk.BooleanVar(value=bool(M.nast("mazat_dni", 0)))
    def mazat():
        if maz.get() and not M.nast("mazat_od"): a.uloz("mazat_od", time.strftime("%Y%m%d_%H%M%S"))      # staršie texty ostanú
        if not maz.get(): a.uloz("mazat_od", "")
        a.uloz("mazat_dni", 30 if maz.get() else 0)
    ttk.Checkbutton(p, text=T("Mazať nové diktáty po 30 dňoch"), variable=maz, command=mazat).grid(row=12, column=0, sticky="w")
    def jazyk(_): r0 = M.rec_jazyk(); a.uloz("jazyk", okna[jv.current()]); M.nast("rec") or a.uloz("rec", r0); a.vypni(); r.destroy(); znova.append(1)      # okno sa postaví znova v novom jazyku
    jv.bind("<<ComboboxSelected>>", jazyk)
    ttk.Label(jf, text=T("Jazyk reči")).pack(side="left", padx=(10, 0)); kody = ["sk", "en"] + sorted(k for k in RECI if k not in ("sk", "en")); rv = ttk.Combobox(jf, values=[M.jaz(k).get("nazov") or RECI[k].capitalize() for k in kody], state="readonly", width=14); rv.current(kody.index(M.rec_jazyk()) if M.rec_jazyk() in kody else 0); rv.pack(side="left", padx=6)
    def rec(_): a.uloz("rec", kody[rv.current()]); ukaz()
    rv.bind("<<ComboboxSelected>>", rec)
    sf = ttk.Frame(p); sf.grid(row=13, column=0, sticky="w", pady=4); z1, z2 = tk.StringVar(), tk.StringVar()
    def ukaz(): z1.set(M.zk()[0]); z2.set(M.zk()[1])
    def slova():
        S = dict(M.nast("slova") or {}); x, y = z1.get().strip(), z2.get().strip(); S.pop(M.rec_jazyk(), None)
        R = M.jaz(M.rec_jazyk()).get("rec") or M.jaz("en")["rec"]
        if M.bez(x) and M.bez(y) and (x, y) != (R["start"][0], R["koniec"][0]): S[M.rec_jazyk()] = {"start": x, "koniec": y}
        a.uloz("slova", S); ukaz()
    for t, v in ((T("Začiatok"), z1), (T("Koniec"), z2)): ttk.Label(sf, text=t).pack(side="left"); ttk.Entry(sf, textvariable=v, width=13).pack(side="left", padx=(4, 10))
    ttk.Button(sf, text=T("Uložiť"), command=slova).pack(side="left"); ukaz()
    b1, b2, b3 = ttk.Button(b), ttk.Button(b, text=T("Zahodiť"), command=lambda: a.prikaz("zahod")), ttk.Button(b, command=lambda: a.zapni() if a.stav in ("vypnute", "chyba") else a.vypni()); b3.pack(side="right")
    lf = ttk.Frame(p); lf.grid(row=14, column=0, sticky="ew", pady=(4, 0)); lt = tk.Label(lf, font=(F, 9), anchor="w", justify="left", wraplength=290); lt.pack(side="left")
    if a.lic: ttk.Button(lf, text=T("Licencia…"), command=lambda: licencia_okno(r, a, schranka, F)).pack(side="right")
    vid, cas, znova = [None], [None], []
    def obnov():
        a.sleduj(s.u.GetAncestor(r.winfo_id(), 2) if WIN else 0); a.spracuj(); n, f = NADPIS[a.stav]; nad.config(text="●  " + T(n, M.zk()[a.stav == "zapisujem"]), fg=f); txt.config(text=a.text); spr.config(text=a.sprava); pos.config(text=T("Naposledy: {0}", a.posledne[:220]) if a.posledne and a.stav != "zapisujem" else ""); mer["value"] = a.uroven
        mik.config(text=(T("Mikrofón: {0}", a.mik.nazov) if a.mik else "") + ("" if a.zhoda is None or not a.mik else "   " + T("{0}, zhoda {1}", T("Podobný tvojmu hlasu" if a.sedi else "Iný hlas" if a.zhoda < .4 else "Neistý hlas"), f"{a.zhoda:.2f}")))
        for w, m in ((txt, a.text), (spr, a.sprava), (pos, pos["text"]), (mik, mik["text"])): w.grid() if m else w.grid_remove()
        lt.config(text=demo.sprava(a.licencia, T) if a.licencia else "", fg="#b86200" if a.licencia and a.licencia["upozorni"] else "#777777")
        cakt.config(text=a.caka[0][:600] if a.caka else ""); cakb.config(text=T("Vložiť do: {0}", a.caka[1][1][:50]) if a.caka else ""); cak.grid() if a.caka else cak.grid_remove()
        neit.config(text=T("Neposlané: {0}", a.neiste[:160])); nei.grid() if a.neiste and a.stav != "zapisujem" else nei.grid_remove()
        if vid[0] != a.stav:
            vid[0] = a.stav; b1.pack_forget(); b2.pack_forget(); b3.config(text=T("Zapnúť" if a.stav in ("vypnute", "chyba") else "Vypnúť"))
            if a.stav == "zapisujem": b1.config(text=T("Odoslať"), command=lambda: a.prikaz("odosli")); b1.pack(side="left"); b2.config(text=T("Zahodiť")); b2.pack(side="left", padx=6)
            elif a.stav == "ucim": b2.config(text=T("Zrušiť učenie")); b2.pack(side="left")
            elif a.stav == "pocuvam": b1.config(text=T("Naučiť môj hlas"), command=lambda: a.prikaz("nauc")); b1.pack(side="left")
        cas[0] = r.after(80, obnov)
    def zavri(): a.vypni(); r.destroy()
    r.protocol("WM_DELETE_WINDOW", zavri); a.zapni(); obnov(); r.mainloop(); return bool(znova)
if __name__ == "__main__":
    s = Windows() if WIN else Bez()
    if s.jediny():
        while okno(s): pass      # po zmene jazyka sa okno postaví znova
