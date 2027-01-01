"""KAI Mayday: overenie licenčného kľúča bez internetu. Iba overuje, kľúč vydať nevie, preto smie byť verejné.
Kľúč = „KAI1-“ + Base32(17 B údaje + 64 B podpis). Údaje: verzia 1 B, posledný platný deň 2 B (dni od 1. 1. 2026), zariadenie 10 B, číslo objednávky 4 B.
Podpis: ECDSA P-256 so SHA-256, r || s. Kód zariadenia = Base32(10 B odtlačku + 1 B kontrolný súčet), 18 znakov."""
import base64, hashlib, re
from datetime import date, timedelta
ZAC = date(2026, 1, 1)
P = 2**256 - 2**224 + 2**192 + 2**96 - 1; A = P - 3; N = 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551
B = 0x5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b
G = (0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296, 0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5)
def b32(b): return base64.b32encode(b).decode().rstrip("=")
def z32(s): s = re.sub(r"[\s\-–—]", "", s).upper(); return base64.b32decode(s + "=" * (-len(s) % 8))
def delene(s, n): return "-".join(s[i:i + n] for i in range(0, len(s), n))

def kod_zariadenia(id_systemu):
    """Mac: IOPlatformUUID, Windows: MachineGuid, Android: ANDROID_ID. Von ide iba odtlačok, z ktorého sa pôvodný údaj nedá prečítať."""
    h = hashlib.sha256(b"KAI Mayday zariadenie 1|" + id_systemu.strip().lower().encode()).digest()[:10]
    return kod_z(h)
def kod_z(h): return delene(b32(h + hashlib.sha256(h).digest()[:1]), 6)
def odtlacok(kod):
    b = z32(kod)
    if len(b) != 11 or hashlib.sha256(b[:10]).digest()[:1] != b[10:]: raise ValueError("kód zariadenia má preklep")
    return b[:10]

def _sucet(a, b):
    if a is None: return b
    if b is None: return a
    if a[0] == b[0]:
        if (a[1] + b[1]) % P == 0: return None
        k = (3 * a[0] * a[0] + A) * pow(2 * a[1], -1, P) % P
    else: k = (b[1] - a[1]) * pow(b[0] - a[0], -1, P) % P
    x = (k * k - a[0] - b[0]) % P; return x, (k * (a[0] - x) - a[1]) % P
def _krat(n, b):
    v = None
    while n: v = _sucet(v, b) if n & 1 else v; b = _sucet(b, b); n >>= 1
    return v
def podpis_sedi(verejny, data, podpis):
    """verejny = 64 B (x || y)"""
    if len(verejny) != 64 or len(podpis) != 64: return False
    Q = int.from_bytes(verejny[:32], "big"), int.from_bytes(verejny[32:], "big"); r, s = int.from_bytes(podpis[:32], "big"), int.from_bytes(podpis[32:], "big")
    if not (0 < r < N and 0 < s < N) or max(Q) >= P or (Q[1] ** 2 - Q[0] ** 3 - A * Q[0] - B) % P: return False
    w = pow(s, -1, N); e = int.from_bytes(hashlib.sha256(data).digest(), "big"); X = _sucet(_krat(e * w % N, G), _krat(r * w % N, Q))
    return X is not None and X[0] % N == r

def kupeny(kluc):
    """Kúpený kľúč KAI-XXXXX-XXXXX-XXXXX-XXXXX. Sám nič neodomkne: stránka marvtechnologies.sk ho priradí k zariadeniu a vráti licenciu KAI1-…"""
    return bool(re.fullmatch(r"KAI[A-Z2-7]{20}", re.sub(r"[\s\-–—]", "", kluc).upper()))
def aktivacia(kluc, kod, sk=True):
    """Stránka na overenie. Údaje sú za #, preto sa v adrese na server neposielajú. Pošle ich až tlačidlo na nej."""
    return f"https://marvtechnologies.sk/kai-mayday/{'aktivuj' if sk else 'activate'}.html#kod={kod}&kluc=KAI-{delene(re.sub(r'[^A-Z2-7]', '', kluc.upper())[3:], 5)}"

def over(kluc, kod, verejny, dnes=None):
    """verejny = 64 B autora, za nimi môže byť 64 B kľúča webu. Vráti (stav, posledný platný deň); stav: plati | skoncila | ine_zariadenie | neplatny"""
    try:
        k = re.sub(r"[\s\-–—]", "", kluc).upper()
        if not k.startswith("KAI1"): return "neplatny", None
        b = z32(k[4:]); d, p = b[:17], b[17:]
        if len(b) != 81 or d[0] != 1 or b32(b) != k[4:] or not any(podpis_sedi(verejny[i:i + 64], d, p) for i in range(0, len(verejny), 64)): return "neplatny", None
        do = ZAC + timedelta(days=int.from_bytes(d[1:3], "big"))
        if d[3:13] != odtlacok(kod): return "ine_zariadenie", do
        return ("plati" if (dnes or date.today()) <= do else "skoncila"), do
    except ValueError: return "neplatny", None
