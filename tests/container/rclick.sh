#!/bin/sh
# Right-click at x y (layout pixels, 2000x700 across both outputs) with the virtual pointer.
"$(dirname "$0")/u.sh" sh -c "echo 'rclick $1 $2' > /run/user/1000/vp.fifo"
sleep "${3:-1}"
