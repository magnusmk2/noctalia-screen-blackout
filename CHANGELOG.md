# Changelog

## 2.0.0 — native Noctalia layers

Rebuilt on Noctalia's plugin API; nothing is compiled and nothing runs in the
background.

- **Black screens are Noctalia `[[layer]]` surfaces** on the overlay layer, so they
  also cover fullscreen windows, one per screen, replacing
  the native C helper, its build step and the vendored layer-shell protocol.
  Disabling the plugin or quitting Noctalia removes them; they do not come back
  when it starts again.
- **Cursor hiding is event-driven:** the black layer reports when the pointer
  enters or leaves, replacing the Python watcher that polled Hyprland every 200 ms.
  The original timeout is saved to disk first, so it is restored even after a crash.
- **Works on any compositor Noctalia supports.** Monitors come from Noctalia, not
  Hyprland; only cursor hiding needs Hyprland.
- **IPC commands for shortcuts:** `toggle`, `blackout`, `restore`,
  `blackout-others` (each with a monitor name, or the focused screen) and
  `blackout-all` / `restore-all`. **Breaking:** `blackout.py` is gone; change a
  `restore-all` binding to `noctalia msg plugin magnus/screen-blackout:service all restore-all`.
- **Picker:** Noctalia's panel style (shared with the top-edge picker in `view.luau`),
  a map that also draws stacked and rotated screens, a status line on each screen, and a bar icon that shows when a screen is
  black. Clicking the bar button pins a hover-opened picker.
- **Top edge of a black screen:** rest the pointer there and the picker opens under
  it, drawn on the black screen, so blackouts can be changed without the covered bar.
- **Settings:** open on hover, open from the top edge, hide the cursor, and
  double-click a black screen to show it again (off by default).
- A screen that is unplugged drops out of the blackout.
- The cursor stays the normal arrow over a black screen (it only becomes clickable
  with double-click restore on). If the picker's own screen goes black while it is
  open, the picker reopens on top.
- `plugin_api` 43, translations in `translations/en.json`, store thumbnail and
  README sections; passes the official validator's community profile.
- Tests: pure rules in `core.luau` with unit tests, and a disposable two-screen
  desktop in `tests/container/` for click-through checks.

## 1.4.14 — match the Startup Manager panel frame

- Apply the Startup Manager's rounded surface and outline to the Screen
  Blackout card, center the monitor map, and keep the panel backdrop
  transparent. Reserve space for the recovery hint inside the card.

## 1.4.13 — restore all screens after right-click focus

- Right-clicking the focused display again now clears every blackout layer,
  including screens that were already black before focusing that display.
- Clarify the revert behavior in the picker and usage documentation.

## 1.4.12 — public repository preparation

- Package the existing 1.4.11 plugin in a source-repository layout.
- Add a per-user build/install/uninstall workflow with guarded replacement.
- Make build tool and protocol locations portable through PATH and pkg-config.
- Document runtime requirements, recovery, input behavior and privacy.
- Include original-code licensing, protocol attribution, CI, source releases,
  publication checks and packaging regression tests.

## 1.4.11 — optimisation baseline

- Poll Hyprland through its local socket without launching child commands.
- Scale an opaque one-pixel buffer with the stable Wayland viewporter protocol.
- Wait for Wayland/shutdown events without periodic layer polling.
- Serialize commands and watcher teardown; write state atomically.
- Keep recovery independent of successful monitor queries and use Linux pidfds.
- Preserve cursor timeout changes and ignore stale picker refresh replies.

Earlier local iterations established monitor selection, right-click focus and
revert, batch blackout, recovery above all overlays, input shielding and the
compact hover picker.
