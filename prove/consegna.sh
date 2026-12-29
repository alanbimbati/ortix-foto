#!/bin/bash
# consegna.sh VERSIONE_PRECEDENTE : compila la consegna da una copia in un percorso neutro, prepara APK,
# sorgenti e avvisi, li controlla e solo se sono puliti li copia in $ORTIX_USCITA, senza sovrascrivere.
# Procedura completa in docs/consegna.md.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
prima=${1:?versione precedente, per esempio 0.1.2}
out=${ORTIX_USCITA:?cartella di consegna}
[ -z "$(git -C "$repo" status --porcelain)" ] || { echo "Ci sono modifiche non salvate in un commit"; exit 1; }
v=$(sed -n 's/^version: \([^+]*\)+.*/\1/p' "$repo/pubspec.yaml")
n=OrtixFoto-$v
for f in "$out/$n"-* "$out/AVVISI-$v.txt"; do [ ! -e "$f" ] || { echo "Esiste già: $f"; exit 1; }; done
neutro=/tmp/ortix-build/foto
rm -rf "$neutro"; mkdir -p "$neutro/src" "$neutro/out"
git -C "$repo" archive HEAD | tar -x -C "$neutro/src"
(
  . "${ORTIX_ENV:-$HOME/.cache/ortix-foto/env.sh}"
  . "$HOME/.config/ortix-foto/firma.env"
  cd "$neutro/src"
  flutter --no-version-check pub get --offline
  flutter --no-version-check gen-l10n
  flutter --no-version-check build apk --release --split-per-abi --target-platform android-arm64 --no-pub
)
cp "$neutro/src/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk" "$neutro/out/$n-arm64-v8a.apk"
git -C "$repo" archive --format=zip --prefix="$n/" -o "$neutro/out/$n-sorgenti.zip" HEAD -- . ':(exclude)consegna'
# I sorgenti di terze parti valgono finché le versioni non cambiano: si riprendono dalla consegna precedente.
t=sorgenti-terze-parti
unzip -q "$out/OrtixFoto-$prima-$t.zip" -d "$neutro/terze"
mv "$neutro/terze/OrtixFoto-$prima-$t" "$neutro/terze/$n-$t"
sed -i "s/OrtixFoto-$prima/$n/g" "$neutro/terze/$n-$t/LEGGIMI.txt"
(cd "$neutro/terze/$n-$t" && sed -i "s/^[0-9a-f]*  LEGGIMI.txt$/$(sha256sum LEGGIMI.txt | cut -d' ' -f1)  LEGGIMI.txt/" SHA256SUMS && sha256sum -c --quiet SHA256SUMS)
(cd "$neutro/terze" && zip -qrX "$neutro/out/$n-$t.zip" "$n-$t")
codice=$(sed -n 's/^version: [^+]*+\(.*\)/\1/p' "$repo/pubspec.yaml")
commit=$(git -C "$repo" rev-parse --short=8 HEAD)
LC_ALL=it_IT.UTF-8 sed -e "1s/.*/Ortix Foto $v (it.ortix.foto, codice ${codice}02), versione modificata il $(date '+%-d %B %Y')./" \
  -e "s/OrtixFoto-$prima/$n/g" -e "s/codice dell'app (commit [0-9a-f]\{8\})/codice dell'app (commit $commit)/" \
  "$out/AVVISI-$prima.txt" > "$neutro/out/AVVISI-$v.txt"
python3 -I "$repo/prove/controllo_percorsi.py" "$neutro"/out/*
cp -n "$neutro"/out/* "$out/"
echo "Consegna $v in $out, commit $commit"
