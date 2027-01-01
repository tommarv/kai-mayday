"""Skúška čistej inštalácie pre cudzí počítač: priečinok bez hlasu a nastavení, syntetický hlas sa naučí a nadiktuje vetu. Bez okna a mikrofónu. Použitie: skus_cisto.py PRIEČINOK"""
import sys, time, json, subprocess, tempfile, threading, wave, numpy as np; from pathlib import Path
K = Path(sys.argv[1]).resolve(); 
def priprav_kopiu():
    """skúšobná kópia nesmie začať demo v tomto Macu ani prepísať schránku"""
    d, m = K / "kod/demo.py", K / "kod/mayday.py"; t, u = d.read_text("utf-8"), m.read_text("utf-8")
    for a, b in (('MENO = "sk.marv.kai-mayday.demo"', 'MENO = "sk.marv.kai-mayday.demo.skuska"'), ('Path.home() / "Library/Application Support/KAI Mayday"', 'MOD / "domov"'), ("return ((d or date.today()) - L.ZAC).days", 'return ((d or date.today()) - L.ZAC).days + int((MOD / "posun").read_text() if (MOD / "posun").exists() else 0)')): assert t.count(a) == 1, a; t = t.replace(a, b)
    a = 'def skopiruj(t): subprocess.run(["/usr/bin/pbcopy"], input=t.encode(), check=True, env={**os.environ, "LC_CTYPE": "UTF-8"}, timeout=5)'; assert u.count(a) == 1; d.write_text(t, "utf-8"); m.write_text(u.replace(a, 'def skopiruj(t): (MOD / "schranka.txt").write_text(t)'), "utf-8")
priprav_kopiu()
SR = 16000; T = Path(tempfile.mkdtemp()); g = np.random.default_rng(2); L = []
assert not (K / "hlas").exists() and not (K / "nastavenia.json").exists() and not (K.parent / "odpoved").exists()
def rec(t, n):
    f = T / f"{n}.wav"; subprocess.run(["say", "-v", "Laura", "-o", str(f), "--data-format=LEI16@16000", t], check=True); w = wave.open(str(f)); return np.frombuffer(w.readframes(w.getnframes()), np.int16)
p = subprocess.Popen([K / "venv/bin/python", "-B", K / "kod/mayday.py"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(T / "chyby", "w")); threading.Thread(target=lambda: [L.append(json.loads(r)) for r in p.stdout], daemon=True).start()
stav = lambda: next((u["stav"] for u in reversed(L) if "stav" in u), "")
def cakaj(f, s, co):
    t = time.time()
    while not f():
        if time.time() - t > s or p.poll() is not None: print([u for u in L if "uroven" not in u][-8:], (T / "chyby").read_text()[-1500:]); p.kill(); sys.exit("ZLE: " + co)
        hraj(g.normal(0, 8, 1600).astype(np.int16))
def hraj(x):
    for j in range(0, len(x), 1600): p.stdin.write(x[j:j + 1600].tobytes()); p.stdin.flush(); time.sleep(.1)
t = time.time()
while stav() not in ("pocuvam", "ucim"): time.sleep(.1); assert p.poll() is None and time.time() - t < 60, (T / "chyby").read_text()
print(f"pripravené za {time.time() - t:.1f} s"); cakaj(lambda: stav() == "ucim", 10, "učenie sa nezačalo")
vety = ["Dnes je pekný deň a ja čítam text, aby si počítač zapamätal môj hlas.", "Ráno som išla do obchodu a kúpila som chlieb, maslo a dve jablká.", "Potom som sa prešla popri rieke, kde plávali kačice a hrali sa deti.", "Večer si prečítam knihu o mori, lodiach a ďalekých ostrovoch.", "Zajtra máme v pláne výlet do hôr, ak bude svietiť slnko.", "Ešte poviem pár viet, aby toho bolo dosť na celé učenie.", "Na záver pridám niekoľko slov o počasí, hudbe a dobrom jedle."]
for i, v in enumerate(vety * 2):
    if stav() != "ucim": break
    hraj(np.concatenate([rec(v, f"v{i}"), np.zeros(SR, np.int16)]))
cakaj(lambda: stav() == "pocuvam", 30, "učenie sa neskončilo"); assert (K / "hlas/zive.npz").exists(), "vzor sa neuložil"; print("hlas naučený")
# K je skúšobná kópia balíka z priprav_kopiu(): záznam dema v K/domov, v Kľúčenke skúšobný názov, schránka je súbor K/schranka.txt
C = K / "schranka.txt"; dikt = lambda: hraj(np.concatenate([np.zeros(2 * SR, np.int16), rec("Mayday, kúp chlieb a mlieko a zavolaj zajtra do firmy.", "d"), np.zeros(SR, np.int16), rec("Koniec.", "e"), np.zeros(SR, np.int16)]))
lic = lambda: next((u["licencia"] for u in reversed(L) if "licencia" in u), {}); assert lic().get("stav") == "demo" and lic()["dni"] == 30, lic(); print("demo", lic()["dni"], "dní"); dikt()
cakaj(lambda: C.exists() or any(u.get("neiste") for u in L), 20, "diktát neprišiel"); print("diktát:", C.read_text().strip() if C.exists() else "čaká na Poslať (neistý hlas): " + next(u["neiste"] for u in L if u.get("neiste"))); assert not (K / "data/prijate").exists()
# začiatok skratkou bez slova Mayday, úpravy hlasom a slovník
import signal; (K / "nastavenia.json").write_text(json.dumps({"slovnik": {"chlieb": "CHLIEB"}})); C.unlink(missing_ok=True); L.clear(); tichu = lambda s: np.zeros(int(s * SR), np.int16); p.send_signal(signal.SIGINFO); cakaj(lambda: stav() == "zapisujem", 5, "skratka nezačala diktát")
hraj(np.concatenate([tichu(2.5), rec("Zajtra ráno kúp čerstvý chlieb a mlieko.", "f"), tichu(1.2), rec("Nový riadok.", "g"), tichu(1.2), rec("Potom zavolaj do firmy a potvrď termín.", "h"), tichu(1.2), rec("Táto veta je tu navyše.", "i"), tichu(1.2), rec("Zmaž poslednú vetu.", "j"), tichu(1.2), rec("Koniec.", "e"), tichu(1)]))
cakaj(lambda: C.exists() or any(u.get("neiste") for u in L), 20, "druhý diktát neprišiel"); q = C.read_text() if C.exists() else next(u["neiste"] for u in L if u.get("neiste")); print("skratka a úpravy:", repr(q)); assert q.count("\n") == 1 and "CHLIEB" in q and "navyše" not in q and "termín" in q, [u for u in L if "uroven" not in u]
# uprostred behu sa demo skončí: nový diktát sa nezačne a okno povie prečo
(K / "posun").write_text("40"); L.clear(); C.unlink(missing_ok=True); dikt(); cakaj(lambda: any("Demo sa skončilo" in u.get("sprava", "") for u in L) and lic().get("smie") is False, 20, "koniec dema nehlási"); assert not C.exists() and not any(u.get("stav") == "zapisujem" or u.get("neiste") for u in L); print("po 40 dňoch: diktát sa nezačal")
p.stdin.close(); p.wait(15); subprocess.run(["/usr/bin/security", "delete-generic-password", "-s", "sk.marv.kai-mayday.demo.skuska", "-a", "demo"], capture_output=True); print("OK čistá inštalácia")
