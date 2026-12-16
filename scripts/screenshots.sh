#!/bin/zsh
# README ve web sitesi için örnek verilerle ekran görüntüleri üretir.
# Kullanım: ./scripts/screenshots.sh
# Gerçek dosyaların asla görünmemesi için yalnızca --demo kipini kullanır.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c debug >/dev/null
BIN=.build/debug/Ferah
OUT=docs/assets/screens
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

"$BIN" --snapshot "$TMP/light" --demo >/dev/null
"$BIN" --snapshot "$TMP/dark" --demo --dark >/dev/null

mkdir -p "$OUT"
for f in "$TMP"/light/*.png "$TMP"/dark/*.png; do
  name=$(basename "$f")
  [[ "$name" == og.png || "$name" == after-cleanup* ]] && continue
  cp "$f" "$OUT/$name"
  case "$name" in
    menubar*|onboarding*) ;;
    *) sips --resampleWidth 1600 "$OUT/$name" >/dev/null ;;
  esac
done
cp "$TMP/light/og.png" docs/assets/og.png
sips --resampleWidth 1200 docs/assets/og.png >/dev/null
echo "✓ $(ls "$OUT" | wc -l | tr -d ' ') ekran görüntüsü → $OUT"
