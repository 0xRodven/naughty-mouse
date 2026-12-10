# Handy setup (speech to text)

Handy is a free, open-source, offline speech-to-text app (github.com/cjpais/Handy). You hold a shortcut, speak,
release, and it types the text where your cursor is. Naughty Mouse presses that shortcut for you.

Sources, read on 2026-12-09: the Handy README (github.com/cjpais/Handy), `brew info --cask handy` (cask 0.10.2;
latest GitHub release v0.10.3, 2026-12-07). Menu names below are from that README and Handy's English UI strings;
they may move in later versions.

## 1. Install and first launch

Already installed if you followed SKILL.md step 1; otherwise `brew install --cask handy`. Then:

```bash
open -a Handy
```

The Homebrew cask is maintained by the Homebrew community, not by the Handy developers (the README says so).
Downloading the .dmg from the GitHub Releases page works too.

On first launch Handy walks you through:
- **Microphone** and **Accessibility** permissions: allow both (see permissions.md).
- **A speech model** to download. Any model works; a small, fast one is fine to start (you can change it later
  in Settings > Models).

## 2. The shortcut

Settings > **General**:

- **Transcribe Shortcut**: click it, then press **fn** (the Globe key, bottom-left on Apple keyboards).
  Handy's default on macOS is Option+Space.
- **Shortcut Behavior**: choose **Hold** (push-to-talk: records while the key is down, transcribes on release).
  Naughty Mouse holds the key while you talk and lets go when you stop; "Toggle" would break that.

On a Mac keyboard, stop macOS from also using that key: System Settings > Keyboard >
"Press 🌐 key to" (or "Press fn key to") > **Do Nothing**. Otherwise the emoji picker or Apple's own dictation
can pop up together with Handy.

Leave Settings > Debug (open it with Cmd+Shift+D) > **Keyboard Implementation** on its default (HandyKeys on macOS).

If you have no Apple keyboard, or fn does not work for you: set the Transcribe Shortcut to **Option+Space**
instead and put this line in `~/.hammerspoon/naughty_config.lua` (create the file with exactly this content if it
does not exist; if it exists, add only the middle line inside its braces):

```lua
return {
  DICTATION_KEY = { mods = { "alt" }, key = "space" },
}
```

(The Handy README notes that fn/Globe shortcuts only work from Apple keyboards. Naughty Mouse sends the key from
software, so try fn first; switch to Option+Space if `dictation-test` in testing.md shows no reaction.)

## 3. Keep it running

Settings > **Advanced** > **Launch on Startup**: on. Handy lives in the menu bar; closing its window does not quit it.

## 4. Check it by hand before Naughty Mouse

Click in a text field (TextEdit, Notes), hold your shortcut, say "testing one two three", release.
The text should appear within a second or two. If not, fix this first: Naughty Mouse only presses the key.

Useful command lines (from the README): `/Applications/Handy.app/Contents/MacOS/Handy --toggle-transcription`
starts or stops a recording, `--cancel` cancels it.
