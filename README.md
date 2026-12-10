# Naughty Mouse

Supercharge your mouse for Claude Code. Free tools, all running on your Mac.

| Gesture | Does |
|---|---|
| Left + right click together | talk: Handy turns your voice into text, offline, right in Claude Code's prompt |
| Double wheel click | screenshot of the screen under the pointer, ready to paste |
| Side buttons | previous / next desktop |
| Wheel held + move up/down | zoom in / out |
| Double right-click | all screens black, the Mac keeps working |

Built on [Hammerspoon](https://www.hammerspoon.org) and [Handy](https://github.com/cjpais/Handy). No cloud, no API key, no audio saved.

## Install

It is a Claude Code skill. Clone it into your skills folder, then ask Claude Code to set it up:

```sh
git clone https://github.com/0xRodven/naughty-mouse ~/.claude/skills/naughty-mouse
```

Then, in Claude Code: `/naughty-mouse`

Claude installs and checks each piece with you. Uninstall anytime with `scripts/uninstall.sh`.

## Make it yours

Ask Claude Code to remap any button. Settings live in `~/.hammerspoon/naughty_config.lua`.

MIT License.
