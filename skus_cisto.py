"""Skúška čistej inštalácie pre cudzí počítač: priečinok bez hlasu a nastavení, syntetický hlas sa naučí a nadiktuje vetu. Bez okna a mikrofónu. Použitie: skus_cisto.py PRIEČINOK"""
import sys, time, json, subprocess, tempfile, threading, wave, numpy as np; from pathlib import Path
K = Path(sys.argv[1]).resolve(); SR = 16000; T = Path(tempfile.mkdtemp()); g = np.random.default_rng(2); L = []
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
hraj(np.concatenate([np.zeros(2 * SR, np.int16), rec("Mayday, kúp chlieb a mlieko a zavolaj zajtra do firmy.", "d"), np.zeros(SR, np.int16), rec("Koniec.", "e")])); D = K / "data/prijate"
cakaj(lambda: D.exists() and list(D.glob("*.txt")) or any(u.get("neiste") for u in L), 20, "diktát neprišiel"); f = list(D.glob("*.txt")) if D.exists() else []
print("diktát:", f[0].read_text().strip() if f else "čaká na Poslať (neistý hlas): " + next(u["neiste"] for u in L if u.get("neiste"))); p.stdin.close(); p.wait(15); print("OK čistá inštalácia")
