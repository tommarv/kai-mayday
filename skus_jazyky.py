"""Diktát v inej reči cez skutočný prepis. Hovorí systémový hlas počítača (say), nie živý človek, preto to nič nehovorí o rozoznaní hlasu ani o prízvuku. Nemecký hlas číta „Mayday“ po svojom a prepis ho nespozná, preto ho pri nemčine hovorí anglický."""
import sys, subprocess, tempfile, numpy as np; from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent / "kod")); import mayday as M, whisper
T = Path(tempfile.mkdtemp()); SR = 16000; P = M.whisper_prepis(); zle = 0
def rec(hlas, t):
    f = T / "a.aiff"; subprocess.run(["say", "-v", hlas, "-o", str(f), t], check=True); x = whisper.load_audio(str(f)); return .3 * x / max(1e-4, np.abs(x).max())
def beh(nast, hlas, vety):
    """vráti odoslané texty; medzi vetami 1 s ticha"""
    M.NAST = nast; k = Path(tempfile.mkdtemp()); L = []; m = M.Modul(P, lambda **u: L.append(u), k); m.d.moj, m.d.z, m.d.s = (lambda *_: True), 1, 1; g = np.random.default_rng(0)
    for v in vety:
        x = np.concatenate([rec("Samantha" if v == "Mayday." and hlas == "Anna" else hlas, v), np.zeros(SR)]); x = ((x + g.normal(0, .0008, len(x))) * 32767).astype(np.int16)
        for i in range(0, len(x) - 480, 480):
            m.ramec(x[i:i + 480])
            while not m.f.empty():
                u = m.f.get()
                if isinstance(u, tuple) and len(u) == 3: m.d.usek(u[0], False, u[2])
                elif isinstance(u, tuple): getattr(m, u[0])(u[1])
    return [p.read_text("utf-8").strip() for p in sorted(k.glob("*.txt"))], m.d.zapis
EN = {"rec": "en"}; n = 0
for h in ("Samantha", "Daniel", "Karen", "Moira"):
    for v, kon in ((["Mayday.", "Please open the project and check the last test.", "Over and out."], True), (["Mayday.", "Send the report to the team on Friday. Over and out."], True), (["Mayday.", "The game is over.", "We talked it over and went out."], False), (["Good morning.", "It is over.", "Over and out."], False)):
        r, zapis = beh(EN, h, v); ok = (len(r) == 1 and not zapis) if kon else not r; n += 1; zle += not ok; print("ok " if ok else "ZLE", h, v, "->", r, flush=True)
for nast, h, v in (({"rec": "de"}, "Anna", ["Mayday.", "Bitte öffne das Projekt und prüfe den letzten Test.", "Over and out."]), ({"rec": "de", "slova": {"de": {"start": "Mayday", "koniec": "Ende der Nachricht"}}}, "Anna", ["Mayday.", "Bitte öffne das Projekt.", "Ende der Nachricht."])):
    r, zapis = beh(nast, h, v); ok = len(r) == 1 and not zapis; n += 1; zle += not ok; print("ok " if ok else "ZLE", h, v, "->", r, flush=True)
print(f"správne {n - zle} z {n}, syntetický hlas")
