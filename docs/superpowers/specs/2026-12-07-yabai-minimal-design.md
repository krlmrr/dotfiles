# yabai, from scratch — design

## Why

Karl is going back to yabai on the Mac, but not to the old setup: the 716-line
yabairc, skhd and sketchybar removed in `fd87985`. Start small and grow only
when something actually misbehaves. A UI around yabai comes later, as its own
project, once he has lived with this for a few days.

## Goals

- Tiling (bsp) with padding and gaps.
- Messaging and call apps float from day one: Slack, Discord, Messages,
  Telegram, FaceTime, zoom.us. Mail stays tiled.
- Settings windows float, since they're temporary: any window titled
  `Settings`/`Preferences` or ending in ` Settings`/` Preferences`, plus the
  System Settings app. Apps that title settings after the open pane (Yab) get
  a rule only when one actually tiles.
- Move a window to desktop N, and follow it there.
- Keep the config tiny, so a future UI can own the rules.

## Non-goals and anti-goals

- No skhd, sketchybar, animations or scripting addition. SIP stays on.
- Nothing copied from the old yabairc. A rule is added only after a real
  window misbehaves.
- The UI is not part of this.

## Approaches

The yabai side had one sensible shape, and Karl approved it as proposed:
yabai alone with SIP on and hotkeys in the Hammerspoon config that already
exists. skhd was dropped because Hammerspoon already owns the chords (one
daemon fewer). Disabling SIP for the scripting addition was dropped because
yabai 7.1.25 moves windows between spaces with SIP on again, and `space --focus`
has worked with SIP on since 7.1.19.

## Design

- **Install.** Add `koekeishiya/formulae/yabai` to the Brewfile and run it with
  `yabai --start-service`. Needs ≥ 7.1.25.
- **Stow package `yabai/`:**
  - `.config/yabai/yabairc`: bsp layout, padding and gaps, then sources
    `rules`. About ten lines.
  - `.config/yabai/rules`: one `yabai -m rule --add app=… manage=off` line per
    float app (the six above). The future UI will write this file.
- **Hotkeys, in `hammerspoon/.hammerspoon/init.lua`:**
  - `cmd+1…9`: switch desktop, unchanged.
  - `alt+hjkl` / arrows: focus, now via `yabai -m window --focus`.
  - `alt+shift+hjkl`: swap the window in that direction.
  - `alt+shift+space`: toggle float.
  - `cmd+shift+1…9`: send the window to desktop N and follow it.
- **Following the window (the hack).** yabai can't move a window and follow
  it in one step with SIP on. Run `yabai -m window --space N`, switch to
  desktop N (the same ctrl+N post that `cmd+N` uses, or
  `yabai -m space --focus N`), then refocus the moved window by id. The
  builder picks whichever proves reliable, and works around the black-desktop
  issue that rapid `space --focus` calls cause with SIP on.

## Left to the builder

- Padding and gap values (start around 8px).
- Re-adding desktops in Mission Control if any are missing, since they were
  deleted for OmniWM. Check, then ask Karl.
- Watch Herdr: tiling its window may bring back the traffic lights its
  `traffic_lights` setting hides. Add a rule for it only if that happens.
