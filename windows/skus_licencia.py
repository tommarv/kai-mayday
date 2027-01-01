"""Okno Windows a licencia bez mikrofónu a registra: skúšobný verejný kľúč, záznam v dočasnom priečinku. Spúšťa sa aj na Macu."""
import json, os, sys, tempfile; from pathlib import Path
T = Path(__file__).resolve().parent; M0 = T.parent; W = Path(tempfile.mkdtemp()); (W / "mayday").mkdir(); os.symlink(M0 / "kod", W / "mayday/kod"); os.symlink(T / "okno.py", W / "okno.py"); sys.path.insert(0, str(M0 / "kod")); sys.path.insert(0, str(T))
import demo as D, mayday as M; V = json.loads((M0 / "vektory_skuska.json").read_text()); d = [400]; M.MOD = W / "mayday"; M.KOREN = M.MOD / "data"
D.tento = lambda: D.Licencovanie(V["kod"], [D.Subor(W / "a.txt"), D.Subor(W / "b.txt")], W / "licencia.txt", bytes.fromhex(V["verejny_hex"]), lambda: d[0])
import okno as O; O.NASTAV = W / "mayday/nastavenia.json"; a = O.Aplikacia(O.Bez(), lambda t: None); assert a.licencia["dni"] == 30; d[0] = 440; a.obnov_licenciu(); assert not a.licencia["smie"]; assert "nesedí" in a.kluc("KAI1-A"); d[0] = D.den(D.date(2027, 5, 1)); assert "2028-01-01" in a.kluc(V["kluc"] + "\n") and a.licencia["smie"]
a.rad.put((a.beh, {"licencia": {**a.licencia, "stav": "demo", "dni": 2}})); a.spracuj(); assert a.licencia["dni"] == 2; u = O.mail("ABC"); assert u.startswith("mailto:info@marvtechnologies.sk?") and "ABC" in u and " " not in u; print("OK okno Windows, licencia")
if "--okno" in sys.argv:      # celé okno aj okno licencie sa naozaj postavia, bez mikrofónu
    import tkinter as tk; O.Aplikacia.zapni = lambda s: None; K = []; L0 = O.licencia_okno; W0 = tk.Tk.mainloop
    def slucka(r, n=0):
        def tx(w):
            try: return str(w.cget("text"))
            except tk.TclError: return ""
        def texty(w): return [tx(x) for x in vsetky(w)]
        r.update_idletasks(); t = texty(r); assert "Licencia…" in t and any("Licencia platí" in x for x in t), t; next(w for w in vsetky(r) if tx(w) == "Licencia…").invoke(); r.update_idletasks(); t = texty(r); assert "Kúpiť licenciu, 10 € na rok" in t and "Vložiť kľúč" in t and "Obchodné podmienky" in t, t; assert O.podmienky().endswith("/podmienky.html"); K.append((r.winfo_reqwidth(), r.winfo_reqheight())); r.destroy()
    def vsetky(w): return [w] + [x for c in w.winfo_children() for x in vsetky(c)]
    tk.Tk.mainloop = slucka; O.okno(O.Bez()); print("OK postavené okno", K)
