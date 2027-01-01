#!/bin/bash
# Presunie KAI Mayday do Koša. Funguje z rozbaleného ZIP aj z priečinka, kde je aplikácia nainštalovaná.
T="$(cd "$(dirname "$0")" && pwd)"; C="${KAI_MAYDAY_KAM:-$HOME/Applications/KAI Mayday}"; [ -e "$T/.kai-mayday" ] && C="$T"
[ -e "$C/.kai-mayday" ] || [ -d "$C/KAI Mayday.app" ] || { echo "KAI Mayday v $C nie je. Ak si ho dal inam, spusti Odinstaluj.command v tom priečinku."; exit; }
pgrep -f "KAI Mayday.app/Contents/MacOS/Mayday" >/dev/null && { echo "Najprv zavri KAI Mayday."; exit 1; }
ano() { case "$1" in ano|áno|Ano|Áno|ANO|ÁNO) true;; *) false;; esac; }
K="${KAI_MAYDAY_KOS:-$HOME/.Trash}"; D="$(date +%Y%m%d_%H%M%S)"
read -r -p "Presunúť $C, naučený hlas a uložené diktáty do Koša? Napíš áno: " O
ano "$O" || { echo "Nič sa nezmenilo."; exit; }
mv "$C" "$K/KAI Mayday $D" || { echo "Presun sa nepodaril."; exit 1; }; echo "KAI Mayday je v Koši."
M="${XDG_CACHE_HOME:-$HOME/.cache}/whisper/large-v3-turbo.pt"
if [ -f "$M" ]; then read -r -p "Aj model prepisu (1,5 GB)? Môže ho používať iný program. Napíš áno: " O
  if ano "$O"; then mv "$M" "$K/large-v3-turbo $D.pt" && echo "Model je v Koši."; else echo "Model ostal v $M."; fi; fi
