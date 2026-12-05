#!/bin/sh
# Screenshot the whole layout to $1 on the host, scaled by $2 (default 0.5).
"$(dirname "$0")/u.sh" grim -s "${2:-0.5}" /tmp/shot.png && podman cp blackout-test:/tmp/shot.png "$1"
