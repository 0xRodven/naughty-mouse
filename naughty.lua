-- naughty.lua : "Naughty Mouse" for Hammerspoon.
-- Drive your Mac from the sofa with a 5-button mouse and your voice.
--
--   left + right together ....... dictation (Handy). Hold = push-to-talk; quick tap = talk, stops when you go quiet
--   side buttons ................ previous / next desktop (Space)
--   hold wheel + drag or scroll . zoom in / out (sends Cmd+= / Cmd+-)
--   double-click wheel .......... screenshot of the screen under the pointer (Desktop + clipboard)
--   double right-click .......... screens go black, the Mac keeps running; any click or key wakes them
--   "Hey Claude" (optional) ..... hands-free dictation, offline wake word (see wakeword/heyclaude.py)
--
-- Load it from ~/.hammerspoon/init.lua with one line:   naughty = require("naughty")
-- Settings: edit CONFIG below, or (better, survives updates) create ~/.hammerspoon/naughty_config.lua that
-- returns a table of overrides, e.g.  return { BUTTON_BACK = 3, WAKE_WORD = true }
-- Hotkeys: Ctrl+Opt+Cmd+P = probe mode (shows each mouse button's number); Ctrl+Opt+Cmd+H = wake word on/off.

local CONFIG = {
  -- Mouse button numbers as macOS reports them. Run the probe (Ctrl+Opt+Cmd+P) and click each button.
  BUTTON_MIDDLE = 2,
  BUTTON_BACK = 3,          -- side button that goes to the previous desktop
  BUTTON_FORWARD = 4,       -- side button that goes to the next desktop

  -- Gestures: set any of them to false to turn it off.
  DICTATE_CHORD = true,             -- left + right together = dictation
  SPACES_SIDE_BUTTONS = true,       -- side buttons = previous / next desktop
  WHEEL_ZOOM = true,                -- hold wheel + drag up/down (or scroll) = zoom
  WHEEL_DOUBLE_SCREENSHOT = true,   -- double-click wheel = screenshot of the screen under the pointer
  RIGHT_DOUBLE_BLACKOUT = true,     -- double right-click = black screens, no sleep
  WAKE_WORD = false,                -- "Hey Claude": needs scripts/install-wakeword.sh first

  -- The shortcut Handy listens to (Handy > Settings > General > Transcribe Shortcut, Shortcut Behavior = Hold).
  -- Hammerspoon presses it for you. "fn" is the default; if Handy does not react to it, set Handy to
  -- Option+Space and use  DICTATION_KEY = { mods = { "alt" }, key = "space" }.
  DICTATION_KEY = { mods = {}, key = "fn" },

  CHORD_WINDOW = 0.07,      -- seconds a single click is held back to see if the other button follows
  CHORD_LONG = 0.35,        -- chord held at least this long = push-to-talk; shorter = hands-free until silence
  DICTATION_MAX = 120,      -- seconds; safety release of the dictation key
  SPACES_METHOD = "gotoSpace", -- "gotoSpace" (hs.spaces) or "keys" (sends Ctrl+Left / Ctrl+Right)
  ZOOM_STEP_PX = 40,        -- pixels of vertical drag per zoom step
  ZOOM_INVERT = false,      -- false: drag up = zoom in. true: reversed (drag and scroll)
  WHEEL_DOUBLE = 0.30,      -- seconds between two wheel clicks to count as a double-click
  RIGHT_DOUBLE = 0.45,      -- seconds between two right clicks to count as a double-click
  SCREENSHOT_DIR = os.getenv("HOME") .. "/Desktop",
  WAKE_PHRASES = "hey claude,okay claude,hi claude",  -- comma-separated; plain English words only
  WAKE_DIR = os.getenv("HOME") .. "/.naughty-mouse",   -- where install-wakeword.sh puts the venv, model and script
  -- Optional watchdog: after a wake-word start, check Handy's log for a key press; restart Handy if absent.
  -- Off by default because the log format can change between Handy versions. See reference/troubleshooting.md.
  HANDY_WATCHDOG = false,
  HANDY_LOG = os.getenv("HOME") .. "/Library/Logs/com.pais.handy/handy.log",
  HANDY_LOG_PATTERN = "state=Pressed",
  HANDY_BUNDLE = "com.pais.handy",
  HOTKEY_PROBE = { { "ctrl", "alt", "cmd" }, "p" },
  HOTKEY_WAKE_TOGGLE = { { "ctrl", "alt", "cmd" }, "h" },
}

if hs.fs.attributes(hs.configdir .. "/naughty_config.lua") then
  local ok, user = pcall(require, "naughty_config")
  if ok and type(user) == "table" then
    for k, v in pairs(user) do CONFIG[k] = v end
  else
    print("[naughty] naughty_config.lua could not be loaded: " .. tostring(user))
    hs.alert.show("Naughty Mouse: error in naughty_config.lua, using defaults (see Hammerspoon console)", 5)
  end
end

local M = { config = CONFIG, taps = {} }
local T, P = hs.eventtap.event.types, hs.eventtap.event.properties
local MARK = 7171   -- events we re-post carry this tag so our own taps let them through

local function log(msg) print("[naughty] " .. msg) end
local function marked(e) return e:getProperty(P.eventSourceUserData) == MARK end
local function repost(e) e:setProperty(P.eventSourceUserData, MARK):post() end

---------------------------------------------------------------------------------------------- dictation key
local D = { held = false, safety = nil }
M.dictation = D

local function postKey(down)
  local k = CONFIG.DICTATION_KEY
  if k.key == "fn" and #k.mods == 0 then
    hs.eventtap.event.newKeyEvent("fn", down):post()
    return
  end
  if down then
    for _, m in ipairs(k.mods) do hs.eventtap.event.newKeyEvent(m, true):post() end
    hs.eventtap.event.newKeyEvent(k.mods, k.key, true):post()
  else
    hs.eventtap.event.newKeyEvent(k.mods, k.key, false):post()
    for i = #k.mods, 1, -1 do hs.eventtap.event.newKeyEvent(k.mods[i], false):post() end
  end
end

function M.dictationPress()
  if D.held then return end
  D.held = true
  postKey(true)
  D.safety = hs.timer.doAfter(CONFIG.DICTATION_MAX, function() M.dictationRelease() end)
end

function M.dictationRelease()
  if D.safety then D.safety:stop(); D.safety = nil end
  if not D.held then return end
  D.held = false
  postKey(false)
end

---------------------------------------------------------------------------------------------- wake word bridge
local W = { task = nil, buffer = "", active = true, quickExits = 0, stopping = false, menu = nil }
M.wake = W

local function wakeSend(cmd)
  if W.task and W.task:isRunning() then W.task:setInput(cmd .. "\n") end
end
M.wakeSend = wakeSend

local function wakeRunning() return W.task ~= nil and W.task:isRunning() end

local function handyWatchdog()
  local f = io.open(CONFIG.HANDY_LOG, "r")
  local before = f and f:seek("end") or nil
  if f then f:close() end
  if not before then return end
  hs.timer.doAfter(1.0, function()
    local g = io.open(CONFIG.HANDY_LOG, "r"); if not g then return end
    g:seek("set", before); local fresh = g:read("a") or ""; g:close()
    if not fresh:find(CONFIG.HANDY_LOG_PATTERN, 1, true) then
      M.dictationRelease()
      wakeSend("IGNORE")
      hs.alert.show("Handy did not react: restarting it. Say it again in 5 seconds.")
      local h = hs.application.get(CONFIG.HANDY_BUNDLE); if h then h:kill() end
      hs.timer.doAfter(2, function() hs.application.launchOrFocusByBundleID(CONFIG.HANDY_BUNDLE) end)
    end
  end)
end

local function wakeLine(line)
  if line == "START" then
    if D.held or not W.active then wakeSend("IGNORE"); return end
    local s = hs.sound.getByName("Tink"); if s then s:play() end
    M.dictationPress()
    if CONFIG.HANDY_WATCHDOG then handyWatchdog() end
  elseif line == "STOP" then
    M.dictationRelease()
  elseif line ~= "" then
    log("wake word: " .. line)
  end
end

local function wakeShow()
  if W.menu then W.menu:setTitle(W.active and "👂" or "🔇") end
end

local function wakeStart()
  local py = CONFIG.WAKE_DIR .. "/.venv/bin/python"
  local script = CONFIG.WAKE_DIR .. "/heyclaude.py"
  if not hs.fs.attributes(py) or not hs.fs.attributes(script) then
    hs.alert.show("Naughty Mouse: wake word not installed (run scripts/install-wakeword.sh)")
    return
  end
  local started = hs.timer.secondsSinceEpoch()
  local this
  this = hs.task.new(py,
    function(code, _, err)
      if W.task ~= this then return end   -- an older listener, already replaced
      M.dictationRelease()
      if W.stopping then return end
      if err and err ~= "" then log("wake word exited (" .. tostring(code) .. "): " .. err) end
      if hs.timer.secondsSinceEpoch() - started < 5 then W.quickExits = W.quickExits + 1 else W.quickExits = 0 end
      if W.quickExits >= 3 then
        hs.alert.show("Naughty Mouse: the wake word keeps crashing. Open the Hammerspoon console for details.")
        return
      end
      W.restartTimer = hs.timer.doAfter(5, wakeStart)
    end,
    function(_, out, err)
      if err and err ~= "" then log("wake word: " .. err) end
      W.buffer = W.buffer .. (out or "")
      while true do
        local l, rest = W.buffer:match("^([^\n]*)\n(.*)$")
        if not l then break end
        W.buffer = rest
        wakeLine(l)
      end
      return true
    end,
    { "-u", script, "--wake", CONFIG.WAKE_PHRASES })
  W.task = this
  W.task:start()
  if not W.active then hs.timer.doAfter(1, function() wakeSend("PAUSE") end) end
end

function M.wakeToggle()
  W.active = not W.active
  wakeSend(W.active and "RESUME" or "PAUSE")
  wakeShow()
  hs.alert.show(W.active and "Hey Claude: listening" or "Hey Claude: muted")
end

---------------------------------------------------------------------------------------------- gesture 1: left + right = dictation
local function chordTap()
  local CH = { pending = nil, timer = nil, chord = false, start = 0, released = false, ups = {}, stopAsked = false }
  local function flush()
    if CH.timer then CH.timer:stop(); CH.timer = nil end
    local ev = CH.pending; CH.pending = nil
    if ev then repost(ev) end
  end
  return hs.eventtap.new({ T.leftMouseDown, T.leftMouseUp, T.rightMouseDown, T.rightMouseUp,
    T.leftMouseDragged, T.rightMouseDragged }, function(e)
    if marked(e) then return false end
    local t = e:getType()
    local down = (t == T.leftMouseDown or t == T.rightMouseDown)
    local up = (t == T.leftMouseUp or t == T.rightMouseUp)
    if CH.chord then
      if up then
        CH.ups[t] = true
        if CH.ups[T.leftMouseUp] and CH.ups[T.rightMouseUp] then CH.chord = false end
        if not CH.released then
          CH.released = true
          local held = hs.timer.secondsSinceEpoch() - CH.start
          if CH.stopAsked then
            -- this chord was the "stop" tap: dictation already stopped
          elseif held >= CONFIG.CHORD_LONG then
            M.dictationRelease()                     -- push-to-talk: release = stop
          elseif wakeRunning() then
            wakeSend("DICTATE")                      -- quick tap: stop when the speaker goes quiet
          else
            hs.alert.show("Dictating… tap left + right again to stop", 1.2)
          end
        end
      end
      return true
    end
    if down then
      if CH.pending and CH.pending:getType() ~= t then
        -- the other button arrived inside the window: it is a chord
        if CH.timer then CH.timer:stop(); CH.timer = nil end
        CH.pending = nil
        CH.chord, CH.released, CH.ups, CH.start, CH.stopAsked = true, false, {}, hs.timer.secondsSinceEpoch(), false
        if D.held then
          CH.stopAsked = true
          wakeSend("IGNORE")
          M.dictationRelease()
        else
          M.dictationPress()
        end
        return true
      end
      flush()
      CH.pending = e:copy()
      CH.timer = hs.timer.doAfter(CONFIG.CHORD_WINDOW, flush)
      return true
    end
    if CH.pending then
      flush()
      if up then
        local copy = e:copy()
        hs.timer.doAfter(0, function() repost(copy) end)
      end
      return true   -- a tiny drag during the window is dropped
    end
    return false
  end)
end

---------------------------------------------------------------------------------------------- gesture 2: side buttons = Spaces
local function goSpace(dir)
  if CONFIG.SPACES_METHOD == "keys" then
    hs.eventtap.keyStroke({ "ctrl", "fn" }, dir, 0)   -- arrow keys carry the fn flag on macOS
    return
  end
  local sc = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local list, cur = hs.spaces.spacesForScreen(sc) or {}, hs.spaces.activeSpaceOnScreen(sc)
  for i, id in ipairs(list) do
    if id == cur then
      local target = list[i + (dir == "left" and -1 or 1)]
      if target then hs.spaces.gotoSpace(target) end
      return
    end
  end
end

local function spacesTap()
  return hs.eventtap.new({ T.otherMouseDown, T.otherMouseUp }, function(e)
    local b = e:getProperty(P.mouseEventButtonNumber)
    if b ~= CONFIG.BUTTON_BACK and b ~= CONFIG.BUTTON_FORWARD then return false end
    if e:getType() == T.otherMouseDown then
      local dir = (b == CONFIG.BUTTON_BACK) and "left" or "right"
      hs.timer.doAfter(0, function() goSpace(dir) end)
    end
    return true
  end)
end

---------------------------------------------------------------------------------------------- gestures 3 + 4: wheel zoom, wheel double-click screenshot
function M.screenshot()
  local sc = hs.mouse.getCurrentScreen() or hs.screen.mainScreen()
  local img = sc:snapshot()
  if not img then hs.alert.show("Screenshot failed: give Hammerspoon Screen Recording permission"); return end
  local path = CONFIG.SCREENSHOT_DIR .. "/Screenshot " .. os.date("%Y-%m-%d at %H.%M.%S") .. ".png"
  local saved = img:saveToFile(path)
  hs.pasteboard.writeObjects(img)
  local snd = hs.sound.getByFile("/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aiff")
    or hs.sound.getByName("Pop")
  if snd then snd:play() end
  hs.alert.show(saved and "Screenshot saved" or "Screenshot on the clipboard only (could not write to " .. CONFIG.SCREENSHOT_DIR .. ")", sc, saved and 0.6 or 3)
end

local function middleTap()
  local MZ = { held = false, acc = 0, used = false, pos = nil, double = nil }
  local function zoom(zoomIn)
    MZ.used = true
    if CONFIG.ZOOM_INVERT then zoomIn = not zoomIn end
    hs.eventtap.keyStroke({ "cmd" }, zoomIn and "=" or "-", 0)
  end
  local function replayClick(p)
    local dn = hs.eventtap.event.newMouseEvent(T.otherMouseDown, p):setProperty(P.mouseEventButtonNumber, CONFIG.BUTTON_MIDDLE)
    local up = hs.eventtap.event.newMouseEvent(T.otherMouseUp, p):setProperty(P.mouseEventButtonNumber, CONFIG.BUTTON_MIDDLE)
    repost(dn); repost(up)
  end
  return hs.eventtap.new({ T.otherMouseDown, T.otherMouseUp, T.otherMouseDragged, T.scrollWheel }, function(e)
    if marked(e) then return false end
    local t = e:getType()
    if t == T.scrollWheel then
      if not MZ.held or not CONFIG.WHEEL_ZOOM then return false end
      local dy = e:getProperty(P.scrollWheelEventDeltaAxis1)
      if dy ~= 0 then zoom(dy < 0) end
      return true
    end
    if e:getProperty(P.mouseEventButtonNumber) ~= CONFIG.BUTTON_MIDDLE then return false end
    if t == T.otherMouseDown then
      MZ.held, MZ.acc, MZ.used, MZ.pos = true, 0, false, e:location()
      return true
    elseif t == T.otherMouseDragged then
      if CONFIG.WHEEL_ZOOM then
        MZ.acc = MZ.acc + e:getProperty(P.mouseEventDeltaY)
        -- mouseEventDeltaY < 0 when the mouse moves up: up = zoom in, down = zoom out
        while MZ.acc <= -CONFIG.ZOOM_STEP_PX do MZ.acc = MZ.acc + CONFIG.ZOOM_STEP_PX; zoom(true) end
        while MZ.acc >= CONFIG.ZOOM_STEP_PX do MZ.acc = MZ.acc - CONFIG.ZOOM_STEP_PX; zoom(false) end
      end
      return true
    end
    -- button released
    MZ.held = false
    if MZ.used then return true end
    local p = MZ.pos or e:location()
    if not CONFIG.WHEEL_DOUBLE_SCREENSHOT then replayClick(p); return true end
    if MZ.double then
      MZ.double:stop(); MZ.double = nil
      hs.timer.doAfter(0, M.screenshot)
      return true
    end
    MZ.double = hs.timer.doAfter(CONFIG.WHEEL_DOUBLE, function()
      MZ.double = nil
      replayClick(p)   -- a single wheel click stays a normal wheel click
    end)
    return true
  end)
end

---------------------------------------------------------------------------------------------- gesture 5: double right-click = black screens
local B = { active = false, since = 0, veils = nil, brightness = nil, tap = nil }
M.blackout = B

function M.blackoutOff()
  if not B.active then return end
  B.active = false
  if B.tap then B.tap:stop(); B.tap = nil end
  for _, c in ipairs(B.veils or {}) do c:delete() end
  B.veils = nil
  if B.brightness then hs.brightness.set(B.brightness) end
  hs.caffeinate.set("systemIdle", B.wasAwake or false)
end

function M.blackoutOn()
  if B.active then return end
  B.active, B.since = true, hs.timer.secondsSinceEpoch()
  B.brightness = hs.brightness.get()      -- built-in display only; external screens are covered by the veil
  B.veils = {}
  for _, sc in ipairs(hs.screen.allScreens()) do
    local c = hs.canvas.new(sc:fullFrame())
    c[1] = { type = "rectangle", action = "fill", fillColor = { black = 1, alpha = 1 } }
    c:level(hs.canvas.windowLevels.screenSaver):behavior({ "canJoinAllSpaces", "stationary" }):show()
    table.insert(B.veils, c)
  end
  if B.brightness then hs.brightness.set(0) end
  B.wasAwake = hs.caffeinate.get("systemIdle")
  hs.caffeinate.set("systemIdle", true)   -- keep the Mac (and your agents) awake while it is dark
  B.tap = hs.eventtap.new({ T.leftMouseDown, T.rightMouseDown, T.otherMouseDown, T.keyDown,
    T.leftMouseUp, T.rightMouseUp, T.otherMouseUp }, function(e)
    local t = e:getType()
    if t == T.leftMouseUp or t == T.rightMouseUp or t == T.otherMouseUp then return true end
    if hs.timer.secondsSinceEpoch() - B.since < 1.0 then return true end  -- end of the double-click itself
    hs.timer.doAfter(0, M.blackoutOff)
    return true    -- the waking click or key is swallowed
  end)
  B.tap:start()
end

local function rightDoubleTap()
  local last, leftAt, rights = 0, 0, {}
  return hs.eventtap.new({ T.rightMouseDown, T.leftMouseDown }, function(e)
    local now = hs.timer.secondsSinceEpoch()
    if e:getType() == T.leftMouseDown then leftAt = now; rights = {}; return false end
    if B.active then return false end
    -- With the chord gesture on, only look at right clicks it confirmed as single (re-posted with MARK).
    if CONFIG.DICTATE_CHORD and not marked(e) then return false end
    if now - leftAt < 0.6 then rights = {}; return false end
    if #rights == 1 and now - rights[1] < CONFIG.RIGHT_DOUBLE then
      rights = {}
      if now - last > 3 then last = now; hs.timer.doAfter(0, M.blackoutOn) end
      return true
    end
    rights = { now }
    return false
  end)
end

---------------------------------------------------------------------------------------------- probe mode
local PR = { tap = nil }
local NAMES = { [0] = "left", [1] = "right", [2] = "middle (wheel)" }

function M.probe(on)
  if on == nil then on = (PR.tap == nil) end
  if on and not PR.tap then
    for _, tap in pairs(M.taps) do tap:stop() end       -- gestures paused while probing
    PR.tap = hs.eventtap.new({ T.leftMouseDown, T.rightMouseDown, T.otherMouseDown }, function(e)
      local b = e:getProperty(P.mouseEventButtonNumber)
      local msg = "Mouse button " .. b .. (NAMES[b] and (" = " .. NAMES[b]) or "")
      print("[naughty] probe: " .. msg)
      hs.alert.closeAll(0); hs.alert.show(msg, 1.5)
      return false
    end)
    PR.tap:start()
    hs.alert.show("Probe ON: click each mouse button. Ctrl+Opt+Cmd+P to stop.", 3)
  elseif not on and PR.tap then
    PR.tap:stop(); PR.tap = nil
    for _, tap in pairs(M.taps) do tap:start() end
    hs.alert.show("Probe OFF: gestures are back", 1.5)
  end
end

---------------------------------------------------------------------------------------------- start / stop
function M.stop()
  for _, tap in pairs(M.taps) do tap:stop() end
  M.taps = {}
  if PR.tap then PR.tap:stop(); PR.tap = nil end
  M.dictationRelease()
  M.blackoutOff()
  W.stopping = true
  if W.restartTimer then W.restartTimer:stop(); W.restartTimer = nil end
  if W.task then W.task:terminate(); W.task = nil end
  if W.menu then W.menu:delete(); W.menu = nil end
  for _, h in ipairs(M.hotkeys or {}) do h:delete() end
  M.hotkeys = {}
end

function M.start()
  M.stop()
  W.stopping = false
  if CONFIG.DICTATE_CHORD then M.taps.chord = chordTap() end
  if CONFIG.SPACES_SIDE_BUTTONS then M.taps.spaces = spacesTap() end
  if CONFIG.WHEEL_ZOOM or CONFIG.WHEEL_DOUBLE_SCREENSHOT then M.taps.middle = middleTap() end
  if CONFIG.RIGHT_DOUBLE_BLACKOUT then M.taps.rightDouble = rightDoubleTap() end
  for _, tap in pairs(M.taps) do tap:start() end
  M.hotkeys = { hs.hotkey.bind(CONFIG.HOTKEY_PROBE[1], CONFIG.HOTKEY_PROBE[2], function() M.probe() end) }
  if CONFIG.WAKE_WORD then
    W.menu = hs.menubar.new()
    if W.menu then W.menu:setClickCallback(M.wakeToggle) end
    wakeShow()
    table.insert(M.hotkeys, hs.hotkey.bind(CONFIG.HOTKEY_WAKE_TOGGLE[1], CONFIG.HOTKEY_WAKE_TOGGLE[2], M.wakeToggle))
    wakeStart()
  end
  log("started")
end

-- Test hooks, callable from Terminal without the hs CLI:  open -g "hammerspoon://naughty?do=probe"
hs.urlevent.bind("naughty", function(_, params)
  local what = params["do"]
  if what == "probe" then M.probe()
  elseif what == "blackout" then M.blackoutOn()
  elseif what == "screenshot" then M.screenshot()
  elseif what == "dictation-test" then
    -- press the dictation key for 1.5 s, then Escape (Handy cancels), so you can watch Handy react
    M.dictationPress()
    hs.timer.doAfter(1.5, function()
      hs.eventtap.keyStroke({}, "escape", 0)
      hs.timer.doAfter(0.3, M.dictationRelease)
    end)
  elseif what == "stop" then M.stop()
  elseif what == "start" then M.start()
  end
end)

M.start()
return M
