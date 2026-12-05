--!strict
-- Pure rules for Screen Blackout: no host calls, so tests run under plain `luau`.

local core = {}

core.MAX_SLOTS = 8

export type Model = { active: { string }, focus: string? }
export type Monitor = { name: string, x: number, y: number, width: number, height: number }
export type Tile = { name: string, dx: number, dy: number, width: number, height: number }
export type Column = { dx: number, width: number, tiles: { Tile } }

local NAME_PATTERN = "^[%w][%w%._%-]*$"

function core.validName(name: any): boolean
  return type(name) == "string" and #name <= 64 and string.match(name, NAME_PATTERN) ~= nil
end

local function sortedUnique(names: { string }): { string }
  local seen, out = {}, {}
  for _, name in names do
    if core.validName(name) and not seen[name] then
      seen[name] = true
      table.insert(out, name)
    end
  end
  table.sort(out)
  return out
end

local function contains(list: { string }, name: string): boolean
  return table.find(list, name) ~= nil
end

-- Accepts whatever noctalia.state returned and always yields a well-formed model.
function core.normalize(value: any): Model
  local active = {}
  local focus = nil
  if type(value) == "table" then
    if type(value.active) == "table" then
      for _, name in value.active do
        if core.validName(name) then table.insert(active, name) end
      end
    end
    if core.validName(value.focus) then focus = value.focus end
  end
  active = sortedUnique(active)
  if focus ~= nil and contains(active, focus) then focus = nil end
  return { active = active, focus = focus }
end

function core.isActive(model: Model, name: string): boolean
  return contains(model.active, name)
end

-- Applies one action. `connected` lists the outputs that exist now.
-- Returns the new model, or nil and an error key from translations/en.json.
function core.apply(model: Model, action: string, name: string?, connected: { string }): (Model?, string?)
  local outputs = sortedUnique(connected)
  local function need(target: string?): (string?, string?)
    if target == nil or not core.validName(target) then return nil, "errors.invalid_monitor" end
    if not contains(outputs, target) then return nil, "errors.not_connected" end
    return target, nil
  end
  local function result(active: { string }, focus: string?): (Model?, string?)
    active = sortedUnique(active)
    if #active > core.MAX_SLOTS then return nil, "errors.too_many" end
    return { active = active, focus = focus }, nil
  end

  if action == "restore-all" then
    return result({}, nil)
  elseif action == "blackout-all" then
    return result(outputs, nil)
  elseif action == "restore" then
    if name == nil or not core.validName(name) then return nil, "errors.invalid_monitor" end
    local active = table.clone(model.active)
    local index = table.find(active, name)
    if index then table.remove(active, index) end
    return result(active, nil)
  elseif action == "blackout" or action == "toggle" then
    if action == "toggle" and name ~= nil and core.isActive(model, name) then
      return core.apply(model, "restore", name, connected)
    end
    local target, err = need(name)
    if target == nil then return nil, err end
    local active = table.clone(model.active)
    table.insert(active, target)
    return result(active, nil)
  elseif action == "blackout-others" then
    if name ~= nil and model.focus == name then
      -- Second right-click on the kept screen: restore everything, including
      -- screens that were already black before the first right-click.
      return result({}, nil)
    end
    local target, err = need(name)
    if target == nil then return nil, err end
    local active = {}
    for _, output in outputs do
      if output ~= target then table.insert(active, output) end
    end
    return result(active, target)
  end
  return nil, "errors.unknown_action"
end

-- Drops outputs that disappeared. Returns the model and whether it changed.
function core.prune(model: Model, connected: { string }): (Model, boolean)
  local active = {}
  for _, name in model.active do
    if contains(connected, name) then table.insert(active, name) end
  end
  local focus = model.focus
  if focus ~= nil and not contains(connected, focus) then focus = nil end
  local changed = #active ~= #model.active or focus ~= model.focus
  return { active = active, focus = focus }, changed
end

-- Keeps already-shown outputs in their slot (no flicker) and fills free slots.
-- `previous` maps slot index -> output name.
function core.assignSlots(previous: { [number]: string }, active: { string }): { [number]: string }
  local slots: { [number]: string } = {}
  local placed = {}
  for index = 1, core.MAX_SLOTS do
    local name = previous[index]
    if name ~= nil and contains(active, name) and not placed[name] then
      slots[index] = name
      placed[name] = true
    end
  end
  for _, name in active do
    if not placed[name] then
      for index = 1, core.MAX_SLOTS do
        if slots[index] == nil then
          slots[index] = name
          placed[name] = true
          break
        end
      end
    end
  end
  return slots
end

-- Parses an IPC event. `payload` may be a connector, "focused" or empty
-- (= focused output). Returns action and target name (nil for -all actions).
function core.parseIpc(event: string, payload: string?, focused: string?): (string?, string?, string?)
  if event == "blackout-all" or event == "restore-all" then return event, nil, nil end
  if event ~= "toggle" and event ~= "blackout" and event ~= "restore" and event ~= "blackout-others" then
    return nil, nil, "errors.unknown_action"
  end
  local target = payload
  if target ~= nil then target = string.match(target, "^%s*(.-)%s*$") end
  if target == nil or target == "" or target == "focused" then target = focused end
  if not core.validName(target) then return nil, nil, "errors.invalid_monitor" end
  return event, target, nil
end

-- Lays monitors out as columns of tiles that flex rows/columns can draw:
-- monitors whose horizontal ranges overlap share a column and stack by y.
-- Returns columns scaled to fit maxWidth x maxHeight, or nil when two monitors
-- overlap in both axes (mirrored outputs), which a flex layout cannot show.
function core.layout(monitors: { Monitor }, maxWidth: number, maxHeight: number, gap: number): { Column }?
  local items: { Monitor } = {}
  for _, monitor in monitors do
    if monitor.width > 0 and monitor.height > 0 then table.insert(items, monitor) end
  end
  if #items == 0 then return {} end
  table.sort(items, function(a: Monitor, b: Monitor): boolean
    if a.x == b.x then return a.y < b.y end
    return a.x < b.x
  end)

  type Group = { left: number, right: number, items: { Monitor } }
  local groups: { Group } = {}
  for _, item in items do
    local last = groups[#groups]
    if last ~= nil and item.x < last.right then
      table.insert(last.items, item)
      last.right = math.max(last.right, item.x + item.width)
    else
      table.insert(groups, { left = item.x, right = item.x + item.width, items = { item } })
    end
  end

  local top, bottom = math.huge, -math.huge
  for _, item in items do
    top = math.min(top, item.y)
    bottom = math.max(bottom, item.y + item.height)
  end
  for _, group in groups do
    table.sort(group.items, function(a: Monitor, b: Monitor): boolean return a.y < b.y end)
    for index = 2, #group.items do
      local above, below = group.items[index - 1], group.items[index]
      if below.y < above.y + above.height then return nil end
    end
  end

  local left = groups[1].left
  local spanWidth = groups[#groups].right - left
  local spanHeight = bottom - top
  -- Gaps between columns and between stacked tiles are drawn on top of the
  -- scaled layout, so reserve room for them before scaling.
  local scale = math.min((maxWidth - gap * (#groups - 1)) / spanWidth, maxHeight / spanHeight)
  local function px(value: number): number return math.max(1, math.floor(value * scale + 0.5)) end

  local columns: { Column } = {}
  local cursorX = left
  for _, group in groups do
    local column: Column = { dx = math.floor((group.left - cursorX) * scale + 0.5), width = px(group.right - group.left), tiles = {} }
    local cursorY = top
    for _, item in group.items do
      table.insert(column.tiles, {
        name = item.name,
        dx = math.floor((item.x - group.left) * scale + 0.5),
        dy = math.floor((item.y - cursorY) * scale + 0.5),
        width = px(item.width),
        height = px(item.height),
      })
      cursorY = item.y + item.height
    end
    table.insert(columns, column)
    cursorX = group.right
  end
  return columns
end

return core
