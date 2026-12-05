--!nonstrict
-- Bar button: opens the picker on hover (or click) and shows whether any
-- screen is blacked out.

local PANEL_ID = "magnus/screen-blackout:picker"
local MODEL_KEY = "blackout.model"

local hovered = false
-- barWidget.outputName() is nil inside state watches, so keep the last answer.
local myOutput = nil
local activeCount = 0

local function countActive(value)
  return type(value) == "table" and type(value.active) == "table" and #value.active or 0
end

local function render()
  myOutput = barWidget.outputName() or myOutput
  local layout = barWidget.isVertical() and ui.column or ui.row
  barWidget.render(layout({
    width = 24,
    height = 24,
    fill = hovered and "primary/0.16" or "surface/0",
    radius = 8,
    align = "center",
    justify = "center",
  }, {
    ui.glyph({
      name = activeCount > 0 and "device-desktop-off" or "device-desktop",
      size = 14,
      color = activeCount > 0 and "primary" or "on_surface",
    }),
  }))
  barWidget.setTooltip(activeCount > 0
    and noctalia.trp("widget.tooltip_active", activeCount, { count = activeCount })
    or noctalia.tr("widget.tooltip"))
end

-- Called from the bar widget so Noctalia anchors the floating panel here. The
-- picker learns which screen it is on from blackout.panel.output.
local function togglePicker()
  myOutput = barWidget.outputName() or myOutput
  noctalia.state.set("blackout.panel.output", myOutput)
  noctalia.togglePanel(PANEL_ID)
end

local function openPanel()
  if not noctalia.state.get("blackout.hover.opened") then
    noctalia.state.set("blackout.hover.opened", true)
    togglePicker()
  end
end

-- The picker asks the widget on its screen to reopen it after that screen went
-- black, so it is drawn above the new black surface and stays anchored here.
noctalia.state.watch("blackout.reraise", function(request)
  if type(request) == "table" and request.output ~= nil and request.output == myOutput then
    noctalia.state.set("blackout.reraise", nil)
    togglePicker()
  end
end)

noctalia.state.watch(MODEL_KEY, function(value)
  local count = countActive(value)
  if count ~= activeCount then
    activeCount = count
    render()
  end
end)
activeCount = countActive(noctalia.state.get(MODEL_KEY))

function update()
  render()
end

function onClick()
  if noctalia.state.get("blackout.hover.opened") then
    -- Opened by hover: a click pins it, so moving away no longer closes it.
    noctalia.state.set("blackout.hover.opened", false)
    return
  end
  togglePicker()
end

function onHover(entered)
  hovered = entered
  noctalia.state.set("blackout.hover.button", entered)
  render()
  if entered then
    if noctalia.getConfig("open_on_hover") ~= false then openPanel() end
  else
    -- The panel decides whether to close: the pointer may be moving onto it.
    noctalia.state.set("blackout.hover.close", noctalia.nowMs())
  end
end
