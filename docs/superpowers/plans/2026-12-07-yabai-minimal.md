# yabai, from scratch — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bring yabai back on the Mac as a tiny bsp tiler (SIP on), with six float rules and hotkeys in Hammerspoon.

**Architecture:** A new `yabai` stow package holds a ~10-line `yabairc` that sources a separate `rules` file. Hotkeys go in the existing `hammerspoon/.hammerspoon/init.lua`, which shells out to `yabai -m`. No skhd.

**Tech Stack:** yabai ≥ 7.1.25, Hammerspoon (Lua), GNU Stow via `dot install`, Homebrew Brewfile.

**Spec:** `docs/superpowers/specs/2026-12-07-yabai-minimal-design.md`

## Global Constraints

- SIP stays on. No `--load-sa`, no scripting addition, no `sudo yabai`.
- yabai version ≥ 7.1.25 (window-to-space with SIP on).
- No skhd, no sketchybar, no animations. Nothing copied from the old yabairc (`git show fd87985^:yabai/.yabairc` is reference only).
- Float rules: exactly Slack, Discord, Messages, Telegram, FaceTime, zoom.us, Finder. Mail stays tiled.
- Settings windows float (added by Karl mid-build): `title="(Settings|Preferences)" app!="^(Yab|Zen)$"` (contains-match, case-sensitive, browsers excluded) and `app="^System Settings$"`, both `manage=off`, in `rules`.
- Dotfiles: commit straight to `main`. Karl has unrelated uncommitted work in `herdr-app/…`, `homebrew/…/Brewfile` (a `bacon` line), `nvim/…` and `zsh/.zshrc`. **Never stage or commit his hunks.** For the Brewfile, stage only the yabai lines (build a patch and `git apply --cached`); if that can't be done cleanly, leave the Brewfile uncommitted and say so.
- Test the Hammerspoon config with `hs -c 'hs.reload()'` and read errors from `hs -c 'hs.console.getConsole()'`. The config auto-reloads on save.
- yabai binary path: resolve once with `/opt/homebrew/bin/yabai`. Hammerspoon's `hs.execute` does not inherit the shell PATH.

## Review Focus

- **No yabai running** (service stopped, crashed): Hammerspoon hotkeys must fail quietly, not throw a Lua error or freeze. Task 2 verifies that with the service stopped.
- **No focused window / empty desktop**: `alt+hjkl`, swap, float and move must do nothing quietly. Task 2 and Task 3 check that on an empty desktop.
- **Desktop N doesn't exist** (only 3 desktops, press `cmd+shift+7`): the window must stay where it is, with no switch and no error. Task 3 checks that.
- **App name mismatch**: yabai's app name for Zoom is `zoom.us`, and Messages/FaceTime are system apps. Task 1 verifies each rule matches a live window's `.app`.
- **Herdr traffic lights**: tiling Herdr may undo its hidden traffic lights. Task 1 opens Herdr and records what happens. Add no rule unless Karl says so.

---

### Task 1: yabai package, install, float rules

**Files:**
- Create: `yabai/.config/yabai/yabairc` (executable)
- Create: `yabai/.config/yabai/rules` (executable)
- Modify: `hosts/16-MacBook-Pro.packages`: add the `yabai` line
- Modify: `homebrew/.config/homebrew/Brewfile`: add `tap "koekeishiya/formulae"` (sorted among taps) and `brew "koekeishiya/formulae/yabai"` (sorted among brews)

**Interfaces:**
- Produces: `~/.config/yabai/rules`, one `yabai -m rule --add app="^<Name>$" manage=off` per line; the future UI writes this file. A running yabai service that Task 2 and Task 3 call.

- [ ] **Step 1: Check the precondition**

Run: `yabai --version 2>&1; brew info koekeishiya/formulae/yabai 2>&1 | head -3`
Expected: not installed, and the formula shows a version ≥ 7.1.25. If the formula is older than 7.1.25, stop and tell Karl.

- [ ] **Step 2: Write `yabairc`**

Contents: `layout bsp`; `top_padding`, `bottom_padding`, `left_padding`, `right_padding` and `window_gap` at 8; `window_placement second_child`; then `source "$HOME/.config/yabai/rules"`. Then `yabai -m rule --apply`, so the rules also catch windows that are already open. Add a one-line comment for each non-obvious setting.

- [ ] **Step 3: Write `rules`**

Six `manage=off` rules: `Slack`, `Discord`, `Messages`, `Telegram`, `FaceTime`, `zoom.us` (escape the dot: `^zoom\.us$`). Put one header comment at the top: "Apps that float. One per line; a UI may rewrite this file."

- [ ] **Step 4: Add to the host list and Brewfile, install, stow, start**

Run: `brew install koekeishiya/formulae/yabai && dot install && yabai --start-service`
Expected: `ls -l ~/.config/yabai/yabairc` is a symlink into `~/dotfiles/yabai/`. If macOS asks for Accessibility permission for yabai, stop and ask Karl to grant it, then `yabai --restart-service`.

- [ ] **Step 5: Verify**

Run: `yabai -m config layout; yabai -m config window_gap`
Expected: `bsp` and `8`.

Open Slack, Discord, Messages, Telegram, FaceTime and Zoom (any that launch). Then run:
`yabai -m query --windows | jq -r '.[] | select(.app|test("Slack|Discord|Messages|Telegram|FaceTime|zoom")) | "\(.app) \(."is-floating")"'`
Expected: every line ends in `true`. Open Mail: its window shows `is-floating` `false`. Open Herdr and note whether its traffic lights reappear; report that to Karl and add no rule.

- [ ] **Step 6: Commit**

```bash
git add yabai hosts/16-MacBook-Pro.packages
# Brewfile: stage only the two yabai lines (see Global Constraints)
git commit -m "feat(yabai): start from scratch: bsp, padding, float messaging apps"
git push
```

---

### Task 2: Hammerspoon hotkeys: focus, swap, float

**Files:**
- Modify: `hammerspoon/.hammerspoon/init.lua`: replace the body of `focusToward` and add the swap/float bindings next to the `FOCUS_KEYS` block

**Interfaces:**
- Consumes: the yabai service from Task 1, at `/opt/homebrew/bin/yabai`
- Produces: `local function yabai(args)` in `init.lua`. It runs `/opt/homebrew/bin/yabai -m <args>` with `hs.task` (async, so a hung yabai never blocks the hotkey), ignores failures, and is used by Task 3. It takes an optional `onDone(exitCode, stdout)` callback.

- [ ] **Step 1: Add `yabai(args, onDone)` and rewire focus**

`FOCUS_KEYS` maps to yabai directions: `h/left → west`, `j/down → south`, `k/up → north`, `l/right → east`. `alt+<key>` calls `yabai("window --focus <dir>")`. Remove the `hs.window` `focusWindow*` code it replaces.

- [ ] **Step 2: Add swap and float**

`alt+shift+<key>` → `yabai("window --swap <dir>")`, over the same eight keys. `alt+shift+space` → `yabai("window --toggle float")`. Hold every binding in a file-scope local table, as the existing code does.

- [ ] **Step 3: Reload and check for errors**

Run: `hs -c 'hs.reload()'; sleep 1; hs -c 'hs.console.getConsole()' | tail -20`
Expected: no Lua errors.

- [ ] **Step 4: Verify behaviour**

With two tiled windows on one desktop, focus the left one and run `yabai -m query --windows --window | jq .id`. Press `alt+l` and run the query again: the id changes. Press `alt+shift+h`: the two windows swap places (`.frame.x` values trade). Press `alt+shift+space`: `is-floating` flips. On an empty desktop, press all three: nothing happens and the console shows no error. Run `yabai --stop-service`, press `alt+l`: no error and no hang. Then run `yabai --start-service`.

- [ ] **Step 5: Commit**

```bash
git add hammerspoon/.hammerspoon/init.lua
git commit -m "feat(hammerspoon): yabai focus, swap and float on alt chords"
git push
```

---

### Task 3: Move a window to desktop N and follow it

> **Dropped (2026-12-07).** `window --space` is a silent no-op on macOS 27.3 / yabai 7.1.25; Karl declined the titlebar-drag hack. Not built.

**Files:**
- Modify: `hammerspoon/.hammerspoon/init.lua`: add `cmd+shift+1…9` next to the existing `cmd+1…9` loop

**Interfaces:**
- Consumes: `yabai(args, onDone)` from Task 2. `post(kc)` and `KEYCODE` already exist in `init.lua`: `post(KEYCODE[n])` switches to desktop n.

- [ ] **Step 1: Implement `moveAndFollow(n)`**

The sequence: read the focused window id (`window --focus` query, or `hs.window.focusedWindow():id()`, since yabai and Hammerspoon share CGWindowIDs). Run `yabai("window <id> --space <n>")`. Only if that exits 0: call `post(KEYCODE[n])`, then after a short `hs.timer.doAfter` (start at 0.3s) run `yabai("window --focus <id>")`. Use the ctrl+N post, not `yabai -m space --focus`, because rapid `space --focus` calls with SIP on can black out the desktop (yabai #2823). If the post proves unreliable in Step 3, switch to `space --focus` and note why in a comment.

- [ ] **Step 2: Bind `cmd+shift+1…9` to `moveAndFollow(i)`**

Hold the bindings in a file-scope table, like `desktopKeys`.

- [ ] **Step 3: Verify**

First check that desktops 1–3 exist: `yabai -m query --spaces | jq length` should be at least 3. If it shows fewer, stop and ask Karl to add desktops in Mission Control. Focus a tiled window on desktop 1 and press `cmd+shift+2`. You should land on desktop 2 with that window focused: `yabai -m query --windows --window | jq '.space, .id'` shows `2` and the same id. Do it again from desktop 2 to desktop 1. Then press `cmd+shift+9` with fewer than 9 desktops: the window stays put, no desktop switch, no console error. Do it again on an empty desktop: nothing happens.

- [ ] **Step 4: Commit**

```bash
git add hammerspoon/.hammerspoon/init.lua
git commit -m "feat(hammerspoon): cmd+shift+N sends the window to desktop N and follows it"
git push
```
