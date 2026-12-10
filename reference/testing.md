# Test every gesture, one by one

Before you start: Hammerspoon is running with Accessibility allowed, its console (menu bar icon > Console)
shows `[naughty] started`, and Handy types text when you hold its shortcut by hand (handy-setup.md, step 4).
Each test says what you do and what you should see. If one fails, the line under it says where to look.

## 0. Probe: learn your mouse's button numbers
Press **Ctrl+Opt+Cmd+P** (or run `open -g "hammerspoon://naughty?do=probe"`). The alert "Probe ON" appears and
the gestures pause. Click each button once: an alert shows `Mouse button N = name`.
Typical 5-button mouse: 0 left, 1 right, 2 wheel, 3 back, 4 forward. Press Ctrl+Opt+Cmd+P again to stop.
If your side buttons show other numbers, put them in `~/.hammerspoon/naughty_config.lua` (if the file exists, add
only the two inner lines inside its braces; never a second `return`):

```lua
return {
  BUTTON_BACK = 3,
  BUTTON_FORWARD = 4,
}
```
and reload (`killall Hammerspoon; sleep 1; open -a Hammerspoon`).
- Side buttons show no alert at all: the mouse's own software (Logi Options+, etc.) is catching them.
  In that software, set those buttons back to their default ("Back"/"Forward", or "Middle button" style
  generic buttons) so macOS sees them as buttons 3 and 4.

## 1. Dictation key reaches Handy (no mouse needed)
In Terminal, run `open -g "hammerspoon://naughty?do=dictation-test"` and watch the screen: Handy's recording overlay
should appear for about 1.5 s, then cancel (Escape is sent; nothing is typed).
- No overlay: see troubleshooting.md, "Handy does not react".

## 2. Left + right, held = push-to-talk
In TextEdit, press **left and right together** and keep both down. Speak a sentence. Release.
You should see Handy's overlay while you hold, and the text typed after you release.
Single left clicks and right clicks must still work normally (select text, open a context menu).

## 3. Left + right, quick tap = talk until you go quiet
Tap left + right together and release at once. Speak. Without the wake word installed, an alert says
"Dictating… tap left + right again to stop": tap them again to finish. With the wake word installed (step 8),
it stops by itself about 2 s after you stop talking.

## 4. Side buttons = desktops
Create a second desktop first (Mission Control, Ctrl+Up, "+" at the top). Press the forward side button:
you move to the next desktop. Back side button: previous one.
- Nothing happens with `SPACES_METHOD = "gotoSpace"`: set `SPACES_METHOD = "keys"` in naughty_config.lua and turn on
  System Settings > Keyboard > Keyboard Shortcuts > Mission Control > "Move left a space" / "Move right a space".

## 5. Wheel held + drag (or scroll) = zoom
In Safari or Chrome, hold the wheel button down and move the mouse up: the page zooms in. Down: zooms out.
Turning the wheel while it is held down zooms too (its direction depends on your scroll settings). A single wheel click still works (opens a link in a new tab).
- Zoom goes the wrong way for you: `ZOOM_INVERT = true`.
- While wheel zoom is on, dragging with the wheel held no longer reaches apps (no wheel-drag pan or autoscroll).
  If you need that, set `WHEEL_ZOOM = false`.

## 6. Double wheel click = screenshot
Double-click the wheel. An alert "Screenshot saved" appears; a file `Screenshot YYYY-MM-DD at HH.MM.SS.png`
lands on the Desktop and the image is on the clipboard (paste it into a message to check). With two screens,
it captures the screen under the pointer. Same test without the mouse: `open -g "hammerspoon://naughty?do=screenshot"`.
- "Screenshot failed": Screen Recording permission for Hammerspoon (permissions.md).
- Your double-clicks are not recognized (you get two normal wheel clicks): `WHEEL_DOUBLE = 0.45`.

## 7. Double right-click = black screens
Double right-click quickly (both clicks within 0.45 s, and no left click just before). Every screen turns black;
the Mac keeps running (downloads, music, agents in the terminal continue; it does not sleep). Click or press a key
(moving the mouse alone does not wake it, so a bump on the couch keeps it dark): screens and brightness come back.
The first right-click may have opened a context menu; it is still there afterwards: press Escape or click away.
If the blackout lasts longer than your display-sleep delay, the displays really sleep under it and, if your Mac
locks on display sleep, you will see the login screen when you wake it. Same test: `open -g "hammerspoon://naughty?do=blackout"`.
- Screens black but the external one still glows a little: normal, Naughty Mouse only dims the built-in display's
  backlight; external monitors are covered with black, not switched off.

## 8. "Hey Claude" (only if you ran scripts/install-wakeword.sh)
A 👂 icon sits in the menu bar. Click into TextEdit and say **"Hey Claude"**. You hear a short "Tink" and Handy's
overlay appears: now say your sentence, then stay quiet. About 2 s after you stop, the text is typed.
(Handy starts recording at the Tink, so words said before it are not typed: wait for the sound.)
Ctrl+Opt+Cmd+H or a click on the icon mutes / unmutes the listener (icon changes).
- Nothing happens: Hammerspoon console, look for `[naughty] wake word:` lines and Python errors; microphone permission
  for Hammerspoon. Test the listener alone in Terminal: mute 👂 first (Ctrl+Opt+Cmd+H, so Handy does not type into
  Terminal), run `~/.naughty-mouse/.venv/bin/python ~/.naughty-mouse/heyclaude.py`, say "Hey Claude, testing": it prints
  START, then STOP. Ctrl+C to quit, then unmute 👂.

## 9. Off switch
`open -g "hammerspoon://naughty?do=stop"` turns every gesture off until the next reload
(`open -g "hammerspoon://naughty?do=start"` turns them back on).
