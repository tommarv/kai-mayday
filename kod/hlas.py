"""Hlasový kód: porovná reč s odtlačkom naučeného hlasu. Odtlačok = 10. vrstva kódera Whispera (priemer a rozptyl), zmenšená na 60 čísel, ktoré odlišujú hovoriacich.
Zvuk sa neukladá. hlas/odtlacok.npz je z jeho nahrávok, hlas/zive.npz z učenia priamo cez jeho mikrofón. Nahrávku ani napodobeninu jeho hlasu to nerozozná."""
import numpy as np; from pathlib import Path
PRIECINOK = Path(__file__).resolve().parents[1] / "hlas"; SR = 16000
ZAPIS = Path(__import__("sys").argv[0]).name == "mayday.py"      # skúšky nesmú meniť vzor ECAPA
def orez(x):
    e = np.sqrt(np.convolve(x * x, np.ones(480) / 480, "same")); w = np.where(e > .05 * e.max())[0]
    return x[max(0, w[0] - 1600):w[-1] + 1600] if len(w) else x
class Hlas:
    def __init__(self, koder, zar):
        """Základ odtlacok.npz je z nahrávok jedného človeka. Bez neho (iný človek, Windows) rozhoduje ECAPA, ktorá o nikom nič nevie a stačí jej naučenie cez mikrofón."""
        self.k, self.zar, p = koder, zar, PRIECINOK / "odtlacok.npz"; self.zaklad = p.exists(); self.s = None
        if self.zaklad: z = np.load(p); self.mu, self.sd, self.W, self.s = z["mu"], z["sd"], z["W"], z["s"]
        self.moze = self.zaklad or (PRIECINOK.parent / "modely/ecapa/embedding_model.ckpt").exists(); self.nacitaj()
    def podpis(self): import hashlib; (PRIECINOK / "zive.sha256").write_text(hashlib.sha256((PRIECINOK / "zive.npz").read_bytes()).hexdigest() + "\n")
    def nacitaj(self):
        self.nacitaj_tien()
        """Overuje sa až po naučení cez mikrofón: samotné nahrávky z iného dňa a mikrofónu nestačia (chyba 14 až 19 %)."""
        p = PRIECINOK / "zive.npz"; self.nauceny = self.moze and p.exists(); self.v, self.prah = self.s, .5
        if ZAPIS and p.exists() and not (PRIECINOK / "zive.sha256").exists(): self.podpis()      # vzor spred verzie 1.8
        if self.nauceny and not self.zaklad:
            z = np.load(p); self.nauceny = z["s"].shape[1] == 192; self.v, self.prah = z["s"], .46; return
        if self.nauceny: z = np.load(p); self.v, self.prah = np.concatenate([self.s, z["s"]]), min(.46, float(z["prah"]))      # 109 viet cudzích umelých hlasov malo proti živému vzoru najviac 0,42
    def odtlacok(self, x):
        """60 čísel (ECAPA 192) a dĺžka reči v sekundách"""
        if not self.zaklad: x = orez(np.asarray(x, np.float32))[:8 * SR]; e = self.ecapa(x); return (np.zeros(192, np.float32) if e is None else e), len(x) / SR
        import torch; from whisper.audio import log_mel_spectrogram; F = torch.nn.functional
        x = orez(np.asarray(x, np.float32))[:8 * SR]; n = len(x); x = np.pad(x * (.5 / max(float(np.abs(x).max()), 1e-4)), (0, -n % SR)); k = self.k
        with torch.no_grad():
            h = log_mel_spectrogram(torch.from_numpy(x.astype(np.float32)), 128)[None].to(self.zar).to(k.conv1.weight.dtype); h = F.gelu(k.conv2(F.gelu(k.conv1(h)))).permute(0, 2, 1); h = h + k.positional_embedding[:h.shape[1]]
            for b in k.blocks[:10]: h = b(h)
            h = h[0, :max(2, n // 320)].float(); o = torch.cat([h.mean(0), h.std(0)]).cpu().numpy()
        e = (o - self.mu) / self.sd @ self.W; return e / np.linalg.norm(e), n / SR
    # ECAPA meria potichu popri, o ničom nerozhoduje: vzor vznikne z učenia, inak z 8 dlhších viet so zhodou aspoň 0,70. Ukladajú sa iba čísla.
    def nacitaj_tien(self):
        p = PRIECINOK / "ecapa.npz"; self.t, self.tn = None, 0
        if p.exists(): z = np.load(p); self.t, self.tn = z["t"], int(z["n"])
    def ecapa(self, x):
        if not hasattr(self, "ec"):
            try: import ecapa; self.ec = ecapa.Odtlacok(self.zar)
            except Exception as e: self.ec = None; print("ecapa nejde:", e, flush=True, file=__import__("sys").stderr)
        x = orez(np.asarray(x, np.float32))[:8 * SR]; return self.ec(x) if self.ec and len(x) > .5 * SR else None
    def uloz_tien(self, E):
        if not ZAPIS: return
        self.t, self.tn = np.sum(E, 0) + (0 if self.t is None else self.t), self.tn + len(E); PRIECINOK.mkdir(exist_ok=True); np.savez(PRIECINOK / "ecapa.npz", t=self.t, n=self.tn)
    def tien(self, x, z, s):
        """text do záznamu"""
        if not self.zaklad: return ""      # rozhoduje sama, niet čo porovnávať
        e = self.ecapa(x)
        if e is None: return ""
        if self.tn < 8:
            if z >= .7 and s >= 2: self.uloz_tien([e])
            return f", ecapa sa učí {self.tn}/8"
        return f", ecapa {float(self.t @ e / np.linalg.norm(self.t)):.2f}"
    def zhoda(self, e):
        c = float((self.v @ e).max())
        return c if self.zaklad else float(np.interp(c, [-1, 0, .25, .35, .45, .7, 1], [-1, 0, .40, .52, .65, .85, 1]))      # ECAPA prepočítaná na rovnakú stupnicu; 179 viet cudzích hlasov malo surovo najviac 0,44, hranicu 0,65 neprešla ani jedna; vlastná pokojná reč 100 %, veselá 74 %
    def uc(self, E):
        """zo zoznamu odtlačkov spraví živý vzor a prah; vráti, či sa vzorky na seba dosť podobajú"""
        E = np.stack(E); z = np.array([float(E[i] @ (m := np.delete(E, i, 0).mean(0)) / np.linalg.norm(m)) for i in range(len(E))]); self.vzorky = z
        if np.median(z) < (.55 if self.zaklad else .4): return False
        s = E.mean(0); PRIECINOK.mkdir(exist_ok=True); np.savez(PRIECINOK / "zive.npz", s=(s / np.linalg.norm(s))[None].astype(np.float32), prah=np.clip(np.quantile(z, .1) - .05, .42, .46)); self.podpis(); self.nacitaj(); return True
