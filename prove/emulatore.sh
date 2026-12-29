#!/bin/bash
# emulatore.sh crea | avvia | carica CARTELLA | spegni   (immagine AOSP senza Google, porta 5590)
export ANDROID_AVD_HOME=~/.cache/ortix-foto/avd JAVA_HOME=~/Android/jdk-21
SDK=~/Android/Sdk; A="$SDK/platform-tools/adb -s emulator-5590"
case $1 in
crea) mkdir -p $ANDROID_AVD_HOME
  echo no | $SDK/cmdline-tools/latest/bin/avdmanager create avd -n ortix_foto_aosp -k "system-images;android-35;default;x86_64" -c 512M
  cat >> $ANDROID_AVD_HOME/ortix_foto_aosp.avd/config.ini <<I
hw.lcd.width=1080
hw.lcd.height=2340
hw.lcd.density=440
hw.ramSize=3072M
hw.cpu.ncore=4
hw.keyboard=yes
disk.dataPartition.size=4G
I
  ;;
avvia) "$(dirname "$0")/pesante.sh" --prendi || exit 75   # il blocco resta mio finché l'emulatore è acceso
  setsid nohup $SDK/emulator/emulator -avd ortix_foto_aosp -port 5590 -no-window -no-audio -no-boot-anim -no-snapshot \
    -gpu swiftshader_indirect -cores 4 > ~/.cache/ortix-foto/emu.log 2>&1 &
  $A wait-for-device; for _ in $(seq 90); do [ "$($A shell getprop sys.boot_completed 2>/dev/null)" = 1 ] && break; sleep 1; done
  $A root >/dev/null; sleep 2; $A wait-for-device; $A shell sm mount public:253,80; $A shell sm list-volumes public ;;
carica) S=$($A shell ls /storage | grep -E '^[0-9A-F]{4}-' | tr -d '\r')
  tar -C "$2/telefono" -cf - . | $A exec-in tar -C /sdcard -xf -
  tar -C "$2/sd" -cf - . | $A exec-in "tar -C /mnt/media_rw/$S -xf -"
  $A shell content call --uri content://media --method scan_volume --arg external_primary >/dev/null
  $A shell content call --uri content://media --method scan_volume --arg "${S,,}" >/dev/null
  $A shell "content query --uri content://media/external/images/media --projection _id | wc -l" ;;
spegni) $A emu kill; for _ in $(seq 20); do pgrep -f 'avd ortix_foto_aosp' >/dev/null || break; sleep 1; done
  "$(dirname "$0")/pesante.sh" --rilascia ;;
esac
