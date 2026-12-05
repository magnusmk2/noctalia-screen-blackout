# Screen Blackout

Black out chosen monitors without turning them off. A blacked-out screen shows
solid black over everything, including the bar, and ignores clicks and taps, while
your other screens keep working. The displays stay connected and powered, so
windows, workspaces and the monitor layout never move.

Useful for an OLED you are not looking at, a second screen that distracts you
during a film or a game, or hiding one screen while you share another.

## Plugin

| Field   | Value |
| ------- | ----- |
| ID      | `magnus/screen-blackout` |
| Entries | Service: `service`; bar widget: `toggle`; panel: `picker`; layers (one per black screen): `s1`, `s2`, `s3`, `s4`, `s5`, `s6`, `s7`, `s8` |

## Requirements

| Command   | Needed               | What for                                                                                     |
| --------- | -------------------- | -------------------------------------------------------------------------------------------- |
| `sleep`   | Required             | Short delays: closing the hover picker, and not flashing the cursor setting between screens. |
| `hyprctl` | Optional, Hyprland   | Hides the cursor over blacked-out screens. Without it, or on another compositor, the screens still black out and block input, but the cursor stays visible. |

Noctalia 5.6 or newer. The black screens are drawn by Noctalia itself, so there is
nothing to build and no helper runs in the background.

## Usage

Add the `toggle` widget to your bar. Rest the pointer on it (or click it) to open
the picker: a map of your screens laid out as they are arranged.

- **Click** a screen to black it out, and click it again to show it.
- **Right-click** a screen to keep only that one visible and black out the rest.
  Right-click it again to show every screen, including ones that were already black.
- **Black out all** / **Restore all** act on every screen.

On a black screen, rest the pointer on its **top edge** for a moment: the picker opens
right there, under the pointer, so you can change blackouts without reaching the
(covered) bar. It closes when the pointer moves away.

The picker always stays above the black screens, so you can reach it even when
every screen is black. Over a black screen the cursor is the normal arrow. Clicking the bar button while the picker is open from a
hover pins it open.

### Keyboard shortcuts (IPC)

```sh
noctalia msg panel-toggle magnus/screen-blackout:picker
noctalia msg plugin magnus/screen-blackout:service all toggle            # the focused screen
noctalia msg plugin magnus/screen-blackout:service all toggle DP-1
noctalia msg plugin magnus/screen-blackout:service all blackout-others   # keep the focused screen
noctalia msg plugin magnus/screen-blackout:service all blackout-all
noctalia msg plugin magnus/screen-blackout:service all restore-all
```

`blackout` and `restore` take a monitor name too. Hyprland example (Lua config):

```lua
hl.bind("SUPER + F12", hl.dsp.exec_cmd("noctalia msg panel-toggle magnus/screen-blackout:picker"))
hl.bind("SUPER + SHIFT + F12", hl.dsp.exec_cmd("noctalia msg plugin magnus/screen-blackout:service all restore-all"))
```

Bind `restore-all` to a key: it is the quickest way back if you black out every screen.

## Settings

- **Open on hover** (on): open the picker when the pointer rests on the bar button.
- **Open from the top edge of a black screen** (on): rest the pointer on the top edge
  of a black screen to open the picker there.
- **Hide the cursor over blacked-out screens** (on, Hyprland only): the cursor hides
  after one second without movement while it is over a black screen, and comes back
  when it moves. Hyprland has no per-monitor setting, so the plugin sets
  `cursor:inactive_timeout` only while the pointer is on a black screen and puts your
  value back when it leaves, when everything is restored, or when the plugin stops.
  Your original value is saved in the plugin's data folder first, so it is restored
  even after a crash.
- **Double-click to restore** (off): double-clicking a black screen shows it again.

## Recovery and limits

- Blackouts end when the plugin is disabled or Noctalia exits, and are not
  remembered across restarts. A screen that is unplugged drops out of the blackout.
- Up to eight screens can be black at once.
- Black screens cover fullscreen windows too. If the picker's own screen goes black
  while it is open, the picker briefly closes and reopens so it stays on top.
- Mirrored outputs are shown as separate tiles in the picker.

## Privacy

No network access. The plugin runs `sleep`, and `hyprctl` on Hyprland. It writes one
small file, `cursor.json` in its data folder, only while it has changed your cursor
timeout.
