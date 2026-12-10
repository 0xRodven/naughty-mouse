# macOS permissions for Naughty Mouse

macOS asks for each permission the first time an app needs it. If you clicked "Don't allow", or nothing happens,
open the pane below and switch the app on. Accessibility, Input Monitoring and Screen Recording also have a "+"
button to add an app that is not listed. **Microphone has no "+"**: an app appears there only after it has asked
once. If you refused, switch it on in that list; if it is not listed, reset the question and trigger it again:
`tccutil reset Microphone org.hammerspoon.Hammerspoon` (or `com.pais.handy`), restart the app, use the feature.
After changing a permission, **quit and reopen the app** (Hammerspoon: `killall Hammerspoon; sleep 1; open -a Hammerspoon`).

Open each pane straight from Terminal:

```bash
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"     # Input Monitoring
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"  # Screen & System Audio Recording
```

| App | Accessibility | Input Monitoring | Microphone | Screen Recording |
|---|---|---|---|---|
| **Hammerspoon** | **required**: reads the mouse, presses the dictation key, zooms, switches desktops | recommended: the "any key wakes the screens" part of the blackout | only with the wake word (the Python listener runs as a child of Hammerspoon, so macOS asks on Hammerspoon's behalf) | only for the double-wheel screenshot |
| **Handy** | **required**: its keyboard shortcut and pasting the text | if its shortcut never fires, add it here too | **required**: it records you | no |
| **Terminal** (or iTerm, the app you run the scripts from) | no | no | only if you test the wake word live from the terminal (`~/.naughty-mouse/.venv/bin/python ~/.naughty-mouse/heyclaude.py`) | no |

How to tell what is missing:

- Gestures do nothing at all: Hammerspoon has no Accessibility. In the Hammerspoon menu bar icon > Preferences,
  "Accessibility" must be green ("Enable Accessibility" button otherwise).
- Screenshot shows only your wallpaper and empty windows, or the alert says "Screenshot failed": Screen Recording
  for Hammerspoon, then restart Hammerspoon.
- First screenshot: macOS may ask "Hammerspoon would like to access files in your Desktop folder": Allow (or set
  `SCREENSHOT_DIR` to another folder). If refused, the alert says the image is on the clipboard only.
  Recent macOS versions ask again every so often ("… is requesting to bypass the system private window picker"
  or a monthly reminder): choose Allow.
- Wake word icon shows 👂 but never reacts: Microphone for Hammerspoon. The Hammerspoon console
  (menu bar icon > Console) shows `[naughty]` lines and any Python error.
- Handy records nothing: Microphone for Handy; check the level meter in Handy's window.
