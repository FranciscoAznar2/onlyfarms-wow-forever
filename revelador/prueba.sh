#!/bin/bash
# Ejecuta el revelador ya compilado con un juego inventado y mira que lo encuentre y escriba en el addon.
set -e
bin=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); h=$(mktemp -d)
if [ "$(uname)" = Darwin ]; then w="$h/Applications/World of Warcraft"; acceso="$h/Desktop/OnlyFarms.command"; else w="$h/.wine/drive_c/Program Files (x86)/World of Warcraft"; acceso="$h/Desktop/OnlyFarms.desktop"; fi
a="$w/_forever_/Interface/AddOns/OnlyFarms"; mkdir -p "$a/img" "$w/_forever_/Screenshots" "$h/Desktop"; echo x > "$a/OnlyFarms.toc"
HOME=$h TMPDIR=$h "$bin" < /dev/null > "$h/salida" 2>&1 & p=$!
sleep 6; cat "$h/salida"
grep -Eq 'Latido = [1-9]' "$a/Latido.lua" && grep -q 'OF.Reel' "$a/Carrete.lua" && test -x "$acceso"
kill $p; wait $p || true
grep -q 'Latido = 0' "$a/Latido.lua" && echo "prueba correcta en $(uname -sm)"
