#!/bin/bash
# avvio_alternato.sh TITOLO: 12 avvii a freddo per app, Aves e Ortix Foto alternate. Prima e dopo riavviare l'emulatore: la sua memoria cresce.
A="adb -s emulator-5590"; T=deckers.thibault.aves.MainActivity
echo "# $1"; for i in $(seq 0 12); do for p in deckers.thibault.aves.libre it.ortix.foto; do
$A shell am force-stop $p; sleep 1; t=$($A shell am start -W -n $p/$T | awk -F: '/TotalTime/{print $2+0}'); [ $i -gt 0 ] && echo "$p $t"; sleep 2; $A shell am force-stop $p; done; done | sort -k1,1 -k2n | awk '{a[$1]=a[$1]" "$2} END{for(k in a){n=split(a[k],v," ");print k,"mediana",(v[n/2]+v[n/2+1])/2,":"a[k]}}'
