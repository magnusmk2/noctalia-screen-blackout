--!nonstrict
-- Monitor picker. A thin client: it reads blackout.model and sends commands to
-- the service through blackout.cmd.

local core = require("./core.luau")
local view = require("./view.luau")

local MODEL_KEY = "blackout.model"

local model = core.normalize(noctalia.state.get(MODEL_KEY))
local monitors = {}
local focusedName = nil
local isOpen = false
local closeButton = true
local radiusScale = 1
local closeGeneration = 0
local render

-- ── Hover-to-open bookkeeping shared with widget.luau ─────────────────────────

local function scheduleHoverClose()
  closeGeneration += 1
  local generation = closeGeneration
  noctalia.runAsync({ "sleep", "0.25" }, function()
    if generation ~= closeGeneration or not isOpen then return end
    if noctalia.state.get("blackout.hover.button") or noctalia.state.get("blackout.hover.panel") then return end
    if noctalia.state.get("blackout.hover.opened") then panel.close() end
  end)
end

local function onPanelHover(state)
  noctalia.state.set("blackout.hover.panel", state == "true")
  if state == "true" then
    closeGeneration += 1
  else
    scheduleHoverClose()
  end
end

noctalia.state.watch("blackout.hover.close", function(value)
  if value and isOpen then scheduleHoverClose() end
end)

-- ── View ──────────────────────────────────────────────────────────────────────

render = function()
  if not isOpen then return end
  local body = view.build({
    model = model,
    monitors = monitors,
    focusedName = focusedName,
    radiusScale = radiusScale,
    send = function(action, name) view.send("panel", action, name) end,
    onHover = onPanelHover,
    onClose = closeButton and function() panel.close() end or nil,
  })
  panel.render(ui.column({ flexGrow = 1, gap = 12, align = "stretch", onHover = onPanelHover }, body))
end

-- The black screens and the picker share the overlay layer, where the newest
-- surface is drawn on top. When the screen the picker is on goes black while it
-- is open, reopen the picker so it is above the new black surface again.
local PANEL_ID = "magnus/screen-blackout:picker"
local panelOutput = nil
local reopening = false

local function raiseAboveBlackout()
  reopening = true
  local output = panelOutput
  panel.close()
  noctalia.runAsync({ "sleep", "0.15" }, function()
    -- Preferably the bar widget on that screen reopens it, anchored to itself.
    noctalia.state.set("blackout.reraise", { output = output, id = noctalia.nowMs() })
    noctalia.runAsync({ "sleep", "0.3" }, function()
      if isOpen then return end
      -- No widget there (opened by a shortcut): reopen it ourselves.
      noctalia.state.set("blackout.reraise", nil)
      noctalia.state.set("blackout.panel.output", output)
      noctalia.togglePanel(PANEL_ID)
    end)
  end)
end

local function coveredNow(before, after)
  if panelOutput == nil then
    -- Screen unknown (no focused-output information): any new black screen may
    -- be ours, so re-raise rather than risk staying buried.
    for _, name in after.active do
      if not core.isActive(before, name) then return true end
    end
    return false
  end
  return core.isActive(after, panelOutput) and not core.isActive(before, panelOutput)
end

noctalia.state.watch(MODEL_KEY, function(value)
  local before = model
  model = core.normalize(value)
  if isOpen and coveredNow(before, model) then
    raiseAboveBlackout()
    return
  end
  render()
end)

function onOpen()
  isOpen = true
  reopening = false
  -- Opened from a bar widget, the widget says which screen; from a shortcut the
  -- panel opens on the focused screen.
  panelOutput = noctalia.state.get("blackout.panel.output") or noctalia.focusedOutputName()
  noctalia.state.set("blackout.panel.output", nil)
  closeButton = noctalia.getSetting("shell.show_close_buttons") ~= false
  radiusScale = noctalia.getSetting("shell.corner_radius_scale") or 1
  model = view.model()
  monitors = view.monitors()
  focusedName = noctalia.focusedOutputName()
  render()
end

function onClose()
  isOpen = false
  closeGeneration += 1
  if reopening then return end -- keep the hover bookkeeping for the reopened picker
  noctalia.state.set("blackout.hover.opened", false)
  noctalia.state.set("blackout.hover.panel", false)
end
