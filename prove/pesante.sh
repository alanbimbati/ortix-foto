#!/bin/bash
# Lavori pesanti: aspetta uno dei due posti condivisi, poi esegue e libera.
# Uso: prove/pesante.sh comando...     oppure: prove/pesante.sh --prendi | --rilascia
# Servono 10 GiB di memoria e 40 GiB di disco liberi. Batteria: sotto 40% solo se l'altro posto è libero,
# sotto 25% niente.
io=${ORTIX_CHI:-OrtixFoto-103}
P=(/tmp/ortix-lavoro-pesante.lock /tmp/ortix-lavoro-pesante-2.lock)
mio() { for L in "${P[@]}"; do [ "$(cat $L/chi 2>/dev/null)" = "$io" ] && { echo $L; return; }; done; return 1; }
rilascia() { L=$(mio) && rm -f "$L/chi" "$L/pid" && rmdir "$L"; true; }
risorse() {
  local c; c=$(cat /sys/class/power_supply/BAT1/capacity)
  [ "$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)" -ge 10 ] &&
    [ "$(df -BG --output=avail "$HOME" | tail -1 | tr -dc 0-9)" -ge 40 ] && [ "$c" -ge 25 ] || return 1
  [ "$c" -ge 40 ] && return 0
  local altri=0; for L in "${P[@]}"; do [ -d $L ] && [ "$(cat $L/chi 2>/dev/null)" != "$io" ] && altri=1; done
  [ $altri = 0 ]
}
[ "$1" = --rilascia ] && { rilascia; exit; }
preso=
if ! mio >/dev/null; then
  while [ -z "$preso" ]; do
    if risorse; then
      for L in "${P[@]}"; do mkdir "$L" 2>/dev/null && { echo "$io" > "$L/chi"; echo $$ > "$L/pid"; preso=1; break; }; done
    fi
    [ -n "$preso" ] || sleep 30
  done
fi
[ "$1" = --prendi ] && exit 0
[ -z "$preso" ] || trap rilascia EXIT
nice -n 5 taskset -c 0-3 "$@"
