#!/bin/bash
# Inštalácia KAI Mayday pre prihláseného používateľa, bez hesla správcu.
set -euo pipefail; Z="$(cd "$(dirname "$0")" && pwd)"; C="${KAI_MAYDAY_KAM:-$HOME/Applications/KAI Mayday}"; SUCET=9f29a3f22aff771cb5695eb5e3f77e359177e6d09ea0278b0aa3928ec6b63fb1
trap 'echo; echo "Inštalácia sa nedokončila. Nič sa nepokazilo, môžeš ju spustiť znova."' ERR
krok() { echo; echo "== $1"; }; nie() { echo "$1"; false; }
[ "$(uname -m)" = arm64 ] || nie "Treba Mac s čipom Apple (M1 a novší)."
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ] || nie "Treba macOS 26 alebo novší."
[ "$(df -g "$HOME" | awk 'NR==2{print $4}')" -ge 8 ] || nie "Treba aspoň 8 GB voľného miesta."
! pgrep -f "KAI Mayday.app/Contents/MacOS/Mayday" >/dev/null || nie "KAI Mayday je spustený. Zavri ho a spusti inštaláciu znova."
if [ -d "$C" ] && [ ! -e "$C/.kai-mayday" ] && [ ! -d "$C/KAI Mayday.app" ] && [ -n "$(ls -A "$C")" ]; then nie "Priečinok $C už obsahuje niečo iné. Zvoľ prázdny."; fi      # odinštalovanie presúva celý priečinok
krok "1/4 Kopírujem súbory do $C"; mkdir -p "$C"; ditto "$Z/aplikacia" "$C"; touch "$C/.kai-mayday"; cp "$Z/Odinstaluj.command" "$C/"
krok "2/4 Sťahujem nástroj uv 0.14.0 a overujem ho"
export UV_PYTHON_INSTALL_DIR="$C/python" UV_CACHE_DIR="$C/cache"; U="$C/uv-0.14.0/uv-aarch64-apple-darwin/uv"
if [ ! -x "$U" ]; then T="$(mktemp -d)"; curl -fL --progress-bar -o "$T/uv.tgz" https://github.com/astral-sh/uv/releases/download/0.14.0/uv-aarch64-apple-darwin.tar.gz
  echo "$SUCET  $T/uv.tgz" | shasum -a 256 -c - >/dev/null || nie "Kontrolný súčet nesedí, nič sa nespustilo."; mkdir -p "$C/uv-0.14.0"; tar xzf "$T/uv.tgz" -C "$C/uv-0.14.0"; rm -r "$T"; fi
krok "3/4 Python a knižnice"; P="$C/venv/bin/python"
[ -x "$P" ] || "$U" venv "$C/venv" --python 3.11 --managed-python
"$U" pip install --python "$P" --no-deps --require-hashes --only-binary :all: --find-links "$C/kolesa" -r "$C/poziadavky_sucty.txt"; "$U" cache clean >/dev/null 2>&1 || true
krok "4/4 Model prepisu (1,5 GB)"
"$P" - <<'PY'
import whisper, torch
whisper.load_model("large-v3-turbo", device="cpu"); print("Model je pripravený. Grafický čip:", "áno" if torch.backends.mps.is_available() else "nie")
PY
echo; echo "Aplikácia nie je podpísaná Applom, macOS by ju preto zablokoval."; read -r -p "Dôveruješ jej a chceš ju povoliť? Napíš áno: " O
case "$O" in ano|áno|Ano|Áno|ANO|ÁNO) xattr -dr com.apple.quarantine "$C/KAI Mayday.app" 2>/dev/null || true; open "$C/KAI Mayday.app"; echo "Hotovo. Povoľ mikrofón a asi pol minúty rozprávaj.";; *) echo "Nepovolené. Aplikácia je v $C, povolíš ju v Nastaveniach systému, Súkromie a zabezpečenie.";; esac
