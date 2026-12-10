#!/usr/bin/env bash
# Naughty Mouse: remove it cleanly. init.lua is backed up, then only the require("naughty") line is removed.
# Usage: bash uninstall.sh [--keep-config] [--apps] [--no-restart]   (--apps also uninstalls the Hammerspoon and Handy apps)
set -euo pipefail
HS="$HOME/.hammerspoon"
STAMP="$(date +%Y%m%d-%H%M%S)"
backup() {  # backup FILE -> prints the new backup path; never overwrites an older backup
  local b="$1.bak-naughty-$STAMP" n=1
  while [ -e "$b" ]; do b="$1.bak-naughty-$STAMP-$n"; n=$((n + 1)); done
  cp -p "$1" "$b"; echo "$b"
}
KEEP=0; APPS=0; RESTART=1
for a in "$@"; do case "$a" in --keep-config) KEEP=1;; --apps) APPS=1;; --no-restart) RESTART=0;; esac; done

if [ -f "$HS/init.lua" ]; then
  B="$(backup "$HS/init.lua")"
  sed -i '' '/^[^-]*require[ (]*"naughty"/d' "$HS/init.lua"
  echo "removed the naughty line from $HS/init.lua (backup: $B)"
fi
rm -f "$HS/naughty.lua"
[ "$KEEP" = 1 ] || rm -f "$HS/naughty_config.lua"
if [ -d "$HOME/.naughty-mouse" ]; then rm -rf "$HOME/.naughty-mouse"; echo "removed ~/.naughty-mouse (wake word venv + model)"; fi
if [ "$RESTART" = 1 ] && pgrep -xq Hammerspoon; then killall Hammerspoon; sleep 1; open -a Hammerspoon; echo "Hammerspoon restarted without Naughty Mouse"; fi
if [ "$APPS" = 1 ]; then brew uninstall --cask hammerspoon handy || true; fi
echo "Done. Permissions you granted stay listed in System Settings > Privacy & Security; remove them there if you wish."
