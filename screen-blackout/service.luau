--!nonstrict
-- Headless owner of the blackout state. The bar widget and picker send commands
-- through noctalia.state; this service applies them to the layer slots and, on
-- Hyprland, hides the cursor while it rests over a blacked-out screen.
--
-- State keys (shared with the other entries):
--   blackout.model    { active = { connector... }, focus = connector? }   published here
--   blackout.cmd      { id = string, action = string, name = string? }   sent by UI entries
--   blackout.pointer  connector the pointer is over, "" elsewhere        set by layer.luau

local core = require("./core.luau")

local MODEL_KEY, CMD_KEY, POINTER_KEY = "blackout.model", "blackout.cmd", "blackout.pointer"
local HIDE_TIMEOUT = 1
local LEAVE_DELAY = "0.15"

local model = core.normalize(noctalia.state.get(MODEL_KEY))
local slots = {} -- slot index -> connector currently shown there
local lastCommand = nil

local function connectedNames()
  local names = {}
  for _, output in ipairs(noctalia.outputs()) do
    if core.validName(output.name) then table.insert(names, output.name) end
  end
  return names
end

-- `force` re-sends every slot: a settings change reloads the layer entries and
-- drops their surfaces, so the remembered slots no longer match the screen.
local function applyLayers(force)
  local wanted = core.assignSlots(slots, model.active)
  for index = 1, core.MAX_SLOTS do
    local id = "s" .. index
    local name = wanted[index]
    if force or name ~= slots[index] then
      if name then
        noctalia.layer.configure(id, { output = name })
        noctalia.layer.show(id)
      else
        noctalia.layer.hide(id)
      end
    end
  end
  slots = wanted
end

-- ── Cursor (Hyprland only) ────────────────────────────────────────────────────
-- Hyprland has no per-monitor cursor setting, so while the pointer is over a
-- blacked-out screen the global inactive timeout is set to one second and the
-- user's value is put back as soon as it leaves. The original value is saved to
-- disk first, so a crash cannot leave the short timeout in place.

local instance = noctalia.getenv("HYPRLAND_INSTANCE_SIGNATURE")
local cursorSupported = instance ~= nil and instance ~= "" and noctalia.commandExists("hyprctl")
local dataDir = noctalia.pluginDataDir()
local savedPath = dataDir and (dataDir .. "/cursor.json") or nil

local cursorHidden = false -- the short timeout is in effect
local originalTimeout = nil -- in-memory copy, in case the data directory is unavailable
local cursorBusy = false
local pointerGeneration = 0
local pointerOver = false -- debounced: pointer rests on a blacked-out screen

local function readSaved()
  if not savedPath or not noctalia.fileExists(savedPath) then return nil end
  local text = noctalia.readFile(savedPath)
  local saved = text and noctalia.json.decode(text)
  if type(saved) == "table" and saved.instance == instance and type(saved.timeout) == "number" then
    return saved.timeout
  end
  noctalia.removeFile(savedPath) -- belongs to an earlier Hyprland session
  return nil
end

local function setTimeout(seconds, done)
  local lua = string.format("hl.config({ cursor = { inactive_timeout = %g } })", seconds)
  local started = noctalia.runAsync({ "hyprctl", "eval", lua }, function(result)
    local ok = result.exitCode == 0 and noctalia.string.trim(result.stdout) == "ok"
    if not ok then noctalia.log("screen-blackout: hyprctl eval failed: " .. result.stdout .. result.stderr) end
    done(ok)
  end, 2000)
  if not started then done(false) end
end

local syncCursor
syncCursor = function()
  if not cursorSupported or cursorBusy then return end
  local want = pointerOver and noctalia.getConfig("hide_cursor") ~= false
  if want == cursorHidden then return end
  cursorBusy = true
  if want then
    noctalia.runAsync({ "hyprctl", "getoption", "cursor:inactive_timeout", "-j" }, function(result)
      local decoded = result.exitCode == 0 and noctalia.json.decode(result.stdout)
      local current = type(decoded) == "table" and tonumber(decoded.float) or nil
      if current == nil then
        cursorBusy = false
        cursorSupported = false
        noctalia.log("screen-blackout: cannot read cursor:inactive_timeout; cursor hiding disabled")
        return
      end
      if readSaved() == nil then originalTimeout = current end
      if readSaved() == nil and savedPath then
        noctalia.writeFile(savedPath, noctalia.json.encode({ instance = instance, timeout = current }))
      end
      setTimeout(HIDE_TIMEOUT, function(ok)
        cursorBusy = false
        cursorHidden = ok
        if ok then syncCursor() else cursorSupported = false end
      end)
    end, 2000)
  else
    local original = readSaved() or originalTimeout or 0
    setTimeout(original, function(ok)
      cursorBusy = false
      if ok then
        cursorHidden = false
        originalTimeout = nil
        if savedPath then noctalia.removeFile(savedPath) end
        syncCursor()
      else
        -- Never leave the short timeout behind silently: try again shortly.
        noctalia.runAsync({ "sleep", "1" }, function() syncCursor() end)
      end
    end)
  end
end

local function onPointer()
  local over = noctalia.state.get(POINTER_KEY)
  local inside = type(over) == "string" and over ~= "" and core.isActive(model, over)
  pointerGeneration += 1
  if inside then
    pointerOver = true
    syncCursor()
    return
  end
  -- Leaving: wait briefly so an enter on the neighbouring layer, or a spurious
  -- leave/enter pair, does not flash the user's timeout back in between.
  local generation = pointerGeneration
  noctalia.runAsync({ "sleep", LEAVE_DELAY }, function()
    if generation ~= pointerGeneration then return end
    pointerOver = false
    syncCursor()
  end)
end

-- ── Model ─────────────────────────────────────────────────────────────────────

local function publish(next)
  model = next
  noctalia.state.set(MODEL_KEY, { active = model.active, focus = model.focus })
  -- A hidden layer sends no leave event, so forget a pointer position on a screen
  -- that is no longer black; otherwise blacking it out again later would count
  -- the pointer as over it wherever it really is.
  local over = noctalia.state.get(POINTER_KEY)
  if type(over) == "string" and over ~= "" and not core.isActive(model, over) then
    noctalia.state.set(POINTER_KEY, "")
  end
  applyLayers()
  onPointer()
end

local function perform(action, name)
  local next, err = core.apply(model, action, name, connectedNames())
  if not next then
    noctalia.notifyError(noctalia.tr("title"), noctalia.tr(err, { monitor = name or "" }))
    return
  end
  publish(next)
end

noctalia.state.watch(CMD_KEY, function(command)
  if type(command) ~= "table" or command.id == nil or command.id == lastCommand then return end
  lastCommand = command.id
  perform(tostring(command.action), command.name)
end)

noctalia.state.watch(POINTER_KEY, onPointer)

function onIpc(event, payload)
  local action, name, err = core.parseIpc(event, payload, noctalia.focusedOutputName())
  if not action then
    noctalia.notifyError(noctalia.tr("title"), noctalia.tr(err, { monitor = payload or "" }))
    return
  end
  perform(action, name)
end

function onOutputsChanged()
  local next, changed = core.prune(model, connectedNames())
  if changed then publish(next) end
end

function onConfigChanged()
  applyLayers(true)
  syncCursor()
end

function onExit(_signal, reason)
  if reason == "reload" then return end
  -- Plugin state outlives a disable, so forget the blackouts explicitly: they
  -- must not come back when the plugin is enabled again.
  noctalia.state.set(MODEL_KEY, { active = {}, focus = nil })
  noctalia.state.set(POINTER_KEY, "")
  -- Layers go away with the plugin; only the cursor setting outlives it.
  if cursorHidden or readSaved() ~= nil then
    noctalia.runAsync({ "hyprctl", "eval", string.format("hl.config({ cursor = { inactive_timeout = %g } })", readSaved() or originalTimeout or 0) })
  end
end

-- Startup: re-apply state kept across a script reload, prune outputs that went
-- away, and finish a cursor restore that a crash interrupted.
cursorHidden = cursorSupported and readSaved() ~= nil
publish((core.prune(model, connectedNames())))
