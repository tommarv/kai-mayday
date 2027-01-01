# Cudzie súčasti v inštalačnom balíku

## Priložené v balíku

| Súčasť | Na čo | Licencia |
|---|---|---|
| [ECAPA-TDNN](https://huggingface.co/speechbrain/spkrec-ecapa-voxceleb) od SpeechBrain, váhy `embedding_model.ckpt` bez zmeny, verzia a kontrolný súčet sú v `ZDROJ.txt` vedľa modelu | odhad, kto hovorí | Apache 2.0, text je v [APACHE-2.0.txt](APACHE-2.0.txt) |
| [openai-whisper](https://github.com/openai/whisper) 20250625, kód bez zmeny ako hotový balíček v `kolesa/` | prepis reči | MIT, © OpenAI; text je vnútri balíčka v `dist-info/licenses/LICENSE` |

## Stiahnuté pri inštalácii

| Súčasť | Na čo | Licencia |
|---|---|---|
| uv (Mac aj Windows) | inštalácia | Apache 2.0 alebo MIT |
| Python 3.11 | beh programu | PSF |
| Model Whisper large-v3-turbo | prepis reči | MIT |
| PyTorch | výpočty | BSD a Apache 2.0 |
| NumPy | výpočty | BSD-3-Clause a ďalšie voľné licencie |
| numba, llvmlite | potrebuje ich Whisper | BSD, llvmlite aj Apache 2.0 s výnimkou LLVM |
| tiktoken | potrebuje ho Whisper | MIT |
| sounddevice (iba Windows) | mikrofón | MIT; pribalená knižnica PortAudio má vlastnú voľnú licenciu v štýle MIT |

Ďalšie menšie knižnice sú vymenované v `poziadavky_sucty.txt`. Každá má vlastnú licenciu, po inštalácii je v jej priečinku.

Zvuky odpovedí, hlas autora ani hlas OmniVoice v balíku nie sú.
