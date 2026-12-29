#!/bin/bash
# Blocco condiviso per i lavori pesanti: aspetta il turno, 10 GiB di RAM e 50 GiB di disco liberi e la batteria, poi esegue.
# Uso: prove/pesante.sh comando...     oppure: prove/pesante.sh --prendi | --rilascia
L=/tmp/ortix-lavoro-pesante.lock; io=OrtixFoto
rilascia() { if [ "$(cat $L/chi 2>/dev/null)" = "$io" ]; then rm -f "$L/chi"; rmdir "$L"; fi; }
[ "$1" = --rilascia ] && { rilascia; exit; }
if [ "$(cat $L/chi 2>/dev/null)" = "$io" ]; then mio=1; else
  for _ in $(seq 1 ${ATTESA:-600}); do mkdir "$L" 2>/dev/null && { echo "$io" > "$L/chi"; preso=1; break; }; sleep 1; done
  [ -n "$preso" ] || { echo "Occupato da $(cat $L/chi)"; exit 75; }
fi
b=/sys/class/power_supply/BAT0
[ -d $b ] || b=$(ls -d /sys/class/power_supply/BAT* | head -1)
for _ in $(seq 1 60); do
  [ "$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)" -ge 10 ] && [ "$(df -BG --output=avail "$HOME" | tail -1 | tr -dc 0-9)" -ge 50 ] && [ "$(cat $b/capacity)" -gt 40 ] &&
    [ "$(cat $b/status)" != Discharging ] && ok=1 && break; sleep 5
done
[ -n "$ok" ] || { echo "Mancano memoria, disco o batteria"; [ -n "$mio" ] || rilascia; exit 75; }
[ "$1" = --prendi ] && exit 0
[ -n "$mio" ] || trap rilascia EXIT
nice -n 5 taskset -c 0-3 "$@"
