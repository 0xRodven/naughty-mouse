#!/usr/bin/env bash
# Naughty Mouse: copy naughty.lua into ~/.hammerspoon and load it from init.lua.
# Never overwrites anything: init.lua (and an older naughty.lua) are backed up first, the require line is added once.
# Usage: bash install.sh [--no-restart]
set -euo pipefail
SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HS="$HOME/.hammerspoon"
STAMP="$(date +%Y%m%d-%H%M%S)"
backup() {  # backup FILE -> prints the new backup path; never overwrites an older backup
  local b="$1.bak-naughty-$STAMP" n=1
  while [ -e "$b" ]; do b="$1.bak-naughty-$STAMP-$n"; n=$((n + 1)); done
  cp -p "$1" "$b"; echo "$b"
}
LINE='naughty = require("naughty")  -- Naughty Mouse (added by the naughty-mouse skill)'

mkdir -p "$HS"
if [ -f "$HS/init.lua" ]; then
  echo "backup: $(backup "$HS/init.lua")"
fi
if [ -f "$HS/naughty.lua" ] && ! cmp -s "$SKILL_DIR/naughty.lua" "$HS/naughty.lua"; then
  echo "backup: $(backup "$HS/naughty.lua") (your edits to the old naughty.lua are in there; put settings in naughty_config.lua)"
fi
cp "$SKILL_DIR/naughty.lua" "$HS/naughty.lua"
echo "copied: $HS/naughty.lua"

if grep -Eq '^[^-]*require[ (]*"naughty"' "$HS/init.lua" 2>/dev/null; then
  echo "init.lua already loads naughty: unchanged"
else
  printf '\n%s\n' "$LINE" >> "$HS/init.lua"
  echo "added to $HS/init.lua: $LINE"
fi

if [ "${1:-}" != "--no-restart" ]; then
  if pgrep -xq Hammerspoon; then killall Hammerspoon; sleep 1; fi
  open -a Hammerspoon
  echo "Hammerspoon (re)started. If it asks for Accessibility, allow it, then run this script again."
fi
