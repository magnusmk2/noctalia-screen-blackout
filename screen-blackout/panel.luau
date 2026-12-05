--!nonstrict
-- Monitor picker. A thin client: it reads blackout.model and sends commands to
-- the service through blackout.cmd.

local core = require("./core.luau")
local tr = noctalia.tr

local MODEL_KEY, CMD_KEY = "blackout.model", "blackout.cmd"
local MAP_WIDTH, MAP_HEIGHT, GAP = 296, 96, 6

local model = core.normalize(noctalia.state.get(MODEL_KEY))
local monitors = {}
local focusedName = nil
local isOpen = false
local closeButton = true
local radiusScale = 1
local closeGeneration = 0
local commandCount = 0
local render

local function send(action, name)
  commandCount += 1
  noctalia.state.set(CMD_KEY, { id = "panel:" .. noctalia.nowMs() .. ":" .. commandCount, action = action, name = name })
end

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

local function readMonitors()
  monitors = {}
  for _, output in ipairs(noctalia.outputs()) do
    if core.validName(output.name) then
      table.insert(monitors, { name = output.name, x = output.x, y = output.y, width = output.width, height = output.height })
    end
  end
  focusedName = noctalia.focusedOutputName()
end

local function tile(name, width, height)
  local black = core.isActive(model, name)
  local kept = model.focus == name
  return ui.button({
    key = "tile-" .. name,
    width = width,
    height = height,
    text = name .. "\n" .. tr(black and "tile.black" or (kept and "tile.kept" or "tile.visible")),
    fontSize = 11,
    variant = "ghost",
    contentAlign = "center",
    tooltip = tr(kept and "tile.tooltip_kept" or (black and "tile.tooltip_black" or "tile.tooltip_visible"), { monitor = name }),
    onClick = function() send("toggle", name) end,
    onRightClick = function() send("blackout-others", name) end,
    onHover = onPanelHover,
  })
end

local function tileFrame(name, width, height)
  local black = core.isActive(model, name)
  return ui.column({
    key = "frame-" .. name,
    width = width,
    height = height,
    fill = black and "#000000" or "surface_container",
    radius = 6 * radiusScale,
    border = name == focusedName and "primary" or "outline_variant",
    borderWidth = name == focusedName and 2 or 1,
    align = "stretch",
    justify = "center",
  }, { tile(name, width, height) })
end

local function monitorMap()
  local columns = core.layout(monitors, MAP_WIDTH, MAP_HEIGHT, GAP)
  if columns == nil then
    -- Mirrored outputs overlap completely; show them as equal tiles instead.
    local tiles = {}
    local width = math.max(64, math.floor((MAP_WIDTH - GAP * (#monitors - 1)) / #monitors))
    for _, monitor in ipairs(monitors) do table.insert(tiles, tileFrame(monitor.name, width, 64)) end
    return ui.row({ gap = GAP, justify = "center" }, tiles), true
  end
  local nodes = {}
  for _, column in ipairs(columns) do
    local stack = {}
    for index, t in ipairs(column.tiles) do
      -- Stacked monitors that touch still get a small visible seam.
      local dy = index > 1 and math.max(t.dy, 4) or t.dy
      if dy > 0 then table.insert(stack, ui.spacer({ height = dy })) end
      local item = tileFrame(t.name, t.width, t.height)
      if t.dx > 0 then item = ui.row({ gap = 0 }, { ui.spacer({ width = t.dx }), item }) end
      table.insert(stack, item)
    end
    if column.dx > 0 then table.insert(nodes, ui.spacer({ width = column.dx })) end
    table.insert(nodes, ui.column({ width = column.width, gap = 0, align = "start" }, stack))
  end
  return ui.row({ gap = GAP, align = "start", justify = "center" }, nodes), false
end

render = function()
  if not isOpen then return end
  local any = #model.active > 0
  local header = {
    ui.label({ text = tr("title"), fontSize = 16, fontWeight = "bold", color = "on_surface", flexGrow = 1 }),
  }
  if closeButton then
    table.insert(header, ui.button({ key = "close", glyph = "close", variant = "ghost", onClick = function() panel.close() end, onHover = onPanelHover }))
  end

  local body = { ui.row({ align = "center", gap = 8 }, header) }
  if #monitors == 0 then
    table.insert(body, ui.label({ text = tr("panel.no_monitors"), color = "on_surface_variant" }))
  else
    local map, mirrored = monitorMap()
    table.insert(body, ui.column({ align = "center", padding = 8 }, { map }))
    if mirrored then
      table.insert(body, ui.label({ text = tr("panel.mirrored"), fontSize = 11, color = "on_surface_variant", maxLines = 2 }))
    end
  end
  table.insert(body, ui.row({ align = "center", gap = 8 }, {
    ui.label({ text = tr("panel.hint"), fontSize = 11, color = "on_surface_variant", maxLines = 3, flexGrow = 1 }),
    ui.button({
      key = "all",
      glyph = any and "eye" or "eye-off",
      text = tr(any and "panel.restore_all" or "panel.blackout_all"),
      variant = any and "primary" or "secondary",
      enabled = #monitors > 0,
      onClick = function() send(any and "restore-all" or "blackout-all") end,
      onHover = onPanelHover,
    }),
  }))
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
  model = core.normalize(noctalia.state.get(MODEL_KEY))
  readMonitors()
  render()
end

function onClose()
  isOpen = false
  closeGeneration += 1
  if reopening then return end -- keep the hover bookkeeping for the reopened picker
  noctalia.state.set("blackout.hover.opened", false)
  noctalia.state.set("blackout.hover.panel", false)
end
