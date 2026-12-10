---
name: naughty-mouse
description: Set up "Naughty Mouse" on a Mac - drive it from the sofa with a 5-button mouse and your voice. Left + right click together dictates text through Handy (offline speech to text), side buttons switch desktops, wheel held + drag zooms, double wheel click takes a screenshot, double right-click blacks out the screens without sleeping, and an optional offline "Hey Claude" wake word starts dictation hands-free. Built on Hammerspoon. Use when the user says "Naughty Mouse", "dictate with my mouse", "mouse dictation", "Hey Claude wake word", "voice wake word mac", "mouse gestures mac", "control my Mac from the couch/sofa", "push to talk with mouse buttons", or wants to talk to Claude Code without the keyboard.
---

# Naughty Mouse

Lean back, mouse in hand, and talk to your Mac (and to Claude Code in the terminal) without a keyboard.

| Gesture | Does |
|---|---|
| Left + right together, **held** | push-to-talk: Handy records while you hold, types the text when you release |
| Left + right, **quick tap** | talk freely; stops when you go quiet (with the wake word installed) or at the next tap |
| Side buttons | previous / next desktop (Space) |
| Wheel held + move up/down (or scroll) | zoom in / out (Cmd+= / Cmd+-) |
| Double wheel click | screenshot of the screen under the pointer, on the Desktop and the clipboard |
| Double right-click | all screens black, the Mac keeps working (no sleep); a click or a key brings them back |
| "Hey Claude…" (optional) | hands-free dictation, offline, stops ~2 s after you stop talking |

Pieces: **Hammerspoon** (reads the mouse, runs `naughty.lua`), **Handy** (speech to text, offline), and optionally
a small Python listener (`wakeword/heyclaude.py`, Vosk, offline). Nothing is sent to the internet; no audio is saved.

Files in this skill:
- `naughty.lua`: the Hammerspoon module. Settings at the top; your overrides go in `~/.hammerspoon/naughty_config.lua`.
- `scripts/install.sh`, `scripts/install-wakeword.sh`, `scripts/uninstall.sh`.
- `wakeword/heyclaude.py`, `wakeword/requirements.txt`.
- `reference/handy-setup.md`, `reference/permissions.md`, `reference/testing.md`, `reference/troubleshooting.md`.

Below, `SKILL_DIR` means the folder containing this SKILL.md. Run the commands from a terminal.

## Workflow

### 0. Ask first (one message)
1. Which gestures do you want? (default: all). Any you do not want become `false` in step 5.
2. Do you want the "Hey Claude" wake word? (needs microphone access for Hammerspoon, ~40 MB model, Python 3.9+)
3. Do you use an Apple keyboard / a Mac laptop? If not, plan for Option+Space instead of fn (step 2).
Requirements: macOS 13 or later, Homebrew, a mouse with at least 3 buttons (5 for the side-button gesture).
Check: `sw_vers -productVersion` and `brew --version`.

### 1. Install the apps
```bash
brew install --cask hammerspoon handy
```
Then open Hammerspoon once: `open -a Hammerspoon`. If macOS says it was downloaded from the Internet, click Open.
Hammerspoon then asks for **Accessibility**, either with a system prompt or in its own Preferences window
("Enable Accessibility" button): allow it (System Settings > Privacy & Security > Accessibility > Hammerspoon on).
Do the same for Handy in step 2. In Hammerspoon's menu bar icon >
Preferences, tick "Launch Hammerspoon at login".

### 2. Set up Handy
Follow `reference/handy-setup.md`: permissions, a speech model, **Transcribe Shortcut = fn**,
**Shortcut Behavior = Hold**, Launch on Startup. Then check that holding fn in TextEdit and speaking types text.
No Apple keyboard, or fn does not work: use Option+Space as described there.

### 3. Install Naughty Mouse into Hammerspoon
```bash
bash "SKILL_DIR/scripts/install.sh"
```
It copies `naughty.lua` into `~/.hammerspoon/`, backs up `init.lua` first (`init.lua.bak-naughty-<date>`), adds one
line `naughty = require("naughty")` only if it is not there yet, and restarts Hammerspoon. Safe to run again.
Hammerspoon's console (menu bar icon > Console) should now show `[naughty] started`.

### 4. Permissions
Go through `reference/permissions.md`. Minimum: Accessibility for Hammerspoon and Handy, Microphone for Handy.
Screenshot gesture: Screen Recording for Hammerspoon. Wake word: Microphone for Hammerspoon.
Restart an app after changing its permissions.

### 5. Find your mouse's button numbers, set your options
Press **Ctrl+Opt+Cmd+P** (probe mode), click each mouse button, note the numbers shown, press Ctrl+Opt+Cmd+P again.
If they differ from 2 (wheel), 3 (back), 4 (forward), or to turn gestures off, edit `~/.hammerspoon/naughty_config.lua`.
It is **one** Lua table: `return { ... }` with one `KEY = value,` per line. If the file already exists (for example
with `DICTATION_KEY` from step 2), add your lines inside its braces; never add a second `return`.
Full example:
```lua
return {
  BUTTON_MIDDLE = 2,
  BUTTON_BACK = 3,
  BUTTON_FORWARD = 4,
  -- DICTATE_CHORD = false, SPACES_SIDE_BUTTONS = false, WHEEL_ZOOM = false,
  -- WHEEL_DOUBLE_SCREENSHOT = false, RIGHT_DOUBLE_BLACKOUT = false,
  -- DICTATION_KEY = { mods = { "alt" }, key = "space" },   -- if Handy uses Option+Space
  -- WAKE_WORD = true,   -- step 7 sets this for you
}
```
Every setting and its default is listed at the top of `naughty.lua`. If the file has a mistake, an alert says
"error in naughty_config.lua" and the defaults are used. Apply with `killall Hammerspoon; sleep 1; open -a Hammerspoon`.
Keep your settings in `naughty_config.lua`, not in `naughty.lua`: a later install replaces `naughty.lua` (after backing it up).

### 6. Test every gesture
Follow `reference/testing.md`: tests 0 to 7 and 9 now; test 8 (and the auto-stop in test 3) after step 7.
Start with test 1: run `open -g "hammerspoon://naughty?do=dictation-test"` from Terminal and watch for Handy's
overlay for 1.5 s. That proves Hammerspoon
can drive Handy before you touch the mouse.

### 7. Optional: "Hey Claude" wake word
```bash
bash "SKILL_DIR/scripts/install-wakeword.sh"
```
It creates `~/.naughty-mouse/` with its own Python environment (nothing installed globally), downloads the Vosk
English small model (`vosk-model-small-en-us-0.15`, ~40 MB), runs a self-test with a synthetic voice
(expect `self-test OK`), and sets `WAKE_WORD = true` in `naughty_config.lua` (creating it, or editing it after a backup). Then:
```bash
killall Hammerspoon; sleep 1; open -a Hammerspoon
```
Allow the microphone for Hammerspoon when asked (or in permissions.md), then restart Hammerspoon once more
(`killall Hammerspoon; sleep 1; open -a Hammerspoon`): the listener opened the microphone before you allowed it and stays
deaf until restarted. A 👂 appears in the menu bar.
Say "Hey Claude", wait for the "Tink" sound, speak, stop: the text is typed ~2 s later.
Ctrl+Opt+Cmd+H (or a click on 👂) mutes / unmutes (muted, it ignores speech, but the microphone stays open, so
macOS's orange microphone dot stays on; set `WAKE_WORD = false` to close it). Wake phrases are set by `WAKE_PHRASES` in naughty_config.lua
(default `"hey claude,okay claude,hi claude"`).

With Claude Code: click into the terminal running `claude`, then dictate; Handy types into the prompt.
Check the text, correct it if needed, then press Return yourself.

### 8. Done
Tell the user what works, which gestures are off, and where their settings live (`~/.hammerspoon/naughty_config.lua`).

## Uninstall
```bash
bash "SKILL_DIR/scripts/uninstall.sh"            # removes the require line (init.lua backed up first), naughty.lua, naughty_config.lua, ~/.naughty-mouse
bash "SKILL_DIR/scripts/uninstall.sh" --keep-config   # same, but keeps naughty_config.lua
bash "SKILL_DIR/scripts/uninstall.sh" --apps          # also: brew uninstall --cask hammerspoon handy
```
Permissions stay listed in System Settings > Privacy & Security until you remove them there. If you changed
System Settings > Keyboard > "Press 🌐 key to" in step 2, set it back to what you had.

## When something does not work
`reference/troubleshooting.md`. Most common: Handy stops reacting to fn after sleep or an update:
**restart Handy** (`killall Handy; open -a Handy`). Still nothing: switch Handy and `DICTATION_KEY` to Option+Space.

## How it works (for changes)
- Hammerspoon event taps watch mouse buttons. Clicks that are not part of a gesture are replayed unchanged; every
  event Naughty Mouse re-posts carries the tag `7171` in `eventSourceUserData`, so its own taps let it through
  instead of catching it again.
- A lone left or right click is held back 0.07 s (`CHORD_WINDOW`) to see whether the other button follows.
- Dictation = Hammerspoon holding down Handy's shortcut (fn by default) with Handy in Hold mode.
- Blackout = a black `hs.canvas` over every screen at screen-saver level, built-in display brightness to 0,
  and `hs.caffeinate` keeping the Mac awake. External monitors are covered, not switched off.
- Wake word: `naughty.lua` starts `~/.naughty-mouse/.venv/bin/python heyclaude.py` and reads its output line by line.
  `START` = press the key, `STOP` = release it. It sends back `IGNORE`, `PAUSE`, `RESUME`, `DICTATE`.
  Vosk listens with a small grammar (wake phrases + sound-alikes like "cloud", "Claire", "Clyde"), which caught
  9/9 wake phrases with 0/21 false starts on synthetic voices in our test; free recognition caught 4/9.
  End of speech is a level detector: 2 s below the room's noise level + 10 dB.

## Sources (checked 2026-12-09)
- `brew info --cask hammerspoon`: Hammerspoon 1.1.1, cask https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/h/hammerspoon.rb
- `brew info --cask handy`: Handy 0.10.2 in Homebrew; latest GitHub release v0.10.3 (2026-12-07), https://github.com/cjpais/Handy
- Handy README (install, Cmd+Shift+D debug, `--toggle-transcription`, fn/Globe only from Apple keyboards) and its English UI strings (Transcribe Shortcut, Shortcut Behavior > Hold, Advanced > Launch on Startup)
- Vosk model list https://alphacephei.com/vosk/models ; `vosk-model-small-en-us-0.15.zip` answered HTTP 200, 41,205,931 bytes
- Hammerspoon API docs https://www.hammerspoon.org/docs/ (hs.eventtap, hs.spaces, hs.canvas, hs.brightness, hs.caffeinate, hs.task)
