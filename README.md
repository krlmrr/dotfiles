# dotfiles

Cross-platform dotfiles managed with [GNU Stow](https://www.gnu.org/software/stow/).
One repo, three machines: a MacBook Pro, a personal PC, and a TrueNAS box.

## Quick start

```bash
git clone https://github.com/krlmrr/dotfiles.git ~/dotfiles
cd ~/dotfiles && ./bin/.local/bin/dot install
```

`dot install` is the whole install. On a fresh Mac, install the Brewfile first
(see Prerequisites), then run it.

### After `dot install` on a new Omarchy machine

A few things live outside the repo:

1. **omacast launcher.** `shell.json` enables `typecraft.omacast` and
   `hypr/launcher-keys.lua` binds Super+Space to it, but the plugin is a git
   clone, not a stow package. `dot install` adds it (`omarchy plugin add`) and
   runs `omacast install` when it is missing; it needs the Omarchy shell
   running, so run `dot install` from the desktop, not over SSH. Check it with
   `omacast doctor`.

   Never run `omacast setup hyprland`: the binding already lives in
   `launcher-keys.lua`, and setup would add a second one on Alt+Space.
   `omacast doctor` reports "no hotkey yet" for the same reason; ignore it.
   Update it later from the Omarchy menu: Update → Plugins.

2. **Tuple.** The Linux client is a single binary, not a package. `dot install`
   runs `tuple-update` (from `linuxbin`) when `~/.local/bin/tuple` is missing;
   it fetches the latest release, checks its sha256, and installs it. `dot
   update` keeps it current (see Updating); restart a running daemon afterwards
   with `tuple stop && tuple start`. Sign in once
   per machine with `tuple login`. `hypr/autostart.lua` starts the daemon and
   the `karlm.tuple` bar widget drives calls.

3. **Herdr desktop app layout.** The `herdr-app` package brings the `personal`
   layout, but Herdr only shows it once selected:

   ```bash
   herdr-app do layout.switch '{"name":"personal"}'
   ```

   The layout uses the `omarchy` theme, which an Omarchy hook writes on Linux.
   On macOS `dot install` links it to the package's One Dark theme instead, a copy
   of what Omarchy's one-dark theme generates.

4. **owe wallpaper daemon.** Its installer writes
   `~/.config/omarchy/hooks/theme-set.d/10-owe-sync`, so reinstall owe rather
   than copying the hook.

## Updating

```bash
dot update
```

One command updates everything: it pulls this repo and relinks, then:

- **Linux** runs `omarchy update` (system and AUR packages, mise, migrations).
  Its `post-update` hook (`omarchy/.config/omarchy/hooks/post-update.d/dotfiles.hook`)
  runs `dot update --extras`, so the Omarchy menu's Update does the extras too.
- **macOS** runs `brew update && brew upgrade`, `mise up`, then the extras.

The extras are the updates no package manager owns: Rust toolchains (`rustup`),
Tuple, Omarchy plugins (omacast), herdr plugins, and the PHP, Node.js and
services (PostgreSQL, MySQL, ...) that Flock downloads. Docker Compose
projects with a container on the machine (the ones under `/opt`) pull new images
and restart only the containers that changed; old images are pruned. Flock itself is the AUR
package `flockphp-bin`, so the system update covers it. `dot update --extras` runs
only those. A failed step is reported at the end without stopping the rest.

## Prerequisites

The dotfiles are inert without the tools they set up. Install these first.

### macOS

Everything comes from [Homebrew](https://brew.sh). The manifest lives in the
`homebrew` package at `homebrew/.config/homebrew/Brewfile` —
60 formulae, 41 casks, 8 taps, including `stow` itself.

```bash
brew bundle --file=~/dotfiles/homebrew/.config/homebrew/Brewfile
```

At minimum, `dot install` itself needs:

```bash
brew install stow git zsh neovim
```

(all four are also in the Brewfile, so a `brew bundle` run covers this too).

Once the `homebrew` package is stowed, `~/.config/homebrew/Brewfile` is the
path `brew bundle --global` resolves to, so `brew bundle`, `brew bundle check`
and `brew bundle dump --global --force` all work from any directory with no
`--file`. The package also carries `trust.json`, Homebrew's record of which
non-official taps you have approved — without it a new machine refuses every
tapped formula with an `attempted to use a Downloadable without a URL!` error.

### Linux

Verified on Omarchy (Arch + Hyprland), host `omarchy`. All of these are in the
official Arch repos:

```bash
sudo pacman -S --needed stow git zsh neovim ghostty btop \
                        lazygit yazi fzf python superfile syncthing
```

Three things are not pacman packages and install themselves:

- `herdr` — install separately; `hosts/omarchy.packages` stows its config either way.
- oh-my-zsh, into `~/.oh-my-zsh`.
- `zsh-autosuggestions` and `zsh-syntax-highlighting`, into `~/.oh-my-zsh/custom/plugins`.

Hyprland, the bar and the theme machinery come from Omarchy itself. The `hypr`,
`omarchy` and `linuxbin` packages configure those and assume an
Omarchy install, so they appear only in `hosts/omarchy.packages`.

### TrueNAS

Minimal set only:

```
git stow zsh neovim
```

Note that TrueNAS treats its OS dataset as disposable and a home directory on it
will not survive an upgrade. Put the repo and its target home on a real dataset,
or run all of this inside a jail or container rather than on the host.

## How it works

> Why Stow, if you're re-reading this in a year: the directory structure *is*
> the config. No install script to maintain, no copy step, no sync step — the
> file in `$HOME` and the file in the repo are the same file on disk.
> [TypeCraft's walkthrough](https://www.youtube.com/watch?v=NoFiYOqnC4o) is the
> short version of the idea.

A **package** is a top-level directory whose contents mirror their path under
`$HOME`. `git/.gitconfig` becomes `~/.gitconfig`. `zsh/.zshrc` becomes
`~/.zshrc`.

```bash
stow git          # link the git package into $HOME
stow -R git       # restow: remove and re-add, picks up new files
stow -D git       # unlink
stow -n -v git    # dry run, showing what would happen
```

Every package targets `$HOME` except `vscode`, which is macOS-only and targets
`~/Library/Application Support`. `dot install` handles that separately.

Before stowing, `dot install` walks every package's own directory tree and
pre-creates the matching directories under the target (`create_target_dirs`).
Without this, stow would link a missing target directory as a single symlink
back to the package directory instead of descending into it — which means
anything an app later writes under that path (Hammerspoon's `Spoons/`, herdr's
sockets and logs, Claude's `projects/`/`todos/`) would land inside the git
repo instead of in a real directory. The directory
set is derived from each package's contents at install time, not from a
hardcoded list, so it can't go stale when a package gains a new subdirectory.

**Editing a linked file edits tracked source directly.** There is no copy step
and no sync step — `~/.gitconfig` and `git/.gitconfig` are the same file on
disk. Changes show up in `git status` immediately and stay uncommitted until
you commit them.

## Which packages does a machine get?

`hosts/<hostname>.packages`, one package name per line. That file is the only
place machine-specific knowledge lives. This repo currently ships
`hosts/16-MacBook-Pro.packages`, `hosts/omarchy.packages`,
`hosts/default-linux.packages`, and `hosts/default-minimal.packages`. A machine with no file of its own falls back
to one of the two defaults depending on `uname`: Linux gets
`default-linux.packages`, anything else (including a Mac with no host file of
its own) gets `default-minimal.packages`.

**A second Omarchy machine needs its own host file.** Only a machine whose
hostname is exactly `omarchy` gets `hypr`, `omarchy`, `linuxbin`, `wallpapers`,
`voxtype` and the rest of `hosts/omarchy.packages`. Any other hostname falls
back to `default-linux.packages`, which has none of them — the install
succeeds, and Hyprland quietly runs on Omarchy's stock config. Check
`hostname -s` on the new machine *before* `dot install`, then copy the list:

```bash
cp hosts/omarchy.packages "hosts/$(hostname -s).packages"
```

Trim anything machine-specific from the copy. `hypr/.config/hypr/monitors.lua`
needs a look too, since every host that stows `hypr` shares it: it positions
this desk's two ASUS displays by name, pins workspaces 1 and 2 to them, and
mirrors any HDMI output to the VG27AQL1A. On other monitors the named rules
just don't match, but an HDMI display would try to mirror a screen that isn't
there.

## Machine-local files

These are generated per machine and must never be committed, so they are not a
stow package at all — `dot install` writes them straight to their real paths and
nothing links back into this repo:

| Path | What |
|------|------|
| `~/.config/git/identity` | `[user]` name/email, included by `.gitconfig` |

`~/.zshrc` is stowed from `zsh/.zshrc` like any other file. Tools append to
that path — Herd rewrites `HERD_PHP_*_INI_SCAN_DIR` on every PHP version
change — so expect it to go dirty after a PHP switch, and commit or discard
as you like. The Herd block in it is guarded and derives its paths from
`$HOME`, so it is inert on a machine without Herd.

## Todo list

`~/todo/todo.txt` (tuxedo's `TODO_FILE`) is one list on every machine, kept in
step by Syncthing rather than git. The pairing is machine state, not dotfiles:
on a new machine, start Syncthing (`brew services start syncthing`, or
`systemctl --user enable --now syncthing` on Arch), then add the other machines
and share the `todo` folder (`~/todo`) with `syncthing cli config`, or in its
web UI at http://127.0.0.1:8384.

## Neovim

Two packages target the same path, `~/.config/nvim` — the path Neovim reads by
default, so no `$NVIM_APPNAME` is involved. Exactly one is ever stowed, chosen
by the host's package list:

| Package | Host | What it is |
|---------|------|------------|
| `nvim`    | macOS | the hand-rolled config, `lua/custom/plugins`, blade/PHP tooling |
| `lazyvim` | `omarchy` | LazyVim underneath, with the Omarchy theme hot-reload plugin |

Listing both on one machine is a stow conflict, which is the intended
safeguard rather than a problem to work around.

## Ghostty

Two packages, one per platform, both providing
`~/.config/ghostty/config.ghostty` — Ghostty renamed `config` to
`config.ghostty` in 1.2.3. They target the same path, so exactly one is in
any host list: `ghostty` on Linux, `ghostty-mac` here. The Mac copy is the
smaller of the two; the Linux one additionally carries the omarchy theme
include, the keybinds and `font-size = 10` against the Mac's 18.

The shared parts are duplicated between them and kept in step by hand.
That is the price of not having an override file. It leans on
three Ghostty behaviours rather than splitting per OS:

- `super` is an alias for `cmd`, so one keybind line works on both.
- `macos-*` keys are accepted and ignored on Linux, and `gtk-*`,
  `async-backend` and `window-theme = ghostty` are likewise inert on macOS,
  so the platform keys all live in the one file.
- `config-file` entries prefixed with `?` are skipped when the file is absent,
  and load *after* the config that names them, so they override it.

One include layers on top, optional:

| Include | Provided by | Holds |
|---------|-------------|-------|
| `~/.local/state/omarchy/current/theme/ghostty.conf` | Omarchy, regenerated per theme | colours |


The font is JetBrainsMono Nerd Font, which has the Nerd Font icons built
in, so tools like Neo-tree line their icons up with the text.

## The `bin` package

`bin/.local/bin/dot` is the `dot` CLI (`dot status`, `dot pull`, `dot push`) —
stowed like any other package, so it lands on `$PATH` at `~/.local/bin/dot`
once `~/.local/bin` is on it.

## Adding a package

The directory structure *is* the configuration — there is no script to edit.

```bash
cd ~/dotfiles
mkdir -p foo/.config/foo
mv ~/.config/foo/config.toml foo/.config/foo/   # move the real file in
stow foo                                        # link it back
echo foo >> hosts/$(hostname -s).packages       # so dot install picks it up on every machine
```

The `hosts` line is the one that gets forgotten. Without it the package works
here but a fresh clone will not stow it.

One habit worth keeping:

- **`stow -n -v foo` before `stow foo`** when unsure. It prints exactly what
  would happen without touching anything.

Links are per-file, not per-directory. Editing a linked file is live — it is
the same file on disk. But *adding* a new file to a package needs `stow -R foo`
(or `dot install`) before it appears in `$HOME`.

**Link a new file the moment you add it.** Nothing warns you when you forget:
the file sits in the repo, commits and pushes fine, and simply does not exist
in `$HOME`. Whatever loads it fails instead. Neovim is the usual victim —
`nvim/.config/nvim/lua/config/function-spacing.lua` went unlinked for weeks,
and every save threw `module 'config.function-spacing' not found` because
`autocmds.lua` (linked) requires it on `BufWritePre`.

To find files that were never linked, dry-run the package and look for `LINK:`
lines. Anything listed is in the repo but missing from `$HOME`:

```bash
stow -n -v -t ~ nvim
```

Then link just that package with `stow -t ~ nvim`. A plain `stow` (no `-R`)
only adds the missing links and leaves existing ones alone, which matters for
`hypr`: a restow removes and re-adds every link, and Hyprland can auto-reload
in the gap with files missing, resetting the monitors.

## Fonts, wallpapers and themes

FiraCode and FiraMono come from Homebrew casks rather than being vendored here,
so they stay updated and do not put ~96MB of binaries in git.

`wallpapers` is an ordinary stow package — `wallpapers/Pictures/Wallpapers/`
links per file into `~/Pictures/Wallpapers/`.

`assets/omarchy-themes/` is the exception. It is not a package; `dot install`
links the whole directory:

```
~/.config/omarchy/themes  -> ~/dotfiles/assets/omarchy-themes   (Linux only)
```

Stow is wrong for it because it descends and links each file individually.
`omarchy theme set` stages a theme with `cp -r`, which copies a per-file symlink
verbatim — a stow-relative target correct in `~/.config/omarchy/themes/<t>/`
resolves one level wrong once copied into `current/next-theme/`, so
`colors.toml` reads as missing and `omarchy-theme-set-templates` silently emits
nothing while exiting 0, losing `btop.theme`, `ghostty.conf`, `hyprland.lua` and
16 others. Linking the directory keeps the files inside real, so `cp -r` copies
content. A theme added later by `omarchy theme install` also lands in the repo
rather than outside it.

## Keyboards

**Built-in MacBook keyboard: kanata.** `kanata/.config/kanata/kanata.kbd` gives
the built-in keyboard the same home-row mods as the Lily58 (S/L Alt, D/K Ctrl,
F/J Shift, Caps Lock tap Esc / hold Ctrl). `macos-dev-names-include` limits it
to `Apple Internal Keyboard / Trackpad`, so the Lily58, which does all of this
in firmware, is never processed twice.

kanata runs as a root LaunchDaemon and needs Karabiner's VirtualHIDDevice
driver, which `dot install` cannot do unprivileged. Run once per machine:

```bash
~/dotfiles/scripts/kanata-setup.sh
```

It installs the driver, loads both LaunchDaemons, `brew pin`s kanata and prints
the System Settings approvals left to do. The pin matters: driver v6.2.0 only
supports kanata below 1.13, so upgrade the two together.

After editing `kanata.kbd`: `sudo launchctl kickstart -k system/dev.kanata.kanata`.
Errors and warnings: `/var/log/kanata.log`. Stdout goes to `/dev/null`, because the
VirtualHIDDevice client library prints `virtual_hid_keyboard_ready` there about
once a second, forever.

**Lily58: QMK.** The keymap lives in its own repo,
[krlmrr/lily58-wired-firmware](https://github.com/krlmrr/lily58-wired-firmware).
When `qmk` is installed, `dot install` clones `qmk_firmware` to
`~/qmk_firmware` and the keymap into `keyboards/lily58/keymaps/krlmrr`,
skipping either one that already exists. The controllers use Atmel DFU, so
flash with:

```bash
qmk flash -kb lily58 -km krlmrr -bl dfu
```

## Zen

`scripts/zen-space-extensions/` switches password managers by Zen Space:
Proton Pass in the `NotaryDash` Space, 1Password everywhere else. It runs as an
fx-autoconfig script, which needs two files inside `Zen.app`. Quit Zen, then:

```bash
~/dotfiles/scripts/zen-space-extensions/install-macos.sh ~/Library/Application\ Support/zen/Profiles/0adh67j4.Default\ \(release\)
```

With no argument it uses the default profile from `profiles.ini`. Zen updates
replace the app bundle and take `config.js` and `config-prefs.js` with them, so
re-run it after each update. A `sudo cp` that says "Operation not permitted"
needs Ghostty allowed under Privacy & Security → App Management.

## Commands

```bash
dot status        # repo status plus this host's package list
dot pull           # pull, then restow
dot push [msg]     # stage tracked changes, commit, push

dot install                            # re-run linking; idempotent
stow -D <package>...                  # undo links for those packages
```
