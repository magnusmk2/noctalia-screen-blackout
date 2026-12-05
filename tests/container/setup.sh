#!/bin/sh
# Runs as root in the container: install the plugin and configure sway and Noctalia.
set -e
H=~tester
P=$H/.local/share/noctalia/plugins/magnus-screen-blackout
mkdir -p $P $H/.config/sway $H/.config/noctalia
cp -r /plugin/. $P/
cat > $H/.config/sway/config <<'C'
output HEADLESS-1 resolution 1000x700 position 0 0
output HEADLESS-2 resolution 1000x700 position 1000 0
default_border none
focus_follows_mouse no
C
printf '[bar.default]\nend = [ "screen_blackout", "session" ]\n\n[widget.screen_blackout]\ntype = "magnus/screen-blackout:toggle"\n' > $H/.config/noctalia/config.toml
chown -R tester:tester $H
# Container only: polkitd cannot drop privileges in rootless podman.
systemctl mask polkit >/dev/null 2>&1 || true
rm -f /usr/share/dbus-1/system-services/org.freedesktop.PolicyKit1.service
systemctl reload dbus || true
