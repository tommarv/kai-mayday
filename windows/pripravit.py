"""Posledný krok inštalácie: stiahne model prepisu (1,5 GB, whisper overí kontrolný súčet) a zmeria rýchlosť."""
import os, sys, time; from pathlib import Path
K = Path(__file__).resolve().parent; os.environ.setdefault("XDG_CACHE_HOME", str(K / "model")); sys.path.insert(0, str(K / "mayday/kod"))
try: import torch, sounddevice, tkinter
except (ImportError, OSError) as e: print(f"\nChýba časť systému: {e}\nNajčastejšie pomôže nainštalovať Microsoft Visual C++ Redistributable (x64) a spustiť inštaláciu znova."); sys.exit(1)
import numpy as np, mayday as M
print("Grafická karta:", torch.cuda.get_device_name(0) if torch.cuda.is_available() else "nenašla sa NVIDIA, prepis pôjde na procesore a bude pomalší", flush=True)
p = M.whisper_prepis(); x = np.random.default_rng(0).normal(0, .05, 48000).astype(np.float32); t = time.time(); p(x, True); print(f"Jeden prepis trvá {time.time() - t:.1f} s. Hotovo.")
