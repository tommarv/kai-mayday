"""Zmeria pamäť (footprint ako v Monitore aktivity) a procesor častí KAI Mayday. Iba číta. Použitie: zmeraj_zataz.py [sekundy]"""
import json, re, subprocess as s, sys, time
from pathlib import Path
CASTI = {"okno": "KAI Mayday.app/Contents/MacOS/Mayday", "prepis a hlas": "mayday/kod/mayday.py", "model prepisu": "mayday/kod/model.py", "moj hlas": "odpoved/hlasnik.py", "cakanie": "cakaj_na_diktat.py", "moment": "moment.py"}
def sh(*a): return s.run(a, capture_output=True, text=True).stdout
def pids():
    r = {}
    for l in sh("ps", "-axo", "pid=,comm=,args=").splitlines():
        if "zsh" in l.split()[1] or "zmeraj_zataz" in l: continue
        for k, v in CASTI.items():
            if v in l: r[int(l.split()[0])] = k
    return r
def vzorka(p):
    o = sh("top", "-l", "2", "-s", "1", "-stats", "pid,cpu,mem", *sum((["-pid", str(x)] for x in p), [])); m = {}
    for l in o.splitlines():
        g = re.match(r"\s*(\d+)\*?\s+([\d.]+)\s+([\d.]+)([BKMG])", l)
        if g and int(g[1]) in p: m[p[int(g[1])]] = (float(g[2]), float(g[3]) * {"B": 1/1048576, "K": 1/1024, "M": 1, "G": 1024}[g[4]])
    return m
if __name__ == "__main__":
    k = time.time() + int(sys.argv[1] if len(sys.argv) > 1 else 40); v = []
    while time.time() < k: v.append({"t": round(time.time(), 1), **vzorka(pids())})
    f = Path(__file__).parent / "merania" / time.strftime("%Y%m%d_%H%M%S.json"); f.write_text(json.dumps(v))
    for c in CASTI:
        x = [a[c] for a in v if c in a]
        if x: print(f"{c:14} pamäť {sum(b for _, b in x)/len(x):6.0f} MB (max {max(b for _, b in x):.0f})  procesor {sum(a for a, _ in x)/len(x):5.1f} % jadra (max {max(a for a, _ in x):.0f})")
    print("vzoriek", len(v), f)
