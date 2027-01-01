"""Zabalí dist/KAI_Mayday_Mac_<verzia>.zip: hotová aplikácia, jadro a inštalátor. Bez hlasu, nahrávok, nastavení a diktátov."""
import sys, re, shutil, subprocess, tempfile, zipfile; from pathlib import Path
T = Path(__file__).resolve().parent; M = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else T.parent; L = T.parent
W = Path(tempfile.mkdtemp()); S = W / "m"; S.mkdir()
for n in ("kod", "ikona"): shutil.copytree(M / n, S / n, ignore=shutil.ignore_patterns("__pycache__"))
for n in ("postav.sh", "test_mayday.py"): shutil.copy2(M / n, S / n)
(S / "windows").mkdir(); shutil.copy2(M / "windows/okno.py", S / "windows/okno.py")      # skúška číta aj texty Windows okna
subprocess.run(["./postav.sh"], cwd=S, check=True, env={**__import__("os").environ, "MODUL": "/Applications/KAI Mayday"}, stdout=subprocess.DEVNULL)
V = re.search(r"ShortVersionString</key><string>([\d.]+)", (S / "postav.sh").read_text()).group(1); D = W / "KAI Mayday Mac"; A = D / "aplikacia"; A.mkdir(parents=True)
for n in ("Instaluj.command", "Odinstaluj.command", "CITAJ.txt"): shutil.copy2(T / n, D / n)
for n in ("Instaluj.command", "Odinstaluj.command"): (D / n).chmod(0o755)
subprocess.run(["ditto", S / "KAI Mayday.app", A / "KAI Mayday.app"], check=True); shutil.copy2(T / "poziadavky_sucty.txt", A)
for n in ("kod/mayday.py", "kod/demo.py", "kod/licencia.py", *(["kod/verejny.hex"] if (S / "kod/verejny.hex").exists() else []), "kod/model.py", "kod/hlas.py", "kod/ecapa.py", "kod/jazyky/sk.json", "kod/jazyky/en.json", "test_mayday.py"): (A / n).parent.mkdir(parents=True, exist_ok=True); shutil.copy2(S / n, A / n)
q = A / "kod/demo.py"; t = q.read_text("utf-8"); assert t.count("BALIK = False") == 1; q.write_text(t.replace("BALIK = False", "BALIK = True"), "utf-8")
(A / "modely/ecapa").mkdir(parents=True); [shutil.copy2(L / "modely/ecapa" / n, A / "modely/ecapa" / n) for n in ("embedding_model.ckpt", "ZDROJ.txt")]
for n in ("LICENSE.md", "LICENSE.en.md"): shutil.copy2(L.parent / "KAI_MAYDAY_GITHUB/repo" / n, D / n)
for n in ("TRETIE_STRANY.md", "THIRD_PARTY.en.md", "APACHE-2.0.txt"): shutil.copy2(L / "balik" / n, D / n)
shutil.copytree(T / "kolesa", A / "kolesa")
for p in D.glob("*.md"): [(D / o).stat() for o in re.findall(r"\]\(([\w.-]+)\)", p.read_text("utf-8"))]      # odkazy v licenciách musia viesť na priložené súbory
assert not [q for q in D.rglob("*") if "vydaj" in q.name or "vektory" in q.name or "tajny" in q.name]      # kľúče vydáva iba autor
zle = [str(p.relative_to(D)) for p in D.rglob("*") if p.is_file() and (p.suffix in (".npz", ".wav", ".log") or p.suffix != ".ckpt" and re.search(rb"/User[s]/\w|kovobe[l]|192\.16[8]|@gmai[l]|Tom\xc3\xa1[\xc5]|[kK]oleg[au]", p.read_bytes()))]; assert not zle, zle
subprocess.run(["codesign", "--verify", "--strict", A / "KAI Mayday.app"], check=True); (T / "dist").mkdir(exist_ok=True); z = T / f"dist/KAI_Mayday_Mac_{V}.zip"; z.unlink(missing_ok=True)
subprocess.run(["ditto", "-c", "-k", "--keepParent", "--norsrc", D, z], check=True); print(z, round(z.stat().st_size / 1e6, 2), "MB"); print("\n".join(zipfile.ZipFile(z).namelist()))
