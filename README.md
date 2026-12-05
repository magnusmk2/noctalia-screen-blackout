# Noctalia Screen Blackout

Black out chosen monitors from a map of your screens, without turning them off.
A blacked-out screen shows solid black over everything, including the bar, and
ignores clicks and taps, while your other screens keep working. Displays stay
connected and powered, so windows, workspaces and the monitor layout never move.

![Screen Blackout picker with one screen blacked out](screen-blackout/thumbnail.webp)

| | |
| --- | --- |
| Plugin ID | `magnus/screen-blackout` |
| Version | `2.0.0` |
| Noctalia | 5.6 or newer (`plugin_api` 43) |
| Compositor | Any compositor Noctalia supports; cursor hiding needs Hyprland |
| Licence | MIT |

## Features

- A picker laid out like your monitors, including stacked and rotated screens.
- Click a screen to black it out; right-click to keep only that screen visible,
  and right-click it again to show every screen.
- **Black out all** and **Restore all**.
- Rest the pointer on the top edge of a black screen to open the picker right there.
- Blocks pointer and touch input on black screens; never takes keyboard focus.
- The picker stays above the black screens, so it is reachable even when all
  screens are black.
- On Hyprland, the cursor hides after one second without movement while it is
  over a black screen, and your own cursor setting comes back as soon as it leaves.
- IPC commands for keyboard shortcuts, including "the focused screen".
- Optional: open on hover, double-click a black screen to show it again.
- Nothing to build and nothing running in the background: the black screens are
  Noctalia layers, driven by events.

Plugin details, settings and IPC are in the [plugin README](screen-blackout/README.md).

## Install

From the Noctalia plugin sources, add this repository as a source, or install from
a clone as your regular user:

```sh
git clone https://github.com/magnusmk2/noctalia-screen-blackout.git
cd noctalia-screen-blackout
./install.sh
noctalia msg plugins enable magnus/screen-blackout
```

The installer copies the reviewed plugin files to
`$NOCTALIA_DATA_HOME/plugins/magnus-screen-blackout`, or the corresponding
`$XDG_DATA_HOME/noctalia/plugins/` directory (usually
`~/.local/share/noctalia/plugins/magnus-screen-blackout/`). It needs Python 3.11 or
later and compiles nothing.

Add the widget to a bar. In a manual config:

```toml
[widget.screen_blackout]
type = "magnus/screen-blackout:toggle"
```

and add `screen_blackout` to the bar's widget list (see the
[Noctalia bar documentation](https://docs.noctalia.dev/noctalia/bar/)). The installer
does not edit configuration, enable widgets or install key bindings.

Bind a **Restore all** key before you black out every screen. Hyprland Lua example:

```lua
hl.bind("SUPER + F12", hl.dsp.exec_cmd("noctalia msg panel-toggle magnus/screen-blackout:picker"))
hl.bind("SUPER + SHIFT + F12", hl.dsp.exec_cmd("noctalia msg plugin magnus/screen-blackout:service all restore-all"))
```

### Updating

```sh
./install.sh --replace
```

`--replace` checks the plugin identity, stops any version 1 helpers, and keeps the
previous copy under the data directory's `screen-blackout-backups/` folder. Existing
installations are never overwritten implicitly.

**From version 1:** the native helper, `blackout.py` and the build step are gone.
Change a `restore-all` binding that ran `blackout.py` to the IPC command above.

## Recovery

- `noctalia msg plugin magnus/screen-blackout:service all restore-all` shows every screen.
- Disabling the plugin or quitting Noctalia removes every black screen, and they do
  not come back when it starts again.
- If Noctalia crashes, the black screens go with it. On Hyprland, the plugin puts your
  cursor timeout back the next time it starts; until then,
  `hyprctl eval 'hl.config({ cursor = { inactive_timeout = 0 } })'` sets it by hand.

## Input, privacy and limits

A black screen receives pointer and touch input so that clicks and taps stop there.
It does not move the pointer or take keyboard focus; compositor shortcuts and
keyboard input keep working. It is a visual cover, not a lock: use a session locker
such as hyprlock for access control.

The plugin makes no network requests and keeps no history. It runs `sleep` for short
delays and, on Hyprland, `hyprctl` to read and set `cursor:inactive_timeout`, only
when the pointer moves onto or off a black screen. While it has changed that setting
it keeps your original value in `cursor.json` in its data folder.

Up to eight screens can be black at once. Black screens also cover fullscreen
windows. See [SECURITY.md](SECURITY.md) for
the trust model.

## Develop and test

```sh
(cd screen-blackout && luau tests/core_test.luau && luau-analyze --mode=strict core.luau)
python3 -B -m unittest discover -s tests -v
python3 -B scripts/check_project.py
python3 -B scripts/release.py
```

`core.luau` holds every rule (state changes, slots, IPC parsing, the monitor map) with
no host calls, so its tests run under plain `luau`. The UI and host behaviour are
tested by clicking through a disposable desktop: see
[tests/container](tests/container/README.md).

The release command writes a reproducible source archive and SHA-256 checksum to
`dist/`, containing only the reviewed file allowlist. To publish a GitHub Release,
push a `v<version>` tag matching `screen-blackout/plugin.toml`; the release workflow
reruns validation, builds the archive, takes the notes from `CHANGELOG.md` and
publishes them. CI uses read-only permissions, pinned GitHub-owned actions, a
checksum-verified Luau release and no repository secrets.

## Uninstall

```sh
noctalia msg plugins disable magnus/screen-blackout
./install.sh --uninstall
```

Use the same `--data-home` if you installed into a custom root. Uninstall checks
the plugin identity and removes only that installation. Remove the bar widget and
any key bindings you added. Backups are kept separately.

## Community distribution

Version 2 draws its black screens with Noctalia's own layer API and uses no
external UI helper, which the
[community store rules](https://github.com/noctalia-dev/community-plugins#what-a-plugin-is-allowed-to-be)
required. It passes the official validator's community profile. No affiliation with
or endorsement by the Noctalia or Hyprland teams is claimed. See the
[publishing notes](docs/PUBLISHING.md).

## Licence

[MIT](LICENSE).
