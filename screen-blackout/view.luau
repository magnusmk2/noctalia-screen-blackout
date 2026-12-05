--!nonstrict
-- The picker's contents, shared by the panel (panel.luau) and the card drawn on
-- a black screen from its top edge (layer.luau).

local core = require("./core.luau")

local view = {}

local MAP_WIDTH, MAP_HEIGHT, GAP = 296, 96, 6
local MODEL_KEY, CMD_KEY = "blackout.model", "blackout.cmd"
local commandCount = 0

function view.model()
  return core.normalize(noctalia.state.get(MODEL_KEY))
end

function view.send(source, action, name)
  commandCount += 1
  noctalia.state.set(CMD_KEY, {
    id = source .. ":" .. noctalia.nowMs() .. ":" .. commandCount,
    action = action,
    name = name,
  })
end

function view.monitors()
  local monitors = {}
  for _, output in ipairs(noctalia.outputs()) do
    if core.validName(output.name) then
      table.insert(monitors, { name = output.name, x = output.x, y = output.y, width = output.width, height = output.height })
    end
  end
  return monitors
end

-- opts: model, monitors, focusedName, radiusScale, send(action, name),
--       onHover (string state handler or nil), onClose (nil = no close button)
function view.build(opts)
  local tr = noctalia.tr
  local model = opts.model
  local radiusScale = opts.radiusScale or 1

  local function tileFrame(name, width, height)
    local black = core.isActive(model, name)
    local kept = model.focus == name
    local focused = name == opts.focusedName
    return ui.column({
      key = "frame-" .. name,
      width = width,
      height = height,
      fill = black and "#000000" or "surface_container",
      radius = 6 * radiusScale,
      border = focused and "primary" or "outline_variant",
      borderWidth = focused and 2 or 1,
      align = "stretch",
      justify = "center",
    }, {
      ui.button({
        key = "tile-" .. name,
        width = width,
        height = height,
        text = name .. "\n" .. tr(black and "tile.black" or (kept and "tile.kept" or "tile.visible")),
        fontSize = 11,
        variant = "ghost",
        contentAlign = "center",
        tooltip = tr(kept and "tile.tooltip_kept" or (black and "tile.tooltip_black" or "tile.tooltip_visible"), { monitor = name }),
        onClick = function() opts.send("toggle", name) end,
        onRightClick = function() opts.send("blackout-others", name) end,
        onHover = opts.onHover,
      }),
    })
  end

  local function monitorMap()
    local monitors = opts.monitors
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
        if dy > 0 then table.insert(stack, ui.box({ width = 1, height = dy })) end
        local item = tileFrame(t.name, t.width, t.height)
        if t.dx > 0 then item = ui.row({ gap = 0 }, { ui.box({ width = t.dx, height = 1 }), item }) end
        table.insert(stack, item)
      end
      if column.dx > 0 then table.insert(nodes, ui.box({ width = column.dx, height = 1 })) end
      table.insert(nodes, ui.column({ width = column.width, gap = 0, align = "start" }, stack))
    end
    return ui.row({ gap = GAP, align = "start", justify = "center" }, nodes), false
  end

  local any = #model.active > 0
  local header = {
    ui.label({ text = tr("title"), fontSize = 16, fontWeight = "bold", color = "on_surface", flexGrow = 1 }),
  }
  if opts.onClose then
    table.insert(header, ui.button({ key = "close", glyph = "close", variant = "ghost", onClick = opts.onClose, onHover = opts.onHover }))
  end

  local body = { ui.row({ align = "center", gap = 8 }, header) }
  if #opts.monitors == 0 then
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
      enabled = #opts.monitors > 0,
      onClick = function() opts.send(any and "restore-all" or "blackout-all") end,
      onHover = opts.onHover,
    }),
  }))
  return body
end

return view
