-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.envs")
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })

-- Float lazydocker (Super+Shift+D) centred at Omarchy's 875x600 floating size.
o.window("^org\\.omarchy\\.omarchy-launch-docker-tui$", { tag = "+floating-window" })

-- Matrix screensaver (linuxbin/.local/bin/omarchy-launch-screensaver).
o.window("^org\\.omarchy\\.screensaver$", { float = true, fullscreen = true, no_anim = true })

-- Launcher keys live in hypr/launcher-keys.lua.
require("hypr.launcher-keys")

-- No titlebars. Omarchy's titlebar plugin gives every floating window one
-- (Slack and Discord float above), and has no setting to turn them off.
-- Super + drag still moves a floating window.
if hl.plugin and hl.plugin.hyprbars then
  hl.window_rule({ match = { class = ".*" }, ["hyprbars:no_bar"] = true })
end
