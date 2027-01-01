"""Skúška spánku modelu so syntetickým hlasom v skutočnom čase, bez mikrofónu: prvé „Mayday“ po prebudení sa nesmie stratiť.
Použitie: skus_spanok.py [priečinok s modulom]. Nespúšťaj, kým beží živá aplikácia, v pamäti by boli dva modely."""
import sys, time, re, subprocess, tempfile, threading, wave, numpy as np; from pathlib import Path
K = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent).resolve(); sys.path.insert(0, str(K / "kod")); import mayday as M
T = Path(tempfile.mkdtemp()); SR = 16000; g = np.random.default_rng(1)
def mb(p):
    o = subprocess.run(["footprint", "-p", str(p)], capture_output=True, text=True).stdout; r = re.search(r"Footprint:\s*([\d.]+)\s*(KB|MB|GB)", o); return round(float(r[1]) * {"KB": 1 / 1024, "MB": 1, "GB": 1024}[r[2]])
def rec(t, n):
    f = T / f"{n}.wav"; subprocess.run(["say", "-v", "Laura", "-o", str(f), "--data-format=LEI16@16000", t], check=True); w = wave.open(str(f)); return np.frombuffer(w.readframes(w.getnframes()), np.int16)
def prud(*k): return np.concatenate([x if not isinstance(x, (int, float)) else g.normal(0, 8, int(x * SR)).astype(np.int16) for x in k])
M.NAST = {"rec": "sk"}; import os; t = time.time(); P = M.Vzdialeny(); print(f"štart {time.time() - t:.1f} s, malý proces {mb(os.getpid())} MB, model {mb(P.p.pid)} MB", flush=True)
x = rec("Dobrý deň, dnes skúšame prepis reči na text.", "a").astype(np.float32) / 32768; a = P(x, False); print("prepis:", a); assert "prepis" in a.lower()
if P.hlas.zaklad or P.hlas.moze:
    e, s = P.hlas.odtlacok(x); e2, _ = P.hlas.odtlacok(x); assert abs(np.linalg.norm(e) - 1) < .02 and float(e @ e2) > .999, "odtlačok"; print("odtlačok:", len(e), "čísel, zhoda cudzieho umelého hlasu", round(P.hlas.zhoda(e), 2) if P.hlas.nauceny else "-")
pid = P.p.pid; P.naposledy = 0; assert P.spi() and not P.bdie(); time.sleep(.5); assert subprocess.run(["ps", "-p", str(pid)], capture_output=True).returncode; print("spí, ostal malý proces", mb(os.getpid()), "MB", flush=True)
assert P(x, False) == a; P.p.kill(); P.p.wait(); assert P(x, False) == a; print("po prebudení aj po páde modelu rovnaký text")
L = []; P.hlas.nauceny = P.hlas.moze = False; k = T / "prijate"; m = M.Modul(P, lambda **u: L.append((time.time(), u)), k, denn=lambda *a: print("  ", *a)); th = threading.Thread(target=m.slucka, daemon=True); th.start()
for i, kusy in enumerate([(1, rec("Mayday.", "m"), 1.5, rec("Kúp chlieb a mlieko.", "b"), 1, rec("Koniec.", "k"), 2), (1, rec("Mayday, zavolaj zajtra ráno do firmy, koniec.", "c"), 2)]):
    P.naposledy = 0; P.ukonci(); z = prud(*kusy); t0 = time.time()
    for j in range(0, len(z) - 480, 480):
        m.ramec(z[j:j + 480]); d = t0 + (j + 480) / SR - time.time(); time.sleep(max(0, d))
    t1 = time.time()
    while not m.d.neiste and time.time() - t1 < 15: time.sleep(.1); m.ramec(g.normal(0, 8, 480).astype(np.int16))
    assert m.d.neiste and len(list(k.glob("*.txt"))) == i, "bez naučeného hlasu sa nesmie odoslať samo"; m.prikaz("odosli")      # kliknutie na Poslať
    while len(list(k.glob("*.txt"))) <= i and time.time() - t1 < 15: time.sleep(.1)
    f = sorted(k.glob("*.txt")); assert len(f) == i + 1, [u for _, u in L if "uroven" not in u]; print(f"{i + 1}. zo spánku: {f[-1].read_text().strip()} (odoslané {max(0, time.time() - t1):.1f} s po konci zvuku)", flush=True)
t = "\n".join(f.read_text().lower() for f in f); assert "chlieb" in t and "mlieko" in t and "firm" in t and "mayday" not in t and "koniec" not in t; P.ukonci(); print("OK spánok")
