-- Run: luau tests/core_test.luau (from the plugin directory)
local core = require("../core")

local failures, count = 0, 0
local function check(name: string, actual: any, expected: any)
  count += 1
  if actual ~= expected then
    failures += 1
    print(("FAIL %s\n  expected: %s\n  actual:   %s"):format(name, tostring(expected), tostring(actual)))
  end
end
local function list(values: { string }?): string
  return values and table.concat(values, ",") or "nil"
end

local outputs = { "DP-1", "DP-3", "HDMI-A-1" }
local empty = core.normalize(nil)

-- normalize
check("normalize nil", list(empty.active), "")
check("normalize drops junk", list(core.normalize({ active = { "DP-1", 3, "bad name", "DP-1", "A;rm" } }).active), "DP-1")
check("normalize sorts", list(core.normalize({ active = { "HDMI-A-1", "DP-1" } }).active), "DP-1,HDMI-A-1")
check("normalize drops focus that is black", core.normalize({ active = { "DP-1" }, focus = "DP-1" }).focus, nil)
check("normalize keeps focus", core.normalize({ active = { "DP-1" }, focus = "DP-3" }).focus, "DP-3")
check("validName rejects long", core.validName(string.rep("a", 65)), false)

-- toggle / blackout / restore
local m = core.apply(empty, "toggle", "DP-3", outputs)
check("toggle on", list(m and m.active), "DP-3")
m = core.apply(m :: any, "toggle", "DP-1", outputs)
check("toggle second", list(m and m.active), "DP-1,DP-3")
m = core.apply(m :: any, "toggle", "DP-3", outputs)
check("toggle off", list(m and m.active), "DP-1")
local bad, err = core.apply(empty, "toggle", "DP-9", outputs)
check("toggle unknown output", bad, nil)
check("toggle unknown output error", err, "errors.not_connected")
_, err = core.apply(empty, "toggle", "x y", outputs)
check("toggle invalid name", err, "errors.invalid_monitor")
check("blackout is idempotent", list((core.apply({ active = { "DP-1" } }, "blackout", "DP-1", outputs) :: any).active), "DP-1")
check("restore disconnected output still allowed", list((core.apply({ active = { "DP-9" } }, "restore", "DP-9", outputs) :: any).active), "")
check("restore clears focus", (core.apply({ active = { "DP-1" }, focus = "DP-3" }, "restore", "DP-1", outputs) :: any).focus, nil)

-- all
check("blackout-all", list((core.apply(empty, "blackout-all", nil, outputs) :: any).active), "DP-1,DP-3,HDMI-A-1")
check("restore-all", list((core.apply({ active = outputs }, "restore-all", nil, outputs) :: any).active), "")

-- blackout-others and revert
m = core.apply({ active = { "HDMI-A-1" } }, "blackout-others", "DP-1", outputs)
check("others blacks the rest", list(m and m.active), "DP-3,HDMI-A-1")
check("others remembers target", m and m.focus, "DP-1")
m = core.apply(m :: any, "blackout-others", "DP-1", outputs)
check("others again restores all, including earlier blackouts", list(m and m.active), "")
check("others again clears focus", m and m.focus, nil)
m = core.apply({ active = { "DP-3" }, focus = "DP-1" }, "blackout-others", "DP-3", outputs)
check("others on a black screen shows it", list(m and m.active), "DP-1,HDMI-A-1")
check("others on another target moves focus", m and m.focus, "DP-3")
m = core.apply({ active = { "DP-3", "HDMI-A-1" }, focus = "DP-1" }, "toggle", "DP-3", outputs)
check("toggle drops focus", m and m.focus, nil)
_, err = core.apply(empty, "dance", nil, outputs)
check("unknown action", err, "errors.unknown_action")

-- slot limit
local many = {}
for index = 1, 9 do table.insert(many, "DP-" .. index) end
_, err = core.apply(empty, "blackout-all", nil, many)
check("more outputs than slots is refused", err, "errors.too_many")

-- prune
local pruned, changed = core.prune({ active = { "DP-1", "DP-3" }, focus = "HDMI-A-1" }, { "DP-1" })
check("prune drops gone outputs", list(pruned.active), "DP-1")
check("prune drops gone focus", pruned.focus, nil)
check("prune reports change", changed, true)
_, changed = core.prune({ active = { "DP-1" } }, outputs)
check("prune no change", changed, false)

-- slots
local slots = core.assignSlots({}, { "DP-1", "DP-3" })
check("slots fill in order", slots[1] .. "," .. slots[2], "DP-1,DP-3")
slots = core.assignSlots({ [1] = "DP-1", [2] = "DP-3" }, { "DP-3", "HDMI-A-1" })
check("slots keep shown output in place", slots[2], "DP-3")
check("slots reuse freed slot", slots[1], "HDMI-A-1")
slots = core.assignSlots({ [1] = "DP-1", [2] = "DP-1" }, { "DP-1" })
check("slots never duplicate", slots[2], nil)

-- ipc
local action, target
action, target = core.parseIpc("toggle", nil, "DP-3")
check("ipc toggle defaults to focused", target, "DP-3")
action, target = core.parseIpc("toggle", " focused ", "DP-3")
check("ipc focused keyword", target, "DP-3")
action, target = core.parseIpc("blackout-others", "HDMI-A-1", "DP-3")
check("ipc explicit output", action .. ":" .. target, "blackout-others:HDMI-A-1")
action, target = core.parseIpc("restore-all", "junk", nil)
check("ipc restore-all ignores payload", target, nil)
_, _, err = core.parseIpc("toggle", "", nil)
check("ipc no focused output", err, "errors.invalid_monitor")
_, _, err = core.parseIpc("rm -rf", nil, "DP-1")
check("ipc unknown event", err, "errors.unknown_action")

-- layout
local function mon(name, x, y, w, h) return { name = name, x = x, y = y, width = w, height = h } end
local cols = core.layout({ mon("B", 2560, 0, 1920, 1080), mon("A", 0, 0, 2560, 1440) }, 300, 90, 8)
check("layout side by side: two columns", cols and #cols, 2)
check("layout sorted by x", cols and cols[1].tiles[1].name, "A")
local totalWidth = cols and (cols[1].width + 8 + cols[2].dx + cols[2].width) or 0
check("layout fits width with gap", totalWidth <= 300, true)
cols = core.layout({ mon("Top", 0, 0, 1920, 1080), mon("Laptop", 320, 1080, 1280, 800) }, 300, 90, 8)
check("layout stacked: one column", cols and #cols, 1)
check("layout stacked: two tiles", cols and #cols[1].tiles, 2)
check("layout stacked: laptop indented", cols and cols[1].tiles[2].dx > 0, true)
local h = cols and (cols[1].tiles[1].height + cols[1].tiles[2].dy + cols[1].tiles[2].height) or 999
check("layout stacked fits height", h <= 91, true)
cols = core.layout({ mon("A", 0, 300, 1920, 1080), mon("B", 1920, 0, 1080, 1920) }, 300, 90, 8)
check("layout vertical offset", cols and cols[1].tiles[1].dy > 0, true)
check("layout rotated monitor taller", cols and cols[2].tiles[1].height > cols[2].tiles[1].width, true)
check("layout mirrored outputs fall back", core.layout({ mon("A", 0, 0, 1920, 1080), mon("B", 0, 0, 1920, 1080) }, 300, 90, 8), nil)
check("layout empty", cols and #core.layout({}, 300, 90, 8) :: any, 0)
check("layout ignores zero size", #(core.layout({ mon("Z", 0, 0, 0, 0) }, 300, 90, 8) :: any), 0)

print(("%d/%d checks passed"):format(count - failures, count))
if failures > 0 then error("core tests failed") end
