"""Odtlačok hovoriaceho modelom ECAPA-TDNN (speechbrain/spkrec-ecapa-voxceleb, Apache 2.0) iba cez torch, bez balíka speechbrain. 192 čísel s dĺžkou 1."""
import torch, numpy as np; from torch import nn; from pathlib import Path
F = nn.functional; SUBOR = Path(__file__).resolve().parents[1] / "modely/ecapa/embedding_model.ckpt"
class Kon(nn.Module):
    def __init__(s, a, b, k=1, d=1): super().__init__(); s.conv = nn.Conv1d(a, b, k, dilation=d); s.p = d * (k - 1) // 2
    def forward(s, x): return s.conv(F.pad(x, (s.p, s.p), mode="reflect") if s.p else x)
class Nor(nn.Module):
    def __init__(s, n): super().__init__(); s.norm = nn.BatchNorm1d(n)
    def forward(s, x): return s.norm(x)
class Tdnn(nn.Module):
    def __init__(s, a, b, k=1, d=1): super().__init__(); s.conv, s.norm = Kon(a, b, k, d), Nor(b)
    def forward(s, x): return s.norm(F.relu(s.conv(x)))
class Res2(nn.Module):
    def __init__(s, n, k, d): super().__init__(); s.blocks = nn.ModuleList([Tdnn(n // 8, n // 8, k, d) for _ in range(7)])
    def forward(s, x):
        c = x.chunk(8, 1); y = [c[0], s.blocks[0](c[1])]
        for i in range(2, 8): y.append(s.blocks[i - 1](c[i] + y[-1]))
        return torch.cat(y, 1)
class Se(nn.Module):
    def __init__(s, n): super().__init__(); s.conv1, s.conv2 = Kon(n, 128), Kon(128, n)
    def forward(s, x): return x * torch.sigmoid(s.conv2(F.relu(s.conv1(x.mean(2, keepdim=True)))))
class Blok(nn.Module):
    def __init__(s, n, k, d): super().__init__(); s.tdnn1, s.res2net_block, s.tdnn2, s.se_block = Tdnn(n, n), Res2(n, k, d), Tdnn(n, n), Se(n)
    def forward(s, x): return s.se_block(s.tdnn2(s.res2net_block(s.tdnn1(x)))) + x
class Asp(nn.Module):
    def __init__(s, n): super().__init__(); s.tdnn, s.conv = Tdnn(3 * n, 128), Kon(128, n)
    def forward(s, x):
        st = lambda w: (m := (w * x).sum(2, keepdim=True), ((w * (x - m) ** 2).sum(2, keepdim=True)).clamp(1e-12).sqrt())
        m, o = st(torch.full_like(x[:, :1], 1 / x.shape[2])); a = s.conv(torch.tanh(s.tdnn(torch.cat([x, m.expand_as(x), o.expand_as(x)], 1)))); return torch.cat(st(a.softmax(2)), 1)
class Ecapa(nn.Module):
    def __init__(s):
        super().__init__(); s.blocks = nn.ModuleList([Tdnn(80, 1024, 5), Blok(1024, 3, 2), Blok(1024, 3, 3), Blok(1024, 3, 4)]); s.mfa, s.asp, s.asp_bn, s.fc = Tdnn(3072, 3072), Asp(3072), Nor(6144), Kon(6144, 192)
    def forward(s, x):
        y = []
        for b in s.blocks: x = b(x); y.append(x)
        return s.fc(s.asp_bn(s.asp(s.mfa(torch.cat(y[1:], 1)))))[:, :, 0]
def filtre():
    mel = lambda f: 2595 * np.log10(1 + f / 700); hz = 700 * (10 ** (np.linspace(0, mel(8000), 82) / 2595) - 1); b = np.diff(hz)[:-1]; sk = (np.linspace(0, 8000, 201)[None] - hz[1:-1, None]) / b[:, None]
    return torch.tensor(np.maximum(0, np.minimum(sk + 1, 1 - sk)), dtype=torch.float32)
class Odtlacok:
    def __init__(s, zar="cpu"):
        s.m = Ecapa(); s.m.load_state_dict(torch.load(SUBOR, map_location="cpu", weights_only=True)); s.m.eval().to(zar); s.zar, s.f, s.w = zar, filtre(), torch.hamming_window(400)
    def __call__(s, x):
        with torch.inference_mode():
            p = torch.stft(torch.from_numpy(np.ascontiguousarray(x, np.float32)), 400, 160, 400, s.w, center=True, pad_mode="constant", return_complex=True).abs() ** 2
            d = 10 * torch.log10((s.f @ p).clamp(1e-10)); d = d.clamp(min=float(d.max()) - 80); e = s.m((d - d.mean(1, keepdim=True))[None].to(s.zar))[0].cpu().numpy(); return e / np.linalg.norm(e)
