#!/bin/bash
# Skúška v emulátore Android 16 (root): prepis v telefóne nahrádza skuska.rec/skuska.Rec, cudzia služba je nastavená ako predvolená a nesmie sa ozvať.
set -u; cd "$(dirname "$0")/.."; P="$HOME/Library/Android/sdk/platform-tools/adb -s emulator-5554"; B=sk.marv.mayday; zle=0; U=$(mktemp)
ok() { if [ "$1" = 0 ]; then echo "ok $2"; else echo "CHYBA $2"; zle=1; fi; }
obr() { $P shell timeout 8 uiautomator dump /sdcard/u.xml >/dev/null 2>&1; $P exec-out cat /sdcard/u.xml > "$U"; }
je() { for _ in 1 2 3 4 5 6; do obr; grep -qF "$1" "$U" && return 0; sleep .5; done; return 1; }
tuk() { obr; local s; s=$(python3 - "$U" "$1" <<'PY'
import re,sys
for n in re.findall(r"<node [^>]*>",open(sys.argv[1],encoding="utf-8").read()):
    if f'text="{sys.argv[2]}"' in n and 'clickable="true"' in n: a=list(map(int,re.findall(r"\d+",re.search(r'bounds="([^"]*)"',n)[1]))); print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
); [ -n "$s" ] && $P shell input tap $s; }
nikdy() { if $P logcat -d -s FALOSNA:E | grep -q CUDZIA; then echo "CHYBA cudzia služba zavolaná"; zle=1; fi; }
pust() { nikdy; $P shell am force-stop $B; $P shell am force-stop skuska.rec; $P shell settings put global skuska_rec "$1"; $P logcat -c; $P shell am start -W -n $B/.Okno --activity-clear-task >/dev/null; je 'text="Mayday"'; }
logy() { $P logcat -d -s FALOSNA:V; }
prekryv() { $P shell cmd overlay fabricate --target android --name recvtel android:string/config_defaultOnDeviceSpeechRecognitionService 0x03 "$1"; $P shell cmd overlay enable --user 0 com.android.shell:recvtel; sleep 1; }
nahrada() { $P shell service call speech_recognition 2 i32 1 s16 skuska.rec s16 skuska.Rec >/dev/null; }      # setTemporaryComponent
$P root >/dev/null; $P wait-for-device; bash skuska/falosna_rec/zostav.sh >/dev/null; $P uninstall $B >/dev/null 2>&1; $P install -r "dist/KAI_Mayday_Android_0.3.1.apk" | tail -1
$P shell cmd locale set-app-locales $B --user 0 --locales sk-SK; $P shell pm grant $B android.permission.RECORD_AUDIO
$P shell cmd overlay disable --user 0 com.android.shell:recvtel 2>/dev/null; pust je; tuk Mayday; je "nevie tento jazyk prepísať sám"; ok $? "telefón bez prepisu to povie"; [ -z "$(logy | grep -v beginning)" ]; ok $? "nič sa nenahráva"
$P shell service call speech_recognition 2 i32 0 >/dev/null; prekryv skuska.rec/skuska.Rec
pust je; tuk Mayday; sleep 5; je "nevie tento jazyk prepísať sám"; ok $? "keď služba neodpovie, appka to povie"
nahrada; pust nie; tuk Mayday; je "nevie tento jazyk prepísať sám"; ok $? "slovenčina nie je"; ! logy | grep -q "sk-SK "; ok $? "nenahráva"
pust stahuje; tuk Mayday; je "Jazyk sa sťahuje"; ok $? "práve sa sťahuje"
pust stiahne; tuk Mayday; je "Stiahnuť jazyk do telefónu?"; ok $? "ponúkne stiahnutie"; ! logy | grep -q STAHUJEM; ok $? "bez súhlasu nesťahuje"; tuk STIAHNUŤ; je "Jazyk je v telefóne"; ok $? "stiahnutie dokončené"; logy | grep -q "STAHUJEM sk-SK"; ok $? "sťahuje slovenčinu"
pust je; tuk Mayday; sleep 1; je "a zavolaj Jane" || je "zavolaj Jane"; ok $? "diktát prepíše telefón"; je "Skontroluj text"; ok $? "koniec ho ukončí"
pust je; tuk "Reč: slovenčina"; tuk Mayday; sleep 1; logy | grep -q "en-US "; ok $? "angličtina ide tou istou cestou"
! $P shell dumpsys package $B | grep -q "android.permission.INTERNET"; ok $? "appka nemá internet"
nikdy; echo "cudzia služba skontrolovaná pred každým krokom"; $P shell cmd overlay disable --user 0 com.android.shell:recvtel; exit $zle
