"""Hlasový vzor autora ani jeho nahrané hlášky v balíku nie sú, hlas pozná ECAPA (Apache 2.0) po polminútovom naučení. Zabalí dist/KAI_Mayday_Windows_<verzia>.zip. Naživo naučený hlas (zive.npz), nahrávky ani diktáty do balíka nejdú."""
import zipfile; from pathlib import Path
T = Path(__file__).resolve().parent; M = T.parent; V = "0.7"; (T / "dist").mkdir(exist_ok=True); z = T / f"dist/KAI_Mayday_Windows_{V}.zip"; A = "KAI Mayday Windows/"
crlf = lambda p, bom=False: (b"\xef\xbb\xbf" if bom else b"") + p.read_text("utf-8").replace("\r\n", "\n").replace("\n", "\r\n").encode("utf-8")
with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as o:
    for n in ("Instaluj.cmd", "Odinstaluj.cmd", "instaluj.ps1"): assert (T / n).read_bytes().isascii(), n; o.writestr(A + n, crlf(T / n))
    o.writestr(A + "CITAJ.txt", crlf(T / "CITAJ.txt", True))
    for n in ("okno.py", "pripravit.py", "poziadavky_sucty.txt"): o.write(T / n, A + "aplikacia/" + n)
    for n in ("LICENSE.md", "LICENSE.en.md"): o.write(M.parent / "KAI_MAYDAY_GITHUB/repo" / n, A + n)
    for n in ("TRETIE_STRANY.md", "THIRD_PARTY.en.md", "APACHE-2.0.txt"): o.write(M / "balik" / n, A + n)
    for p in (M / "mac/kolesa").glob("*.whl"): o.write(p, A + "aplikacia/kolesa/" + p.name)
    o.write(M / "ikona/Mayday.ico", A + "aplikacia/Mayday.ico")
    for n in ("kod/mayday.py", "kod/demo.py", "kod/licencia.py", *(["kod/verejny.hex"] if (M / "kod/verejny.hex").exists() else []), "kod/hlas.py", "kod/ecapa.py", "kod/jazyky/sk.json", "kod/jazyky/en.json", "modely/ecapa/embedding_model.ckpt", "modely/ecapa/ZDROJ.txt"): o.writestr(A + "aplikacia/mayday/" + n, (M / n).read_text("utf-8").replace("BALIK = False", "BALIK = True")) if n == "kod/demo.py" else o.write(M / n, A + "aplikacia/mayday/" + n)
with zipfile.ZipFile(z) as o: assert not [n for n in o.namelist() if n.endswith((".npz", ".wav", ".log")) or "nastavenia" in n or "vydaj" in n or "vektory" in n]
print(z, round(z.stat().st_size / 1e6, 2), "MB"); print("\n".join(zipfile.ZipFile(z).namelist()))
