#!/bin/bash
# aggiornamento.sh APK_NUOVO : aggiorna l'app nell'emulatore di prova e controlla che i suoi dati non cambino.
# Confronta firma, permessi e impronta di ogni file privato, prima di riaprire l'app.
A="$HOME/Android/Sdk/platform-tools/adb -s ${ORTIX_SERIALE:-emulator-5590}"; P=it.ortix.foto; T=$(mktemp -d)
stato() {
  $A shell "cd /data/data/$P && find . -type f ! -path './cache/*' ! -path './code_cache/*' | sort | xargs md5sum" > $T/dati$1
  $A shell "dumpsys package $P" | tr -d '\r' > $T/d
  grep -E "versionCode|versionName" $T/d | xargs
  grep -E "^ +userId=|firstInstallTime|signatures=" $T/d | sort -u > $T/firma$1
  grep -oE "android\.permission\.[A-Z_]+: granted=(true|false)" $T/d | sort -u > $T/permessi$1
}
$A shell "am force-stop $P; sync"
stato 1; $A install -r "$1" || exit 1; stato 2; esito=0
for v in dati firma permessi; do cmp $T/${v}1 $T/${v}2 && echo "$v: uguali ($(wc -l < $T/${v}1))" || { diff $T/${v}1 $T/${v}2; esito=1; }; done
rm -r "$T"; exit $esito
