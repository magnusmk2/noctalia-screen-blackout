--!nonstrict
-- One opaque black surface per blacked-out output (slots s1..s8 share this
-- script). It sits on the overlay layer so it also covers fullscreen windows,
-- blocks pointer input, and reports when the pointer is over it. Resting the
-- pointer on its top edge opens the picker right there, drawn on this surface
-- (a panel cannot be placed at the pointer). Optionally a double-click restores
-- the output.

local view = require("./view.luau")

local POINTER_KEY, MODEL_KEY = "blackout.pointer", "blackout.model"
local DOUBLE_CLICK_MS = 400
local EDGE_HEIGHT = 4 -- logical px at the top that open the picker
local EDGE_SEGMENTS = 16 -- the edge is split so the picker opens near the pointer
local EDGE_DWELL = "0.2" -- seconds on the edge first, so passing by does not open it
local LEAVE_CLOSE = "0.4" -- seconds after leaving the picker before it closes
local CARD_WIDTH = 340

-- layer.outputName() can be nil outside the first run and update ticks.
local output = nil
local outputWidth = 0
local lastClick = 0

local menuX = nil -- left edge of the open picker card; nil when closed
local menuMonitors = {}
local onEdge = false
local inCard = false
local edgeGeneration = 0
local closeGeneration = 0
local draw

local function onHover(state)
  if output == nil then return end
  if state == "true" then
    noctalia.state.set(POINTER_KEY, output)
  elseif noctalia.state.get(POINTER_KEY) == output then
    noctalia.state.set(POINTER_KEY, "")
  end
end

local function onClick()
  if output == nil then return end
  local now = noctalia.nowMs()
  if now - lastClick <= DOUBLE_CLICK_MS then
    lastClick = 0
    view.send("layer", "restore", output)
  else
    lastClick = now
  end
end

-- ── Picker card from the top edge ─────────────────────────────────────────────

local function closeMenu()
  if menuX == nil then return end
  menuX = nil
  inCard = false
  draw()
end

local function scheduleClose()
  closeGeneration += 1
  local generation = closeGeneration
  noctalia.runAsync({ "sleep", LEAVE_CLOSE }, function()
    if generation == closeGeneration and not inCard and not onEdge then closeMenu() end
  end)
end

local function onCardHover(state)
  inCard = state == "true"
  if inCard then closeGeneration += 1 else scheduleClose() end
end

local function openMenu(segment)
  local center = (segment - 0.5) / EDGE_SEGMENTS * outputWidth
  menuX = math.floor(math.clamp(center - CARD_WIDTH / 2, 8, math.max(8, outputWidth - CARD_WIDTH - 8)))
  menuMonitors = view.monitors()
  draw()
end

local function onEdgeHover(segment, state)
  onEdge = state == "true"
  edgeGeneration += 1
  if not onEdge then
    if menuX ~= nil then scheduleClose() end
    return
  end
  closeGeneration += 1
  if menuX ~= nil or noctalia.getConfig("open_from_edge") == false then return end
  local generation = edgeGeneration
  noctalia.runAsync({ "sleep", EDGE_DWELL }, function()
    if generation == edgeGeneration and onEdge and menuX == nil then openMenu(segment) end
  end)
end

-- ── Drawing ───────────────────────────────────────────────────────────────────

draw = function()
  if output == nil then return end
  local segments = {}
  for index = 1, EDGE_SEGMENTS do
    table.insert(segments, ui.box({
      key = "edge-" .. index,
      flexGrow = 1,
      height = EDGE_HEIGHT,
      fill = "#000000",
      onHover = function(state) onEdgeHover(index, state) end,
    }))
  end
  local children = { ui.row({ gap = 0, height = EDGE_HEIGHT }, segments) }

  if menuX ~= nil then
    local radiusScale = noctalia.getSetting("shell.corner_radius_scale") or 1
    local body = view.build({
      model = view.model(),
      monitors = menuMonitors,
      focusedName = output, -- highlight the screen the picker is drawn on
      radiusScale = radiusScale,
      send = function(action, name) view.send("layer", action, name) end,
      onHover = onCardHover,
      onClose = closeMenu,
    })
    table.insert(children, ui.row({ gap = 0, align = "start" }, {
      ui.box({ width = menuX, height = 1 }),
      ui.column({
        key = "edge-picker",
        width = CARD_WIDTH,
        gap = 12,
        padding = 16,
        align = "stretch",
        fill = "surface",
        radius = 12 * radiusScale,
        border = "outline_variant",
        borderWidth = 1,
        onHover = onCardHover,
      }, body),
    }))
  end

  -- Only take clicks when double-click restore is on: a click handler turns the
  -- cursor into a hand. A settings change reloads this script.
  local clickable = noctalia.getConfig("double_click_restore") == true
  table.insert(children, ui.column({
    fill = "#000000",
    flexGrow = 1,
    onHover = onHover,
    onClick = clickable and onClick or nil,
  }, {}))
  -- Black whatever the theme: the point is no light.
  layer.render(ui.column({ fill = "#000000", flexGrow = 1, gap = 0 }, children))
end

local function refresh()
  local name = layer.outputName()
  if name == nil or name == output then return end
  -- First run, or this slot now shows another output.
  output = name
  menuX = nil
  for _, info in ipairs(noctalia.outputs()) do
    if info.name == name then outputWidth = info.width end
  end
  draw()
end

noctalia.state.watch(MODEL_KEY, function()
  if menuX ~= nil then draw() end
end)

function update()
  refresh()
end

refresh()
