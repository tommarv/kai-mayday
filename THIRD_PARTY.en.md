# Third-party components

The repository contains no model weights and no libraries. They are installed separately.

| Component | Purpose | Licence |
|---|---|---|
| [openai-whisper](https://github.com/openai/whisper), large-v3-turbo model | speech recognition | MIT |
| [ECAPA-TDNN](https://huggingface.co/speechbrain/spkrec-ecapa-voxceleb), SpeechBrain | second estimate of who is speaking | Apache 2.0, as stated on the model page |
| PyTorch | computation | BSD and Apache 2.0 |
| NumPy | computation | BSD-3-Clause and other permissive licences |
| numba, llvmlite | required by Whisper | BSD; llvmlite also Apache 2.0 with the LLVM exception |
| tiktoken | required by Whisper | MIT |
| sounddevice (Windows only) | microphone | MIT; the bundled PortAudio library has its own MIT-style licence |
| uv (Mac and Windows) | installation | Apache 2.0 or MIT |

Reply sounds and voice profiles are not in the repository. OmniVoice weights are for non-commercial use only, so they are not included.

The code was written by Claude Code to the author’s instructions.
