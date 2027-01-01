#!/bin/bash
# Zapne alebo vypne potvrdenie dôležitých otázok odtlačkom. Spúšťa iba majiteľ Macu, pýta si heslo správcu.
#   ./zapni_prst.sh zapni | vypni
set -e; cd "$(dirname "$0")"; D="/Library/Application Support/KAI Mayday"
case "$1" in
  zapni) T=$(mktemp); "KAI Mayday.app/Contents/MacOS/Mayday" --priprav-kluc > "$T"; /usr/bin/openssl ec -pubin -in "$T" -noout 2>/dev/null || { echo "Kľúč sa nepodarilo pripraviť."; exit 1; }
    sudo install -d -m 755 -o root -g wheel "$D"; sudo install -m 644 -o root -g wheel "$T" "$D/dolezite.pem"; sudo install -m 644 -o root -g wheel kod/over_prst.py "$D/over_prst.py"; rm "$T"; echo "Zapnuté.";;
  vypni) sudo rm -f "$D/dolezite.pem"; echo "Vypnuté.";;
  *) sed -n 2,3p "$0"; exit 1;;
esac
