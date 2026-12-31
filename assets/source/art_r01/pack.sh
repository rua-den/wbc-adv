#!/usr/bin/env bash
# Technical packing only; retain the four original ImageGen masters unchanged.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
dst="$src/../../art_r01"
mkdir -p "$dst"
for stage in stage01 stage02; do
  magick "$src/${stage}_master.png" -alpha off -filter box -resize '360x440!' +dither -colors 160 -strip PNG8:"$dst/${stage}.png"
done
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Measured alpha gutters between each of the five original isolated silhouettes.
# Separate crop ranges deliberately avoid slicing the unbalanced sprite sizes.
regions=( '410x720+0+0' '505x720+410+0' '380x720+915+0' '465x720+1295+0' '423x720+1760+0' )
for i in "${!regions[@]}"; do
  magick "$src/ally_roster_master.png" -crop "${regions[$i]}" +repage -channel A -threshold 75% +channel -trim +repage -filter box -resize '58x58' -channel A -threshold 50% +channel -gravity center -background none -extent 64x64 -strip PNG32:"$tmp/$i.png"
done
magick "$tmp/0.png" "$tmp/1.png" "$tmp/2.png" "$tmp/3.png" "$tmp/4.png" +append -strip PNG32:"$dst/ally_portraits.png"
