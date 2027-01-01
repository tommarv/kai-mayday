#!/bin/bash
# Demo a licencia v emulátore (root): prvý deň, 31. deň, vymazané údaje, vrátené hodiny, kľúč podpísaný dočasným skúšobným kľúčom. Ostrý kľúč netreba.
set -u; cd "$(dirname "$0")/.."; P="$HOME/Library/Android/sdk/platform-tools/adb -s emulator-5554"; B=sk.marv.mayday; zle=0; U=$(mktemp); W=$(mktemp -d)
ok() { if [ "$1" = 0 ]; then echo "ok $2"; else echo "CHYBA $2"; zle=1; fi; }
obr() { $P shell timeout 8 uiautomator dump /sdcard/u.xml >/dev/null 2>&1; $P exec-out cat /sdcard/u.xml > "$U"; }
je() { for _ in 1 2 3 4 5 6; do obr; grep -qF "$1" "$U" && return 0; sleep .5; done; return 1; }
tuk() { obr; local s; s=$(python3 - "$U" "$1" <<'PY'
import re,sys
for n in re.findall(r"<node [^>]*>",open(sys.argv[1],encoding="utf-8").read()):
    if sys.argv[2] in n and 'clickable="true"' in n: a=list(map(int,re.findall(r"\d+",re.search(r'bounds="([^"]*)"',n)[1]))); print((a[0]+a[2])//2,(a[1]+a[3])//2); break
PY
); [ -n "$s" ] && $P shell input tap $s; }
otvor() { $P shell am force-stop $B; $P shell am start -W -n $B/.Okno --activity-clear-task >/dev/null; sleep 1; }
posun() { $P shell date "@$(( $(date +%s) + $1 * 86400 ))" >/dev/null; }
openssl ecparam -name prime256v1 -genkey -noout -out "$W/k.pem" 2>/dev/null; openssl ec -in "$W/k.pem" -pubout -outform DER 2>/dev/null | tail -c 64 | xxd -p -c 64 > "$W/v.hex"; VEREJNY="$W/v.hex" VYSTUP="$W" ./zostav.sh >/dev/null 2>&1
[ "$($P get-state 2>/dev/null)" = device ] || { echo "CHYBA: emulátor emulator-5554 nebeží"; exit 1; }
$P root >/dev/null; $P wait-for-device; $P shell settings put global auto_time 0; posun 0; $P uninstall $B >/dev/null 2>&1; $P install -r dist/KAI_Mayday_Android_$(sed -n 's/.*versionName="\([^"]*\)".*/\1/p' AndroidManifest.xml).apk | tail -1; $P shell cmd locale set-app-locales $B --user 0 --locales sk-SK; $P shell pm grant $B android.permission.RECORD_AUDIO
otvor; je "Demo, ostáva dní: 30"; ok $? "prvý deň"; tuk "Demo, ostáva"; je "Kúpiť licenciu"; ok $? "ponúkne kúpu"; if grep -qF "ešte nevydávajú" "$U"; then ok 1 "ostrý verejný kľúč v balíku"; else ok 0 "ostrý verejný kľúč v balíku"; fi; $P exec-out screencap -p > "$W/a.png"
$P install -r "$W/skuska.apk" | tail -1; posun 24; otvor; je "ostáva dní: 6"; ok $? "24 dní po inštalácii"; posun 31; otvor; je "Demo sa skončilo"; ok $? "po 30 dňoch"; $P logcat -c; tuk 'text="Mayday"'; je "Kúpiť licenciu"; ok $? "Mayday otvorí licenciu a nediktuje"; $P exec-out screencap -p > "$W/b.png"
posun 2; otvor; je "Demo sa skončilo"; ok $? "vrátené hodiny"; posun 31; $P shell pm clear $B >/dev/null; $P shell cmd locale set-app-locales $B --user 0 --locales sk-SK; otvor; je "ostáva dní: 30"; ok $? "vymazané údaje začnú demo znova (známe obmedzenie)"; posun 62; otvor
tuk "Demo sa skončilo"; je "Kúpiť licenciu"; K=$(grep -oE '[A-Z2-7]{6}-[A-Z2-7]{6}-[A-Z2-7]{6}' "$U" | head -1); echo "kód $K"
KL=$(python3 - "$K" "$W" ../kod <<'PY'
import sys,subprocess; sys.path.insert(0,sys.argv[3]); import licencia as L; from datetime import date,timedelta
d=bytes([1])+((date.today()+timedelta(400)-L.ZAC).days).to_bytes(2,"big")+L.odtlacok(sys.argv[1])+(7).to_bytes(4,"big"); s=subprocess.run(["openssl","dgst","-sha256","-sign",sys.argv[2]+"/k.pem"],input=d,capture_output=True,check=True).stdout
i=4; n=s[3]; r=int.from_bytes(s[i:i+n],"big"); i+=n; m=s[i+1]; q=int.from_bytes(s[i+2:i+2+m],"big"); print("KAI1-"+L.b32(d+r.to_bytes(32,"big")+q.to_bytes(32,"big")))
PY
)
tuk 'class="android.widget.EditText"'; $P shell input text "${KL%????}AAAA"; $P shell input keyevent 111; sleep .5; tuk "Vložiť kľúč"; je "Kľúč nesedí"; ok $? "preklep"
otvor; tuk "Demo sa skončilo"; je "Kúpiť licenciu"; tuk 'class="android.widget.EditText"'; $P shell input text "$KL"; $P shell input keyevent 111; sleep .5; tuk "Vložiť kľúč"; je "Licencia platí do"; ok $? "platný kľúč"; $P exec-out screencap -p > "$W/c.png"; otvor; je "Licencia platí do"; ok $? "po reštarte platí"; posun 402; otvor; je "Licencia sa skončila"; ok $? "deň po konci"
posun 0; echo "obrázky $W"; exit $zle
