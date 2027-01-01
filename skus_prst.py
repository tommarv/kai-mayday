"""Overovač odpovedí s odtlačkom: skus_prst.py PRIECINOK (z okna v skúšobnom preklade). Bez priečinka použije vlastný kľúč."""
import base64, json, subprocess, sys, tempfile, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent / "kod")); import over_prst as O
T = Path(tempfile.mkdtemp()); X = ("q1", "Mám nahrať článok „Nikto nezavolal“ na marv.sk?", "Áno, nahraj", "zverejnenie"); ssl = lambda *a, **k: subprocess.run(["/usr/bin/openssl", *a], check=True, capture_output=True, **k)
def kluc(n): ssl("ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", T / f"{n}.s"); ssl("ec", "-in", T / f"{n}.s", "-pubout", "-out", T / f"{n}.pem"); return T / f"{n}.pem"
def sprava(n, k="a", cas=None, **z):
    d = dict(zip(("id", "text", "moznost", "druh"), X), cas=cas or int(time.time())) | z; (T / "d").write_bytes(b := (O.ZNACKA + json.dumps(d, ensure_ascii=False)).encode()); p = ssl("dgst", "-sha256", "-sign", T / f"{k}.s", T / "d").stdout
    (T / n).write_text(f"OTÁZKA q1: x\nODPOVEĎ: y\nPODPIS: {base64.b64encode(b).decode()}.{base64.b64encode(p).decode()}\n"); return T / n
def nie(co, *a, **k):
    try: O.over(*a, **k)
    except O.Neplati as e: print(f"  {co}: {e}"); return
    raise SystemExit(f"CHYBA, prešlo: {co}")
n = iter(range(99)); P = lambda: T / f"p{next(n)}"; A = kluc("a"); kluc("cudzi"); Z = dict(kluc=A, spravca=False)
if len(sys.argv) > 1:
    K = Path(sys.argv[1]); f = next(K.glob("prijate/*_prst.txt")); p = P(); assert O.over(f, *X, p, kluc=K / "k.pem", spravca=False)["moznost"] == X[2]; nie("opakovanie odpovede z okna", f, *X, p, kluc=K / "k.pem", spravca=False); print("  podpis z okna platí")
s = sprava("ok"); p = P(); O.over(s, *X, p, **Z); nie("opakovaná", s, *X, p, **Z)
nie("vypnuté", s, *X, P()); nie("kľúč nie je správcov", s, *X, P(), kluc=A)
(T / "bez").write_text("OTÁZKA q1: x\nODPOVEĎ: Áno, nahraj\n"); nie("podvrh bez podpisu", T / "bez", *X, P(), **Z)
nie("podvrh cudzím kľúčom", sprava("c", "cudzi"), *X, P(), **Z)
t = s.read_text(); i = t.index("PODPIS: ") + 60; (T / "zm").write_text(t[:i] + ("A" if t[i] != "A" else "B") + t[i + 1:]); nie("prepísaný obsah", T / "zm", *X, P(), **Z)
nie("iný text", s, X[0], "Mám zmazať web?", *X[2:], P(), **Z); nie("iná možnosť", s, *X[:2], "Áno, zmaž", X[3], P(), **Z); nie("iný druh", s, *X[:3], "mazanie", P(), **Z); nie("iné id", s, "q9", *X[1:], P(), **Z)
nie("stará", sprava("st", cas=int(time.time()) - 301), *X, P(), **Z); nie("z budúcnosti", sprava("bu", cas=int(time.time()) + 60), *X, P(), **Z); nie("platba", sprava("pl", druh="platba"), *X[:3], "platba", P(), **Z)
print("OK prst")
