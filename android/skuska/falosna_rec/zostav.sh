#!/bin/bash
# Falošný rozpoznávač, iba do emulátora.
set -e; cd "$(dirname "$0")"; export JAVA_HOME=~/Library/Android/jdk/Contents/Home; export PATH=$JAVA_HOME/bin:$PATH; A=~/Library/Android/sdk; T=$A/build-tools/36.1.0; J=$A/platforms/android-36/android.jar; O=$(mktemp -d)
$T/aapt2 link -o $O/a.apk -I $J --manifest AndroidManifest.xml --min-sdk-version 26 --target-sdk-version 36; javac --release 17 -encoding UTF-8 -classpath $J -d $O/c java/skuska/*.java; $T/d8 --lib $J --min-api 26 --output $O $(find $O/c -name "*.class"); (cd $O; zip -q a.apk classes.dex); $T/zipalign 4 $O/a.apk $O/b.apk; $T/apksigner sign --ks ~/Library/Android/skusobny.keystore --ks-pass pass:android $O/b.apk
P=$A/platform-tools/adb; $P -s emulator-5554 install -r $O/b.apk | tail -1; $P -s emulator-5554 shell pm grant skuska.rec android.permission.RECORD_AUDIO; $P -s emulator-5554 shell settings put secure voice_recognition_service skuska.rec/skuska.Cudzia
