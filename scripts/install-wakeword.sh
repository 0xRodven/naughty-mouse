#!/usr/bin/env bash
# Naughty Mouse, optional: offline "Hey Claude" wake word (Vosk, English small model, ~40 MB).
# Installs into ~/.naughty-mouse (its own Python venv, nothing global), then runs a self-test with a synthetic voice.
# Usage: bash install-wakeword.sh      (PYTHON=/path/to/python3 to choose the interpreter)
set -euo pipefail
SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$HOME/.naughty-mouse"
PY="${PYTHON:-python3}"
MODEL="vosk-model-small-en-us-0.15"
URL="https://alphacephei.com/vosk/models/$MODEL.zip"

command -v "$PY" >/dev/null || { echo "python3 not found: run 'xcode-select --install' or 'brew install python'"; exit 1; }
mkdir -p "$DEST"
cp "$SKILL_DIR/wakeword/heyclaude.py" "$SKILL_DIR/wakeword/requirements.txt" "$DEST/"
[ -x "$DEST/.venv/bin/python" ] || "$PY" -m venv "$DEST/.venv"
"$DEST/.venv/bin/python" -m pip install -q --upgrade pip
"$DEST/.venv/bin/python" -m pip install -q -r "$DEST/requirements.txt"
if [ ! -f "$DEST/$MODEL/.complete" ]; then
  echo "downloading $URL (about 40 MB)"
  rm -rf "${DEST:?}/$MODEL"
  curl -fsSL -o "$DEST/$MODEL.zip" "$URL"
  (cd "$DEST" && unzip -q -o "$MODEL.zip" && rm "$MODEL.zip")
  touch "$DEST/$MODEL/.complete"
fi

# Self-test: a synthetic voice says the wake phrase, then a request; we expect START, then STOP after the silence.
TMP="$(mktemp -d)"
say -v Samantha "Hey Claude, add a dark mode toggle to this page." -o "$TMP/t.aiff" 2>/dev/null || say "Hey Claude, add a dark mode toggle to this page." -o "$TMP/t.aiff"
afconvert -f WAVE -d LEI16@16000 -c 1 "$TMP/t.aiff" "$TMP/t.wav"
OUT="$("$DEST/.venv/bin/python" "$DEST/heyclaude.py" --wav "$TMP/t.wav" 2>&1)" || true
rm -rf "$TMP"
echo "$OUT"
if grep -q START <<<"$OUT" && grep -q STOP <<<"$OUT"; then
  echo "self-test OK: wake phrase heard, end of speech detected"
else
  echo "self-test FAILED: see reference/troubleshooting.md"; exit 1
fi

CFG="$HOME/.hammerspoon/naughty_config.lua"
if [ ! -f "$CFG" ]; then
  mkdir -p "$HOME/.hammerspoon"
  printf 'return {\n  WAKE_WORD = true,\n}\n' > "$CFG"
  echo "created $CFG with WAKE_WORD = true"
elif grep -Eq '^[^-]*WAKE_WORD' "$CFG"; then
  cp -p "$CFG" "$CFG.bak-naughty-$(date +%Y%m%d-%H%M%S)"
  sed -i '' -E '/^[[:space:]]*--/!s/WAKE_WORD[[:space:]]*=[[:space:]]*false/WAKE_WORD = true/' "$CFG"
  echo "$CFG: WAKE_WORD set to true"
elif grep -Eq '^[[:space:]]*return[[:space:]]*\{' "$CFG"; then
  cp -p "$CFG" "$CFG.bak-naughty-$(date +%Y%m%d-%H%M%S)"
  awk '!done && /^[[:space:]]*return[[:space:]]*\{/ { sub(/return[[:space:]]*\{/, "return {\n  WAKE_WORD = true,"); done = 1 } { print }' \
    "$CFG" > "$CFG.tmp" && mv "$CFG.tmp" "$CFG"
  echo "$CFG: added WAKE_WORD = true"
else
  echo "add the line  WAKE_WORD = true,  inside the table in $CFG"
fi
echo "Now restart Hammerspoon (killall Hammerspoon; sleep 1; open -a Hammerspoon) and allow the microphone for Hammerspoon."
