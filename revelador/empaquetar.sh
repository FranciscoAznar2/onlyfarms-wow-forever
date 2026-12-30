#!/bin/bash
# Compila el revelador y crea los zips de cada sistema en la carpeta indicada.
set -e
here=$(cd "$(dirname "$0")" && pwd); src=${SRC:-$here/go}; win=${WIN:-$here/../OnlyFarms-Revelador}; doc=${DOC:-$here/textos}; out=$(mkdir -p "$1" && cd "$1" && pwd); t=$(mktemp -d)
build() { (cd "$src" && CGO_ENABLED=0 GOOS=$1 GOARCH=$2 go build -trimpath -ldflags="-s -w" -o "$3" .); }
build darwin amd64 $t/mi; build darwin arm64 $t/ma; build linux amd64 $t/li
for s in macOS Linux; do
  d=$t/$s/OnlyFarms-Revelador; mkdir -p $d; cp "$doc/LEEME-$s.txt" $d/LEEME.txt
  if [ $s = macOS ]; then python3 "$here/fat.py" $d/OnlyFarms-Revelador $t/mi $t/ma; else cp $t/li $d/OnlyFarms-Revelador; cp "$doc/OnlyFarms.png" $d/; fi
  chmod 755 $d/OnlyFarms-Revelador; rm -f "$out/OnlyFarms-Revelador-$s.zip"; (cd $t/$s && zip -qr "$out/OnlyFarms-Revelador-$s.zip" OnlyFarms-Revelador)
done
mkdir -p $t/w; cp -r "$win" $t/w/OnlyFarms-Revelador; rm -f "$out/OnlyFarms-Revelador-Windows.zip"; (cd $t/w && zip -qr "$out/OnlyFarms-Revelador-Windows.zip" OnlyFarms-Revelador); rm -rf $t
