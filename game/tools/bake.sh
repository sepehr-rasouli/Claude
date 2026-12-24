#!/bin/bash
# Bake pipeline output into streamable Godot resources (shared library first, then chunks in 4 processes).
cd "$(dirname "$0")/.."; L=$(mktemp -d); rm -rf world/near world/shell
godot --headless --path . -s tools/bake.gd -- shared > $L/s 2>&1
for i in 0 1 2 3; do godot --headless --path . -s tools/bake.gd -- chunks=$i/4 > $L/$i 2>&1 & done; wait
cat $L/* | grep -E "bake done"; e=$(cat $L/* | grep -cE "ERROR"); echo "errors: $e, near chunks: $(ls world/near | wc -l), shells: $(ls world/shell | wc -l)"; [ "$e" = 0 ] || { cat $L/* | grep -A2 ERROR | sort | uniq -c | sort -rn | sed -n 1,8p; exit 1; }
