"""Proces s modelom prepisu. Spúšťa ho kod/mayday.py a po dlhšom tichu ho ukončí, lebo iba koniec procesu vráti pamäť.
Dnu: riadok JSON {"co", "n", …} a n čísel float32. Von: riadok JSON. Zavretý vstup = koniec, preto neostane visieť."""
import sys, os, json, numpy as np
def main():
    von = os.fdopen(os.dup(1), "w", encoding="utf-8", buffering=1); os.dup2(2, 1)      # knižnice nesmú písať do odpovedí
    dnu = sys.stdin.buffer
    import mayday as M; P = M.whisper_prepis(); von.write('{"ok": true}\n')
    while r := dnu.readline():
        q = json.loads(r); b = dnu.read(4 * q["n"])
        if len(b) < 4 * q["n"]: return
        x = np.frombuffer(b, np.float32).copy()
        try:
            if q["co"] == "prepis": M.NAST = q["nast"]; o = {"t": P(x, q["kratky"])}
            elif q["co"] == "odtlacok": e, s = P.hlas.odtlacok(x); o = {"e": e.tolist(), "s": float(s)}
            else: e = P.hlas.ecapa(x); o = {"e": None if e is None else np.asarray(e).tolist()}
        except Exception as e: o = {"chyba": f"{type(e).__name__}: {e}"[:200]}
        von.write(json.dumps(o, ensure_ascii=False) + "\n")
if __name__ == "__main__": main()
