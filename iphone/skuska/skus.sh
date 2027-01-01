#!/bin/bash
# Všetko, čo sa dá overiť bez Xcode: pravidlá, demo a licencia, preklad aplikácie aj widgetu proti UIKit z Macu. Nezostaví appku pre iPhone.
set -e; cd "$(dirname "$0")/.."; O=$(mktemp -d); trap 'rm -rf "$O"' EXIT
cmp Aplikacia/verejny.hex ../kod/verejny.hex; plutil -lint -s "KAI Mayday.xcodeproj/project.pbxproj" Info-*.plist
if grep -rn "requiresOnDeviceRecognition = false\|URLSession" Aplikacia Spolocne Widget; then echo "CHYBA: zvuk by mohol odísť"; exit 1; fi; grep -q "requiresOnDeviceRecognition = true" Aplikacia/Aplikacia.swift
K="${SDK:-$(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.*.sdk | tail -1)}"      # v 27 je @State makro, ktoré má iba Xcode
I=(-sdk "$K" -target arm64-apple-ios18.0-macabi -Fsystem "$K/System/iOSSupport/System/Library/Frameworks" -I "$K/System/iOSSupport/usr/lib/swift" -swift-version 6 -warnings-as-errors -parse-as-library -typecheck)
swiftc -o "$O/a" Spolocne/Slova.swift Spolocne/Odovzdaj.swift skuska/main.swift & swiftc -swift-version 6 -parse-as-library -o "$O/b" Spolocne/{Licencia,Demo}.swift Aplikacia/Licencovanie.swift skuska/SkuskaLicencie.swift & swiftc "${I[@]}" Aplikacia/*.swift Spolocne/*.swift & swiftc "${I[@]}" Widget/*.swift &
for j in $(jobs -p); do wait "$j"; done; "$O/a"; "$O/b" ../vektory_skuska.json Aplikacia/verejny.hex; echo "OK preklad aplikácie a widgetu"
