#!/bin/bash
# Postaví KAI_Mayday_Android_<verzia>.apk iba nástrojmi Android SDK, bez Gradle a bez cudzích knižníc. Podpísaný skúšobným kľúčom, do obchodu nie je.
set -e; cd "$(dirname "$0")"; A="${ANDROID_HOME:-$HOME/Library/Android/sdk}"; export JAVA_HOME="${JAVA_HOME:-$HOME/Library/Android/jdk/Contents/Home}"; export PATH="$JAVA_HOME/bin:$PATH"
T="$A/build-tools/$(ls "$A/build-tools" | sort -V | tail -1)"; P="$A/platforms/android-36/android.jar"; V=$(sed -n 's/.*versionName="\([^"]*\)".*/\1/p' AndroidManifest.xml); O=$(mktemp -d); mkdir -p dist
mkdir "$O/t"; javac -d "$O/t" --release 17 java/sk/marv/mayday/{Slova,Jazyk,Licencia,Demo}.java skuska/Skuska{Slova,Jazyka,Demo}.java; java -cp "$O/t" sk.marv.mayday.SkuskaSlova; java -cp "$O/t" sk.marv.mayday.SkuskaJazyka; java -cp "$O/t" sk.marv.mayday.SkuskaDemo ../vektory_skuska.json
"$T/aapt2" compile --dir res -o "$O/res.zip"; mkdir "$O/gen" "$O/tr" "$O/dex"
# verejný kľúč licencií; kým ho autor nevytvorí, beží iba demo. VEREJNY=súbor je iba na skúšku a balík dostane iné meno
H="${VEREJNY:-../kod/verejny.hex}"; mkdir "$O/as"; if [ -e "$H" ]; then cp "$H" "$O/as/verejny.hex"; fi
"$T/aapt2" link -o "$O/a.apk" -I "$P" -A "$O/as" --manifest AndroidManifest.xml --java "$O/gen" --min-sdk-version 26 --target-sdk-version 36 "$O/res.zip"
javac -encoding UTF-8 --release 17 -classpath "$P" -d "$O/tr" $(find java "$O/gen" -name "*.java")
"$T/d8" --release --lib "$P" --min-api 26 --output "$O/dex" $(find "$O/tr" -name "*.class"); (cd "$O/dex"; zip -q "$O/a.apk" classes.dex)
K="$HOME/Library/Android/skusobny.keystore"; [ -e "$K" ] || keytool -genkeypair -keystore "$K" -storepass android -keypass android -alias skuska -dname "CN=KAI Mayday skuska" -keyalg RSA -keysize 2048 -validity 10000 2>/dev/null
C="dist/KAI_Mayday_Android_$V.apk"; [ -z "${VEREJNY:-}" ] || C="${VYSTUP:?}/skuska.apk"; "$T/zipalign" -f 4 "$O/a.apk" "$O/b.apk"; "$T/apksigner" sign --ks "$K" --ks-pass pass:android --out "$C" "$O/b.apk"; "$T/apksigner" verify "$C"; rm -f "$C.idsig"
# zvuk nesmie z telefónu: hotový balík nevolá cudziu službu reči a nemá prístup na internet
mkdir "$O/k"; unzip -q "$C" -d "$O/k"; M=$(strings -a "$O/k/classes.dex"); grep -q createOnDeviceSpeechRecognizer <<<"$M"; if grep -qx ".\{0,2\}createSpeechRecognizer" <<<"$M"; then echo "CHYBA: cudzia služba reči"; exit 1; fi
[ "$("$T/aapt2" dump permissions "$C" | grep -c uses-permission)" = 1 ] && "$T/aapt2" dump permissions "$C" | grep -q RECORD_AUDIO || { echo "CHYBA: povolenie navyše"; exit 1; }
echo "OK $C $(stat -f %z "$C") B"
