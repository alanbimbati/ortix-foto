#!/bin/bash
# misura.sh PACCHETTO ATTIVITÀ: 10 avvii a freddo (primo fotogramma), memoria PSS ferma e dopo 12 scorrimenti,
# fluidità dello scorrimento. L'app deve essere già installata e con la raccolta già letta.
A="adb -s emulator-5590"; P=$1; T=$2
pss() { $A shell dumpsys meminfo $P | awk '/TOTAL PSS:/{print int($3/1024)" MB PSS, "int($6/1024)" MB RSS"; exit}'; }
t=(); for i in $(seq 11); do $A shell am force-stop $P; sleep 1.2
  $A shell "echo 3 > /proc/sys/vm/drop_caches"; t+=($($A shell am start -W -n $P/$T | awk '/TotalTime/{print $2}' | tr -d '\r')); sleep 1.2; done
echo "avvio a freddo ms (scartato il primo): ${t[*]:1}"
printf '%s\n' "${t[@]:1}" | sort -n | awk '{a[NR]=$1}END{print "mediana", (a[5]+a[6])/2, "min", a[1], "max", a[NR]}'
sleep 10; echo "memoria ferma: $(pss)"
for i in $(seq 12); do $A shell input swipe 540 1900 540 500 120; sleep .35; done; sleep 3
echo "memoria dopo lo scorrimento: $(pss)"
