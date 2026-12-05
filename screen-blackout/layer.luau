--!nonstrict
-- One opaque black surface per blacked-out output (slots s1..s8 share this
-- script). It blocks pointer input, reports when the pointer is over it, and
-- optionally restores its output on a double-click.

local POINTER_KEY, CMD_KEY = "blackout.pointer", "blackout.cmd"
local DOUBLE_CLICK_MS = 400

-- layer.outputName() can be nil outside the first run and update ticks.
local output = nil
local lastClick = 0

local function onHover(state)
  if output == nil then return end
  if state == "true" then
    noctalia.state.set(POINTER_KEY, output)
  elseif noctalia.state.get(POINTER_KEY) == output then
    noctalia.state.set(POINTER_KEY, "")
  end
end

local function onClick()
  if output == nil or noctalia.getConfig("double_click_restore") ~= true then return end
  local now = noctalia.nowMs()
  if now - lastClick <= DOUBLE_CLICK_MS then
    lastClick = 0
    noctalia.state.set(CMD_KEY, { id = output .. ":" .. now, action = "restore", name = output })
  else
    lastClick = now
  end
end

local function render()
  local name = layer.outputName()
  if name == nil or name == output then return end
  output = name
  -- Black whatever the theme: the point is no light.
  layer.render(ui.column({ fill = "#000000", flexGrow = 1, onHover = onHover, onClick = onClick }, {}))
end

function update()
  render()
end

render()
