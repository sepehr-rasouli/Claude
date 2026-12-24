#!/bin/bash
# Format and syntax-check all scripts (4 at a time).
cd "$(dirname "$0")/.."; python3 tools/gdfmt.py scripts/*.gd tests/*.gd tools/*.gd; godot --headless --path . --import >/dev/null 2>&1
o=$(ls scripts/*.gd tests/*.gd tools/*.gd | xargs -P4 -I{} sh -c 'o=$(godot --headless --path . --check-only -s {} 2>&1 | grep -A1 "SCRIPT ERROR" | grep -v "^--" | head -6); [ -n "$o" ] && printf "%s\n%s\n" "{}" "$o"'); [ -z "$o" ] && { echo "scripts ok"; exit 0; }; echo "$o"; exit 1
