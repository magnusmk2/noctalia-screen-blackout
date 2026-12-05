#!/bin/sh
# (Re)create the container: user manager, two-output headless sway, Noctalia, two
# foot windows per output, and the virtual pointer.
set -e
D=$(cd "$(dirname "$0")" && pwd); U=$D/u.sh; C=blackout-test
podman rm -f $C >/dev/null 2>&1 || true
podman run -d --name $C --systemd=always --network=none -v "$D/../../screen-blackout":/plugin:ro,Z blackout-test >/dev/null
podman exec $C systemctl is-system-running --wait >/dev/null 2>&1 || true
podman cp "$D/setup.sh" $C:/root/setup.sh
podman exec $C sh /root/setup.sh
podman exec $C sh -c 'mkdir -p /run/user/1000 && chown tester:tester /run/user/1000 && chmod 700 /run/user/1000'
for _ in 1 2 3; do
  podman exec $C sh -c 'systemctl reset-failed tester-manager 2>/dev/null; rm -rf /run/user/1000/systemd'
  podman exec $C systemd-run -q --unit=tester-manager -p User=tester -p Delegate=yes -p Type=notify -p NotifyAccess=all -E XDG_RUNTIME_DIR=/run/user/1000 /usr/lib/systemd/systemd --user 2>/dev/null && break
  sleep 1
done
sleep 2
$U systemctl --user set-environment XDG_CURRENT_DESKTOP=sway WAYLAND_DISPLAY=wayland-1 SWAYSOCK=/run/user/1000/sway.sock
$U systemd-run -q --user --unit=sway -E WLR_BACKENDS=headless -E WLR_HEADLESS_OUTPUTS=2 -E WLR_RENDERER=pixman -E WLR_LIBINPUT_NO_DEVICES=1 sway
sleep 2
$U systemd-run -q --user --unit=noctalia noctalia
for i in $(seq 90); do $U test -S /run/user/1000/noctalia-wayland-1.sock && break; sleep 1; done
sleep 3
$U noctalia msg plugins enable magnus/screen-blackout >/dev/null 2>&1 || true
for o in 1 2; do
  $U swaymsg -q focus output HEADLESS-$o; $U swaymsg -q exec foot; sleep 1; $U swaymsg -q exec foot; sleep 1
done
podman cp "$D/vpointer.py" $C:/opt/vp/vpointer.py
$U sh -c 'rm -f /run/user/1000/vp.fifo; mkfifo /run/user/1000/vp.fifo'
$U systemd-run -q --user --unit=vpointer -E VP_SIZE=2000x700 python3 -I /opt/vp/vpointer.py /run/user/1000/vp.fifo
sleep 1
"$D/click.sh" 1700 564 2   # dismiss Noctalia's first-run dialog on HEADLESS-2
echo "up after ${i}s"
