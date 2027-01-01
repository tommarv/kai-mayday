#!/bin/bash
# Postaví KAI Mayday.app z priečinka kod/.
set -e; cd "$(dirname "$0")"; A="KAI Mayday.app";
PY="${PYTHON:-$HOME/whisper-env/venv/bin/python}"; "$PY" -B test_mayday.py
mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"; cp ikona/Mayday.icns "$A/Contents/Resources/"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>sk.marv.kai-mayday</string><key>KAIModul</key><string>${MODUL:-$PWD}</string><key>CFBundleIconFile</key><string>Mayday</string><key>NSHumanReadableCopyright</key><string>© 2026–2027 Marv Technologies s. r. o.</string><key>CFBundleName</key><string>KAI Mayday</string><key>CFBundleExecutable</key><string>Mayday</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.14.0</string><key>LSMinimumSystemVersion</key><string>26.0</string><key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict><key>NSMicrophoneUsageDescription</key><string>KAI Mayday čaká na slovo „Mayday“ a zapíše, čo povieš, až po slovo „koniec“. Zvuk ostáva v Macu.</string></dict></plist>
P
swiftc -O -target "$(uname -m)-apple-macos26.0" -parse-as-library -o "$A/Contents/MacOS/Mayday" kod/aplikacia.swift kod/ukazky.swift kod/citac.swift kod/licencia.swift
codesign --force -s - "$A"; echo "OK $A"
