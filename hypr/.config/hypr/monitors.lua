-- Scale, resolution and arrangement are set from the monitor panel in the top
-- bar, as are refresh rate and rotation, and saved for each monitor in
-- ~/.local/state/omarchy/monitors/settings. This file is for what the panel
-- doesn't cover, and it loads after Omarchy's defaults. A choice made in the
-- panel still wins for that monitor, unless the panel's choices are switched
-- off below.
--
-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Ignore the monitor panel's saved choices, so this file alone sets every
-- monitor, such as to keep the same setup in your dotfiles across machines.
-- The panel's changes then last only until Hyprland reloads. With the panel
-- off, match a monitor by its description rather than the port it's in:
-- hl.monitor({ output = "desc:Dell Inc. DELL U2723QE", mode = "preferred", position = "auto", scale = 1.5 })
-- omarchy_monitor_panel_settings = false

-- Scale every monitor without a choice of its own (Omarchy picks "auto").
-- hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6 })

-- GTK and XWayland scale, a whole number (Omarchy sets 2 until a scale is
-- chosen in the panel, then follows the lowest monitor scale).
-- hl.env("GDK_SCALE", "1")

-- Keep a monitor off, such as the phantom output an Apple 6K XDR can show.
-- hl.monitor({ output = "DP-3", disabled = true })

-- Run a mode the panel doesn't offer: a resolution below 1080p or of another
-- shape, a fast rate at a resolution other than the current one, or a scale
-- outside its presets.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "auto", scale = 1.5 })

-- 10-bit color.
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, bitdepth = 10 })

-- Variable refresh rate (0 = off, 1 = always, 2 = fullscreen only, 3 = fullscreen games/video).
-- hl.config({ misc = { vrr = 2 } })

-- Kept from your earlier monitors.lua, which is saved as monitors.lua.bak.1796648095.
local omarchy_gdk_scale = 1
local omarchy_monitor_scale = 1

hl.env("GDK_SCALE", tostring(omarchy_gdk_scale))
hl.monitor({
  output = "desc:Ancor Communications Inc ASUS PB278",
  mode = "preferred",
  position = "0x0",
  scale = omarchy_monitor_scale,
})
hl.monitor({
  output = "desc:ASUSTek COMPUTER INC VG27AQL1A",
  mode = "2560x1440@144.01Hz",
  position = "0x1440",
  scale = omarchy_monitor_scale,
})

for _, hdmi in ipairs({ "HDMI-A-1", "HDMI-A-2" }) do
  hl.monitor({
    output = hdmi,
    mode = "preferred",
    position = "auto",
    scale = 1,
    mirror = "desc:ASUSTek COMPUTER INC VG27AQL1A",
  })
end

hl.monitor({ output = "Virtual-1", mode = "2560x1440@60", position = "auto", scale = 1 })

local function is_on_a_monitor(window)
  local center_x = window.at.x + window.size.x / 2
  local center_y = window.at.y + window.size.y / 2
  for _, monitor in ipairs(hl.get_monitors()) do
    local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
    if (monitor.transform or 0) % 2 == 1 then
      width, height = height, width
    end
    if center_x >= monitor.x and center_x < monitor.x + width and center_y >= monitor.y and center_y < monitor.y + height then
      return true
    end
  end
  return false
end

local function center_stranded_floating_windows()
  for _, window in ipairs(hl.get_windows()) do
    if window.floating and window.mapped and not is_on_a_monitor(window) then
      hl.dispatch(hl.dsp.window.center({ window = "address:" .. window.address }))
    end
  end
end

-- The VG27AQL1A drops off DisplayPort in deep sleep, and Hyprland re-adds it with its floating windows off every screen.
hl.on("monitor.added", function()
  hl.timer(center_stranded_floating_windows, { type = "oneshot", timeout = 1000 })
end)
