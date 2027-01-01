#!/bin/bash
# Postaví KAI_Mayday_Android_<verzia>.apk iba nástrojmi Android SDK, bez Gradle a bez cudzích knižníc. Podpísaný skúšobným kľúčom, do obchodu nie je.
set -e; cd "$(dirname "$0")"; A="${ANDROID_HOME:-$HOME/Library/Android/sdk}"; export JAVA_HOME="${JAVA_HOME:-$HOME/Library/Android/jdk/Contents/Home}"; export PATH="$JAVA_HOME/bin:$PATH"
T="$A/build-tools/$(ls "$A/build-tools" | sort -V | tail -1)"; P="$A/platforms/android-36/android.jar"; V=$(sed -n 's/.*versionName="\([^"]*\)".*/\1/p' AndroidManifest.xml); O=$(mktemp -d); mkdir -p dist
mkdir "$O/t"; javac -d "$O/t" --release 17 java/sk/marv/mayday/Slova.java skuska/SkuskaSlova.java; java -cp "$O/t" sk.marv.mayday.SkuskaSlova
"$T/aapt2" compile --dir res -o "$O/res.zip"; mkdir "$O/gen" "$O/tr" "$O/dex"
"$T/aapt2" link -o "$O/a.apk" -I "$P" --manifest AndroidManifest.xml --java "$O/gen" --min-sdk-version 26 --target-sdk-version 36 "$O/res.zip"
javac -encoding UTF-8 --release 17 -classpath "$P" -d "$O/tr" $(find java "$O/gen" -name "*.java")
"$T/d8" --release --lib "$P" --min-api 26 --output "$O/dex" $(find "$O/tr" -name "*.class"); (cd "$O/dex"; zip -q "$O/a.apk" classes.dex)
K="$HOME/Library/Android/skusobny.keystore"; [ -e "$K" ] || keytool -genkeypair -keystore "$K" -storepass android -keypass android -alias skuska -dname "CN=KAI Mayday skuska" -keyalg RSA -keysize 2048 -validity 10000 2>/dev/null
C="dist/KAI_Mayday_Android_$V.apk"; "$T/zipalign" -f 4 "$O/a.apk" "$O/b.apk"; "$T/apksigner" sign --ks "$K" --ks-pass pass:android --out "$C" "$O/b.apk"; "$T/apksigner" verify "$C"; rm -f "$C.idsig"; echo "OK $C $(stat -f %z "$C") B"
