"""Z nainštalovaného čistého Whisperu spraví hotový balíček (wheel), aby sa pri inštalácii nič nezostavovalo. Každý súbor overí podľa RECORD. Nič nesťahuje."""
import base64, csv, hashlib, sys, zipfile; from importlib.metadata import distribution; from pathlib import Path
d = distribution("openai-whisper"); K = Path(d.locate_file("")); I = f"openai_whisper-{d.version}.dist-info"; V = Path(__file__).resolve().parent / "kolesa"; V.mkdir(exist_ok=True)
h = lambda b: "sha256=" + base64.urlsafe_b64encode(hashlib.sha256(b).digest()).rstrip(b"=").decode()
S = {}
for n, s, _ in csv.reader((K / I / "RECORD").read_text().splitlines()):
    if "__pycache__" in n or n.startswith("..") or n.split("/")[-1] in ("RECORD", "INSTALLER", "REQUESTED", "direct_url.json"): continue
    b = (K / n).read_bytes(); assert s == h(b), f"zmenený súbor {n}"; S[n] = b
assert "Root-Is-Purelib: true" in S[f"{I}/WHEEL"].decode() and "py3-none-any" in S[f"{I}/WHEEL"].decode()
R = "".join(f"{n},{h(b)},{len(b)}\n" for n, b in sorted(S.items())) + f"{I}/RECORD,,\n"; z = V / f"openai_whisper-{d.version}-py3-none-any.whl"
with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as o:
    for n, b in [*sorted(S.items()), (f"{I}/RECORD", R.encode())]: o.writestr(zipfile.ZipInfo(n, (2025, 6, 25, 0, 0, 0)), b, zipfile.ZIP_DEFLATED)
print(z.name, len(S), "súborov", hashlib.sha256(z.read_bytes()).hexdigest())
