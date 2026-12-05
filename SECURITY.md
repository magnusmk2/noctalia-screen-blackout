# Security and privacy

## Supported versions

Security fixes target the latest release. Report the exact version and commit
when possible. Supported runtimes and the tested environment are in README.md.

## Reporting

Use [private vulnerability reporting](https://github.com/magnusmk2/noctalia-screen-blackout/security/advisories/new)
under **Security → Report a vulnerability**. If that option is unavailable, open an
issue asking for a private reporting channel without including exploit details,
credentials, private logs, or personal data. Never post a token or private key.
Do not send private information to an assumed email address.

Private vulnerability reporting is enabled for this repository.

## What the plugin does

The plugin runs inside Noctalia as the current user. Its black screens are
Noctalia layer surfaces. It reads monitor geometry from Noctalia, runs `sleep`
for short delays and, on Hyprland only, runs `hyprctl` to read and temporarily
change `cursor:inactive_timeout` while the pointer is over a black screen. While
that setting is changed it keeps the original value in `cursor.json` in the
plugin's data folder. It starts no background processes, makes no internet
requests, sends no telemetry and records no pointer history.

Pointer and touch input over a blacked-out display is intercepted. Keyboard
focus and compositor shortcuts continue to work. The overlay provides visual
blanking; use a session locker such as hyprlock for authentication and access
control. Other software may still access the underlying applications.

Configure and verify a Restore All shortcut before using all-monitor blackout.
From a terminal in the same session, recovery is also available through
`noctalia msg plugin magnus/screen-blackout:service all restore-all`, and
quitting Noctalia removes every black screen.

The installer copies reviewed local source and writes only the selected user
data directory. It does not fetch or execute remote scripts, enable the plugin,
modify compositor configuration, or require elevated privileges.

## Contributions affecting security

Changes to input shielding, the layer slots, cursor restoration, subprocess
handling and workflow permissions need regression checks and clear review. Do not add
credentials, telemetry, opaque executables, or remote-code bootstrapping.
