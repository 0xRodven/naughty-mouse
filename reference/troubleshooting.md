# Troubleshooting

First look: Hammerspoon menu bar icon > **Console**. Naughty Mouse writes lines starting with `[naughty]`; Lua errors
appear in red. After any change: `killall Hammerspoon; sleep 1; open -a Hammerspoon`.

## Nothing works at all
- Hammerspoon has no Accessibility permission (permissions.md), or it was granted to an older copy of the app:
  remove Hammerspoon from the Accessibility list with "−", add it again, restart it.
- `init.lua` does not load naughty: `grep naughty ~/.hammerspoon/init.lua` must show `naughty = require("naughty")`, and
  `~/.hammerspoon/naughty.lua` must exist. Run `bash "SKILL_DIR/scripts/install.sh"` again (SKILL_DIR = the folder with SKILL.md) (it is safe to re-run).
- An error earlier in your own init.lua stops everything after it: the console shows it. Fix it, or move the
  naughty line to the top of init.lua.

## Handy does not react to the chord or the wake word
1. Check Handy alone: hold its shortcut by hand in TextEdit (handy-setup.md, step 4). If that fails, it is a Handy
   problem (permissions, model not downloaded).
2. Run `open -g "hammerspoon://naughty?do=dictation-test"`: no overlay means Handy does not see the synthetic key.
3. **Restart Handy**: quit it from its menu bar icon (or `killall Handy`) and `open -a Handy`. After sleep, an update
   or a permission change, Handy sometimes stops seeing the fn key until it is restarted.
4. Still nothing: change the Transcribe Shortcut to Option+Space in Handy and set
   `DICTATION_KEY = { mods = { "alt" }, key = "space" }` in `~/.hammerspoon/naughty_config.lua` (handy-setup.md).
5. A password field, or an app using "Secure Keyboard Entry" (some terminals offer it in their menu), blocks
   synthetic keys for every app while it has focus. Click elsewhere or turn that option off.

Optional automatic fix: Naughty Mouse can watch Handy's log after each wake-word start and restart Handy if it
did not react. Check that your Handy version writes a line containing `state=Pressed` when you hold the shortcut:

```bash
tail -f ~/Library/Logs/com.pais.handy/handy.log     # hold the shortcut, watch for a "Pressed" line, Ctrl+C
```
If you see one, add `HANDY_WATCHDOG = true` (and `HANDY_LOG_PATTERN = "<text you saw>"` if it differs) to
naughty_config.lua. If the log has no such line, leave it off: it would restart Handy every time.

## Single clicks feel slow, or a drag selects badly
Naughty Mouse holds back a lone left or right click for 0.07 s (CHORD_WINDOW) to see if the other button follows.
If you notice it, lower `CHORD_WINDOW` (0.05); if chords are missed, raise it (0.10). Or set
`DICTATE_CHORD = false` to turn the chord off.

## Side buttons do nothing / go back in the browser instead
Run the probe (testing.md, step 0). No alert: your mouse software is intercepting them. Wrong numbers: set
`BUTTON_BACK` / `BUTTON_FORWARD`. They switch desktops only if you have more than one desktop.

## The screens stay black
Click or press any key (moving the mouse does not wake it, on purpose). The first second after the blackout ignores input on purpose (so the
second right-click does not undo it): wait a moment and try again. If the brightness stays low afterwards,
press the brightness-up key.

## Wake word: false starts or never triggers
- Too many false starts (TV, podcasts): mute it with Ctrl+Opt+Cmd+H while they play, or keep only one phrase:
  `WAKE_PHRASES = "hey claude"` in naughty_config.lua.
- Never triggers: test it alone in Terminal (testing.md, step 8: mute 👂 first, Ctrl+C to quit). If Terminal works but Hammerspoon does not,
  the microphone permission for Hammerspoon is missing. Speak at a normal distance; the detector adapts to your
  room's noise over the first 5 seconds after start.
- Change the wake phrase: `WAKE_PHRASES = "hey computer"` (comma-separated, ordinary English words the Vosk
  model knows) in naughty_config.lua, then `killall Hammerspoon; sleep 1; open -a Hammerspoon`. Test a new phrase first in
  Terminal: `~/.naughty-mouse/.venv/bin/python ~/.naughty-mouse/heyclaude.py --wake "hey computer"`.
- The listener keeps crashing (alert says so): the console shows the Python error. Most common: the model folder
  is missing; run `bash "SKILL_DIR/scripts/install-wakeword.sh"` again.

## Undo everything
`bash "SKILL_DIR/scripts/uninstall.sh"` (see SKILL.md, "Uninstall").
