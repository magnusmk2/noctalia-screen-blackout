#!/bin/sh
# Print the output and x position of the focused window (shows where a click landed).
"$(dirname "$0")/u.sh" swaymsg -t get_tree | python3 -I -c '
import json, sys
def walk(node, output=None):
    if node.get("type") == "output": output = node["name"]
    if node.get("pid") and node["focused"]: print(output, node["rect"]["x"])
    for child in node.get("nodes", []) + node.get("floating_nodes", []): walk(child, output)
walk(json.load(sys.stdin))'
