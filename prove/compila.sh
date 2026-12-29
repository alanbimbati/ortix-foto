#!/bin/bash
# Compila gli APK firmati: prove/compila.sh [android-arm64|android-x64|...]. La chiave sta fuori dal repository.
cd "$(dirname "$0")/.."
. "${ORTIX_ENV:-$HOME/.cache/ortix-foto/env.sh}"
. "$HOME/.config/ortix-foto/firma.env"
exec prove/pesante.sh flutter --no-version-check build apk --release --split-per-abi \
  --target-platform "${1:-android-arm64,android-x64}" "${@:2}"
