# Third-party components in the installation package

## Included in the package

| Component | Purpose | Licence |
|---|---|---|
| [ECAPA-TDNN](https://huggingface.co/speechbrain/spkrec-ecapa-voxceleb) by SpeechBrain, unmodified weights `embedding_model.ckpt`; the version and checksum are in `ZDROJ.txt` next to the model | estimate of who is speaking | Apache 2.0, text in [APACHE-2.0.txt](APACHE-2.0.txt) |
| [openai-whisper](https://github.com/openai/whisper) 20250625, unmodified code as a ready-made wheel in `kolesa/` | speech recognition | MIT, © OpenAI; text inside the wheel in `dist-info/licenses/LICENSE` |

## Downloaded during installation

| Component | Purpose | Licence |
|---|---|---|
| uv (Mac and Windows) | installation | Apache 2.0 or MIT |
| Python 3.11 | runtime | PSF |
| Whisper large-v3-turbo model | speech recognition | MIT |
| PyTorch | computation | BSD and Apache 2.0 |
| NumPy | computation | BSD-3-Clause and other permissive licences |
| numba, llvmlite | required by Whisper | BSD; llvmlite also Apache 2.0 with the LLVM exception |
| tiktoken | required by Whisper | MIT |
| sounddevice (Windows only) | microphone | MIT; the bundled PortAudio library has its own MIT-style licence |

Further small libraries are listed in `poziadavky_sucty.txt`. Each has its own licence, found in its folder after installation.

Reply sounds, the author's voice and the OmniVoice voice are not in the package.
