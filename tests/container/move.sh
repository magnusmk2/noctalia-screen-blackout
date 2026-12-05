#!/bin/sh
# Move the virtual pointer to x y without clicking.
"$(dirname "$0")/u.sh" sh -c "echo 'move $1 $2' > /run/user/1000/vp.fifo"
sleep "${3:-1}"
