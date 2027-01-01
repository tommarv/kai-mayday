# Cudzie súčasti

V repozitári nie sú priložené váhy modelov ani knižnice. Inštalujú sa zvlášť.

| Súčasť | Na čo | Licencia |
|---|---|---|
| [openai-whisper](https://github.com/openai/whisper), model large-v3-turbo | prepis reči | MIT |
| [ECAPA-TDNN](https://huggingface.co/speechbrain/spkrec-ecapa-voxceleb), SpeechBrain | druhý odhad, kto hovorí; sieť je v `kod/ecapa.py` | Apache 2.0 podľa stránky modelu |
| PyTorch | výpočty | BSD a Apache 2.0 |
| NumPy | výpočty | BSD-3-Clause a ďalšie voľné licencie |
| numba, llvmlite | potrebuje ich Whisper | BSD, llvmlite aj Apache 2.0 s výnimkou LLVM |
| tiktoken | potrebuje ho Whisper | MIT |
| sounddevice (iba Windows) | mikrofón | MIT; pribalená knižnica PortAudio má vlastnú voľnú licenciu v štýle MIT |
| uv (Mac a Windows) | inštalácia | Apache 2.0 alebo MIT |

Zvuky odpovedí a hlasové vzory v repozitári nie sú. Hlas OmniVoice má váhy iba na nekomerčné použitie, preto sa k aplikácii neprikladá.

Kód písal Claude Code podľa zadania autora.
