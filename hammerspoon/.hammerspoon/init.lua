hs.allowAppleScript(true)

-- Runs headless: no dock icon, no menu bar icon. Without this, any activation
-- of the app raises the console, since Hammerspoon assumes a dock click meant
-- to show something. Open it deliberately with: hs -c 'hs.openConsole()'
hs.openConsoleOnDockClick(false)

-- ── Remote control / inspection ─────────────────────────────────────────────
-- Loads the message port the `hs` CLI talks to, so this config can be reloaded
-- and inspected from a terminal (`hs -c 'hs.reload()'`, `hs -c '...'`) instead
-- of only from the menu bar. Useful precisely when Hammerspoon is misbehaving.
pcall(function()
  require("hs.ipc")
end)

local KEYCODE = { [1] = 18, [2] = 19, [3] = 20, [4] = 21, [5] = 23, [6] = 22, [7] = 26, [8] = 28, [9] = 25 }

local function post(kc)
  local down = hs.eventtap.event.newKeyEvent(kc, true)
  down:setFlags({ ctrl = true })
  down:post()
  local up = hs.eventtap.event.newKeyEvent(kc, false)
  up:setFlags({ ctrl = true })
  up:post()
end

local desktopKeys = {}
for i = 1, 9 do
  table.insert(
    desktopKeys,
    hs.hotkey.bind({ "cmd" }, tostring(i), function()
      post(KEYCODE[i])
    end)
  )
end

-- ── yabai ───────────────────────────────────────────────────────────────────
-- Runs `yabai -m <args>` through hs.task so a hung or stopped yabai never
-- blocks a hotkey. Failures are quiet on purpose (empty desktop, no window in
-- that direction, service stopped): the key does nothing, unless the caller
-- handles it in onDone, as the focus keys do. Absolute path
-- because Hammerspoon does not inherit the shell PATH.
--
-- Args are split on whitespace, so quoted arguments are not supported.
--
-- onDone(exitCode, stdout) is optional, for callers that need to chain on it.
-- Tasks are held in a table until they exit, since an unreferenced hs.task can
-- be garbage-collected before its callback fires.
local YABAI = "/opt/homebrew/bin/yabai"
local yabaiTasks = {}

local function yabai(args, onDone)
  local task
  local cmd = { "-m" }
  for word in args:gmatch("%S+") do
    table.insert(cmd, word)
  end
  task = hs.task.new(YABAI, function(exitCode, stdout)
    yabaiTasks[task] = nil
    if onDone then
      onDone(exitCode, stdout)
    end
  end, cmd)
  if task and task:start() then
    yabaiTasks[task] = true
  end
end

local FOCUS_KEYS = {
  h = "west",
  j = "south",
  k = "north",
  l = "east",
  left = "west",
  down = "south",
  up = "north",
  right = "east",
}

-- alt+<key> focuses, alt+shift+<key> swaps with the neighbour that way. If yabai
-- can't focus (focused window is floating, or yabai is stopped) it exits
-- non-zero, so fall back to Hammerspoon's own directional focus. Swap skips the
-- arrow keys: alt+shift+left/right is macOS select-by-word.
local focusKeys = {}
local swapKeys = {}
for key, direction in pairs(FOCUS_KEYS) do
  local hsDirection = direction:sub(1, 1):upper() .. direction:sub(2)
  table.insert(
    focusKeys,
    hs.hotkey.bind({ "alt" }, key, function()
      yabai("window --focus " .. direction, function(exitCode)
        if exitCode ~= 0 then
          local win = hs.window.focusedWindow()
          if win then
            win["focusWindow" .. hsDirection](win, nil, nil, true)
          end
        end
      end)
    end)
  )
  if #key == 1 then
    table.insert(
      swapKeys,
      hs.hotkey.bind({ "alt", "shift" }, key, function()
        yabai("window --swap " .. direction)
      end)
    )
  end
end

local floatKey = hs.hotkey.bind({ "alt", "shift" }, "space", function()
  yabai("window --toggle float")
end)

local GHOSTTY = "com.mitchellh.ghostty"

local ghosttyLinkClick = hs.eventtap.new(
  { hs.eventtap.event.types.leftMouseDown, hs.eventtap.event.types.leftMouseUp },
  function(event)
    local flags = event:getFlags()
    if not flags.ctrl or flags.cmd then
      return false
    end
    local app = hs.application.frontmostApplication()
    if not app or app:bundleID() ~= GHOSTTY then
      return false
    end
    event:setFlags({ cmd = true, shift = flags.shift, alt = flags.alt })
    return false
  end
)
ghosttyLinkClick:start()

local RESTART_DOCK_WHEN_DISPLAY_ADDED = true
local displayWatcher

if RESTART_DOCK_WHEN_DISPLAY_ADDED then
  local SECONDS_FOR_SPACES_TO_SETTLE = 2
  local knownScreenCount = #hs.screen.allScreens()
  local pendingDockRestart

  local function restartDockToRevivedDesktopShortcuts()
    hs.execute("/usr/bin/killall Dock")
  end

  local function restartDockWhenDisplayAdded()
    local screenCount = #hs.screen.allScreens()
    local displayWasAdded = screenCount > knownScreenCount
    knownScreenCount = screenCount
    if not displayWasAdded then
      return
    end
    if pendingDockRestart then
      pendingDockRestart:stop()
    end
    pendingDockRestart = hs.timer.doAfter(SECONDS_FOR_SPACES_TO_SETTLE, restartDockToRevivedDesktopShortcuts)
  end

  displayWatcher = hs.screen.watcher.new(restartDockWhenDisplayAdded):start()
end

-- ── Auto-reload this config when it changes ─────────────────────────────────
-- Saves a trip to the menu bar on every edit. Only reacts to .lua files, since
-- the watcher fires for anything in the directory.
--
-- Watches the resolved directory, not ~/.hammerspoon/: init.lua there is a stow
-- symlink into the dotfiles repo, so edits to the real file never fire a watcher
-- on the link's directory.
--
-- Kept in a global on purpose: a pathwatcher that isn't referenced gets
-- garbage-collected and silently stops working. A file-scope local doesn't
-- help, since the chunk's locals are collectable once it finishes running.
local realConfig = hs.fs.pathToAbsolute(os.getenv("HOME") .. "/.hammerspoon/init.lua")
local configDir = realConfig and realConfig:match("^(.*)/[^/]+$") or (os.getenv("HOME") .. "/.hammerspoon")
configWatcher = hs.pathwatcher
  .new(configDir .. "/", function(files)
    for _, f in ipairs(files) do
      if f:sub(-4) == ".lua" then
        hs.reload()
        return
      end
    end
  end)
  :start()
