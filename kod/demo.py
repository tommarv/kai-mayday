"""Demo na 30 dní a licencia KAI Mayday. Všetko v tomto počítači, nič sa neposiela. Overenie kľúča: licencia.py.
  demo.py stav     vypíše stav ako JSON (volá ho okno, aj keď sa nepočúva)
  demo.py kluc     prečíta kľúč zo vstupu, platný uloží a vypíše stav
Začiatok dema a kľúč ležia mimo priečinka aplikácie: preinštalovanie demo neobnoví a o kľúč nepripraví.
Vlastná inštalácia autora (vedľa nej je priečinok odpoved/) sa nekontroluje a nič sa pri nej nezapisuje."""
import hashlib, json, os, re, subprocess, sys
from datetime import date, timedelta
from pathlib import Path
import licencia as L
MOD = Path(__file__).resolve().parents[1]
DEMO, UPOZORNI, PRIPOMEN = 30, 7, 14      # dni: dĺžka dema, upozornenie pred koncom dema, pripomienka pred koncom licencie
VYDANE = 365      # 1. 1. 2027, skôr aplikácia nebola: starší dátum znamená zle nastavené hodiny
MENO = "sk.marv.kai-mayday.demo"

def den(d=None): return ((d or date.today()) - L.ZAC).days
def na_datum(n): return (L.ZAC + timedelta(days=n)).isoformat()

class Poskodene(ValueError): pass
def zapecat(zac, posl, kod):
    s = f"1.{zac}.{posl}.{kod.replace('-', '')}"; return s + "." + hashlib.sha256(f"KAI Mayday demo 1|{s}".encode()).hexdigest()[:20]
def rozpecat(t, kod):
    """(prvý deň, posledný videný deň); None = záznam z iného počítača, napríklad po prenose údajov na nový Mac"""
    m = re.fullmatch(r"1\.(\d{1,6})\.(\d{1,6})\.([A-Z2-7]{18})\.[0-9a-f]{20}", t.strip())
    if not m or zapecat(m[1], m[2], m[3]) != t.strip() or int(m[1]) > int(m[2]): raise Poskodene(t[:40])
    return (int(m[1]), int(m[2])) if m[3] == kod.replace("-", "") else None

class Subor:
    def __init__(self, p): self.p = p
    def citaj(self):
        try: return self.p.read_text("utf-8")
        except FileNotFoundError: return None
        except UnicodeDecodeError: return "?"
    def zapis(self, t): self.p.parent.mkdir(parents=True, exist_ok=True); c = self.p.with_suffix(".cast"); c.write_text(t, "utf-8"); os.replace(c, self.p)
class Klucenka:
    """Kľúčenka macOS cez nástroj systému; uložený je iba deň začiatku dema, nič tajné"""
    def _(self, *a): return subprocess.run(["/usr/bin/security", *a], capture_output=True, text=True, timeout=10)
    def citaj(self):
        r = self._("find-generic-password", "-s", MENO, "-a", "demo", "-w")
        if r.returncode == 44: return None      # taký záznam nie je
        if r.returncode: raise OSError(f"Kľúčenka {r.returncode}")
        return r.stdout
    def zapis(self, t):
        if self._("add-generic-password", "-U", "-s", MENO, "-a", "demo", "-l", "KAI Mayday, začiatok dema", "-w", t).returncode: raise OSError("Kľúčenka")
class Register:
    K = r"Software\KAI Mayday"
    def citaj(self):
        import winreg as w
        try:
            with w.OpenKey(w.HKEY_CURRENT_USER, self.K) as k: return str(w.QueryValueEx(k, "demo")[0])
        except FileNotFoundError: return None
    def zapis(self, t):
        import winreg as w
        with w.CreateKey(w.HKEY_CURRENT_USER, self.K) as k: w.SetValueEx(k, "demo", 0, w.REG_SZ, t)

class Licencovanie:
    """miesta = kde všade je záznam dema; kluc = súbor s licenčným kľúčom; verejny = 64 B alebo None (kľúče sa ešte nevydávajú)"""
    def __init__(self, kod, miesta, kluc, verejny, dnes=den): self.kod, self.miesta, self.kluc, self.verejny, self.dnes = kod, miesta, kluc, verejny, dnes; self.zac = self.posl = None; self.p = None; self.zn = 0
    def zaznam(self):
        """Najstarší začiatok a najneskorší videný deň. Chýbajúci alebo pokazený zápis sa doplní z druhého miesta."""
        d = self.dnes(); Z, ine, zle, nejde = [], [], 0, 0
        for m in self.miesta:
            try: t = m.citaj(); r = rozpecat(t, self.kod) if t is not None else None; Z += [r] if r else []; ine.append(m) if not r else None
            except Poskodene: zle += 1; ine.append(m)
            except (OSError, subprocess.SubprocessError): nejde += 1
        if self.zac is not None: Z.append((self.zac, self.posl))      # počas behu platí, čo už vieme
        if not Z and zle: return None
        if not Z and d < VYDANE: return d, d      # nezapíše sa, inak by po oprave hodín demo hneď skončilo
        zac, posl = (min(a for a, _ in Z), max(b for _, b in Z)) if Z else (d, d)
        if not Z and nejde: return zac, d      # zamknutá Kľúčenka: nezačína sa nové demo ani sa nič neberie
        n = max(posl, d); self.zac, self.posl = zac, n; t = zapecat(zac, n, self.kod)
        for m in self.miesta if n > posl or not Z else ine:
            try: m.zapis(t)
            except (OSError, subprocess.SubprocessError): pass
        return zac, n
    def over(self, k):
        if not self.verejny: return "nevydavame", None
        s, do = L.over(k, self.kod, self.verejny, L.ZAC + timedelta(days=self.dnes())); return s, do and den(do)
    def ulozeny(self):
        try: return self.kluc.read_text("utf-8")
        except (OSError, UnicodeDecodeError): return ""
    def stav(self):
        d = self.dnes(); v = {"kod": self.kod, "predaj": bool(self.verejny), "do": None, "upozorni": False, "poskodene": False}
        k = self.ulozeny()
        s, do = self.over(k) if k.strip() else ("", None)
        if s == "plati": return {**v, "stav": "plati", "smie": True, "dni": do - d + 1, "do": na_datum(do), "upozorni": do - d < PRIPOMEN}
        z = self.zaznam(); zost = 0 if z is None else max(0, DEMO - (z[1] - z[0]))
        if zost: return {**v, "stav": "demo", "smie": True, "dni": zost, "do": na_datum(z[0] + DEMO - 1), "upozorni": zost <= UPOZORNI}
        return {**v, "stav": "skoncila" if s == "skoncila" else "demo_koniec", "smie": False, "dni": 0, "do": na_datum(do) if s == "skoncila" else None, "upozorni": True, "poskodene": z is None}
    def vloz(self, k):
        """Uloží iba platný kľúč, ktorý platí dlhšie než ten doterajší: preklep ani starý kľúč z e-mailu nezoberú zaplatený čas. Vráti stav a výsledok overenia."""
        if L.kupeny(k): return {**self.stav(), "kluc": "aktivovat" if self.verejny else "nevydavame"}
        s, do = self.over(k); t, teraz = self.over(self.ulozeny())
        if s == "plati" and not (t == "plati" and teraz >= do): Subor(self.kluc).zapis(" ".join(k.split()) + "\n")
        return {**self.stav(), "kluc": s}
    def zmena(self):
        """Nový stav, keď sa zmenil deň alebo kľúč, inak None. Volá sa často, preto číta iba čas súboru."""
        try: m = self.kluc.stat().st_mtime_ns
        except OSError: m = 0
        n = (self.dnes(), m)
        if n == self.zn: return None
        self.zn, self.p = n, self.stav(); return self.p
    def smie(self): self.zmena(); return self.p["smie"]

def sprava(s, T):
    """jedna veta do okna; T = preklad"""
    if s["stav"] == "plati" and s["upozorni"]: return T("Licencia sa končí {0}. Sama sa nepredĺži.", s["do"])
    if s["stav"] == "plati": return T("Licencia platí do {0}.", s["do"])
    if s["stav"] == "demo": return T("Demo, ostáva dní: {0}.", s["dni"])
    if s["stav"] == "skoncila": return T("Licencia sa skončila. Nový kľúč vložíš v Nastavenia → Licencia.")
    return T("Záznam o deme je poškodený. Napíš nám cez Nastavenia → Licencia.") if s["poskodene"] else T("Demo sa skončilo. Kľúč vložíš v Nastavenia → Licencia.")

def id_systemu():
    if sys.platform == "darwin":
        r = subprocess.run(["/usr/sbin/ioreg", "-rd1", "-c", "IOPlatformExpertDevice"], capture_output=True, text=True, timeout=10).stdout; m = re.search(r'"IOPlatformUUID" = "([^"]+)"', r)
        if m: return m[1]
    if sys.platform == "win32":
        import winreg as w
        with w.OpenKey(w.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Cryptography", 0, w.KEY_READ | w.KEY_WOW64_64KEY) as k: return str(w.QueryValueEx(k, "MachineGuid")[0])
    raise OSError("číslo počítača sa nedá zistiť")
def verejny(p=MOD / "kod/verejny.hex"):
    try: b = bytes.fromhex(p.read_text("ascii").strip()); return b if len(b) in (64, 128) else None
    except (OSError, ValueError): return None
BALIK = False      # mac/zabal.py a windows/zabal.py to v balíku prepnú: výnimka autora tam neplatí
def vlastna(): return not BALIK and (MOD.parent / "odpoved").is_dir()      # rovnaké pravidlo ako KOREN v mayday.py
def tento():
    """licencovanie tohto počítača; None pri vlastnej inštalácii autora"""
    if vlastna(): return None
    u = Path(os.environ["APPDATA"]) / "KAI Mayday" if sys.platform == "win32" else Path.home() / "Library/Application Support/KAI Mayday"
    return Licencovanie(L.kod_zariadenia(id_systemu()), [Subor(u / "demo.txt"), Register() if sys.platform == "win32" else Klucenka()], u / "licencia.txt", verejny())

if __name__ == "__main__":
    l = tento(); s = {"stav": "vlastna", "smie": True} if l is None else l.vloz(sys.stdin.read(1000)) if sys.argv[1:] == ["kluc"] else l.stav()
    print(json.dumps(s, ensure_ascii=False))
