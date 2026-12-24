#!/bin/bash
# tests/drive.sh SECONDS "args" "args" ... : run scripted drives in parallel, stop early on script errors
cd "$(dirname "$0")/.."; S=$1; shift; i=0
for a in "$@"; do i=$((i+1)); ( timeout $S godot --headless --path . --fixed-fps 30 -s ${TEST:-tests/drive_test.gd} -- --fresh --nosave $a 2>&1 | grep --line-buffered -vE "^$|Godot E|leaked|cleanup|in use|clear \(" | awk -v p="[$a] " '{print p $0; fflush()} /SCRIPT ERROR/{if(++n>2) exit}' ) & done; wait
