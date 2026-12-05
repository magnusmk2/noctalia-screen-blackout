# Container desktop tests

A disposable CachyOS desktop for clicking through the plugin without touching your
own session: rootless Podman, systemd and a user manager, headless sway with two
1000x700 outputs side by side, Noctalia with the plugin from `../../screen-blackout`
(mounted read-only), two `foot` windows per output as click targets, and a virtual
pointer. No network.

```sh
cd tests/container
podman build -t blackout-test -f Containerfile .
./start.sh                                   # recreate everything, about 15 s
./u.sh noctalia msg plugin magnus/screen-blackout:service all toggle HEADLESS-1
./click.sh 250 500; ./focus.sh               # a click on a black screen must not move focus
./rclick.sh X Y; ./move.sh X Y               # right-click, hover
./shot.sh /path/to/out.png 0.5               # screenshot of the whole layout
./u.sh grim -o HEADLESS-1 /tmp/o.png         # one output, e.g. to measure its mean colour
podman rm -f blackout-test
```

Coordinates are layout pixels: HEADLESS-1 spans x 0-999 and HEADLESS-2 x 1000-1999.
`focus.sh` prints the output and x position of the focused window; sway focuses a
window when it is clicked, so it shows whether a click reached the window below the
black layer. Check the effect (focus, pixels, the Noctalia log at
`~/.cache/noctalia/noctalia.log`), not only the screenshot.

Hyprland-only behaviour (cursor hiding) cannot be tested here: check it on Hyprland.
