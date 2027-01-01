#!/usr/bin/python3
"""Overí odpoveď na dôležitú otázku potvrdenú odtlačkom v KAI Mayday.

  /usr/bin/python3 -I "/Library/Application Support/KAI Mayday/over_prst.py" SUBOR ID "PRESNÝ TEXT OTÁZKY" "MOŽNOSŤ" DRUH

ID, text, možnosť aj druh zadá ten, kto sa pýtal, zo svojho, nie zo súboru. Návratový kód 0 = platí, raz. Čokoľvek iné = neplatí.
Kým správca Macu neuloží verejný kľúč (zapni_prst.sh), neplatí nič. Platby sa takto nepotvrdzujú nikdy."""
import base64, json, os, re, stat, subprocess, sys, tempfile, time
from pathlib import Path

KLUC = Path("/Library/Application Support/KAI Mayday/dolezite.pem")
ZNACKA = "KAI-MAYDAY-DOLEZITE-1\n"; PLATI = 300
DRUHY = {"zverejnenie", "mail", "mazanie", "server"}      # platba tu nie je zámerne


class Neplati(Exception): pass


def spravcov(p):
    """kľúč aj priečinok patria správcovi a nikto iný doň nezapíše"""
    for x in (p, p.parent):
        try: s = os.lstat(x)
        except OSError: raise Neplati("potvrdenie odtlačkom je vypnuté")
        if s.st_uid or s.st_mode & (stat.S_IWGRP | stat.S_IWOTH) or stat.S_ISLNK(s.st_mode): raise Neplati("verejný kľúč nepatrí správcovi")


def podpis_sedi(kluc, data, podpis):
    with tempfile.TemporaryDirectory() as d:
        a, b = Path(d) / "d", Path(d) / "p"; a.write_bytes(data); b.write_bytes(podpis)
        return subprocess.run(["/usr/bin/openssl", "dgst", "-sha256", "-verify", str(kluc), "-signature", str(b), str(a)], capture_output=True).returncode == 0


def over(subor, id, text, moznost, druh, pouzite, kluc=KLUC, teraz=None, spravca=True):
    if druh not in DRUHY: raise Neplati("tento druh sa odtlačkom nepotvrdzuje")
    if spravca: spravcov(kluc)
    m = re.findall(r"^PODPIS: ([A-Za-z0-9+/=]+)\.([A-Za-z0-9+/=]+)$", Path(subor).read_text("utf-8"), re.M)
    if len(m) != 1: raise Neplati("odpoveď nie je podpísaná")
    try: data, podpis = (base64.b64decode(x, validate=True) for x in m[0])
    except ValueError: raise Neplati("podpis sa nedá prečítať")
    if not podpis_sedi(kluc, data, podpis): raise Neplati("podpis nesedí")
    try:
        t = data.decode(); assert t.startswith(ZNACKA); d = json.loads(t[len(ZNACKA):])
        ma, ca = (d["id"], d["text"], d["moznost"], d["druh"]), d["cas"]; assert type(ca) is int
    except (ValueError, KeyError, TypeError, AssertionError): raise Neplati("podpísaný obsah má zlý tvar")
    if ma != (id, text, moznost, druh): raise Neplati("podpísané je niečo iné, než na čo si sa pýtal")
    v = int(teraz or time.time()) - ca
    if not -5 <= v <= PLATI: raise Neplati("odpoveď je stará alebo z budúcnosti")
    if not re.fullmatch(r"[A-Za-z0-9_-]{1,80}", id): raise Neplati("zlé id")
    Path(pouzite).mkdir(parents=True, exist_ok=True)
    try: os.close(os.open(Path(pouzite) / id, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600))      # druhý raz už nie
    except FileExistsError: raise Neplati("odpoveď už bola použitá")
    return d


if __name__ == "__main__":
    if len(sys.argv) != 6: sys.exit(__doc__)
    try: d = over(*sys.argv[1:], Path.home() / "Library/Application Support/KAI Mayday/pouzite")
    except (Neplati, OSError, ValueError) as e: print("NEPLATÍ:", e); sys.exit(1)
    print("PLATÍ:", d["moznost"])
