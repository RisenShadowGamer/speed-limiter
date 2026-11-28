-- Robin's Speed Limiter (game side): keeps the setting (on/off, limit, units), sends it to the car you drive
-- and to the HUD app. The car itself does the limiting (lua/vehicle/extensions/robinLimiter.lua).
local M = {}

local SETTINGS = '/settings/robinSpeedLimiter.json'
local state = { enabled = false, limit = 80, units = 'kmh', auto = false }   -- limit in km/h; auto: follow the road's limit
local limiting = false
local roadLimit = nil        -- km/h of the road you're on (auto mode), nil when unknown
local MIN_KMH, MAX_KMH = 5, 400

local function save() pcall(jsonWriteFile, SETTINGS, state, true) end
local function loadSettings()
  local ok, s = pcall(jsonReadFile, SETTINGS)
  if ok and type(s) == 'table' then
    state.enabled = s.enabled == true
    state.limit = tonumber(s.limit) or state.limit
    state.units = s.units == 'mph' and 'mph' or 'kmh'
    state.auto = s.auto == true
  end
end

local function sendUI()
  guihooks.trigger('RobinSpeedLimiterState', { enabled = state.enabled, limit = state.limit, units = state.units, limiting = limiting,
    auto = state.auto, roadLimit = roadLimit })
end

-- tell the car you're driving
local function push()
  local veh = getPlayerVehicle and getPlayerVehicle(0)
  if veh then
    veh:queueLuaCommand(string.format(
      'extensions.load("robinLimiter") if extensions.robinLimiter then extensions.robinLimiter.set(%s, %.4f) end',
      tostring(state.enabled), state.limit / 3.6))
  end
  sendUI()
end

local function step() return state.units == 'mph' and 5 * 1.609344 or 5 end
local function clampLimit(v) return math.max(MIN_KMH, math.min(MAX_KMH, v)) end
-- round to whole display units
local function tidy(kmh)
  if state.units == 'mph' then return math.floor(kmh / 1.609344 + 0.5) * 1.609344 end
  return math.floor(kmh + 0.5)
end

function M.toggle() state.enabled = not state.enabled; save(); push() end
function M.setEnabled(on) state.enabled = on and true or false; save(); push() end
function M.up() state.auto = false; state.limit = clampLimit(tidy(state.limit + step())); save(); push() end
function M.down() state.auto = false; state.limit = clampLimit(tidy(state.limit - step())); save(); push() end
function M.setLimit(kmh) kmh = tonumber(kmh); if kmh then state.limit = clampLimit(kmh); save(); push() end end
-- set the limit to the speed you're driving now (rounded to 5) and switch on
function M.setToCurrent()
  local veh = getPlayerVehicle and getPlayerVehicle(0)
  if not veh then return end
  local v = veh:getVelocity()
  local kmh = math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) * 3.6
  local unit = state.units == 'mph' and 1.609344 or 1
  state.limit = clampLimit(math.floor(kmh / unit / 5 + 0.5) * 5 * unit)
  state.enabled = true
  state.auto = false
  save(); push()
end
function M.toggleUnits() state.units = state.units == 'mph' and 'kmh' or 'mph'; state.limit = tidy(state.limit); save(); sendUI() end
function M.requestState() sendUI() end

---------------------------------------------------------------- auto: follow the speed limit of the road
-- The road network of the map (BeamNG.Earth: the real roads) carries a speed limit per road piece. The road under
-- the car is used only when it runs the same way as the car (not a side street at a junction), and a new limit is
-- taken over once it has been seen for about a second.
local AUTO_DT, AUTO_CONFIRM = 0.25, 4      -- check 4x a second; a new limit must be seen 4 times in a row
local autoTimer, candidate, candidateCount = 0, nil, 0

local function roadLimitHere(veh)
  if not (map and map.findClosestRoad and map.getMap) then return nil end
  local pos = veh:getPosition()
  local ok, a, b, d = pcall(map.findClosestRoad, pos, 30)
  if not ok or not a or not b or (tonumber(d) or 99) > 12 then return nil end
  local g = map.getMap()
  local na, nb = g and g.nodes and g.nodes[a], g and g.nodes and g.nodes[b]
  if not (na and nb and na.pos and nb.pos) then return nil end
  -- the road must run along the car (either direction)
  local rx, ry = nb.pos.x - na.pos.x, nb.pos.y - na.pos.y
  local rl = math.sqrt(rx * rx + ry * ry)
  local dir = veh:getDirectionVector()
  local dl = math.sqrt(dir.x * dir.x + dir.y * dir.y)
  if rl < 0.5 or dl < 0.1 or math.abs((rx * dir.x + ry * dir.y) / (rl * dl)) < 0.75 then return nil end
  local l = (na.links and na.links[b]) or (nb.links and nb.links[a])
  if type(l) ~= 'table' then return nil end
  local posted = tonumber(l.posted)
  local ms = (posted and posted ~= 0) and math.abs(posted) or tonumber(l.speedLimit)
  if not ms or ms <= 0 then return nil end
  -- to whole 5s in the units you use (signs are)
  local unit = state.units == 'mph' and 1.609344 or 1
  return math.floor(ms * 3.6 / unit / 5 + 0.5) * 5 * unit
end

function M.toggleAuto()
  state.auto = not state.auto
  candidate, candidateCount = nil, 0
  save(); sendUI()
end

function M.onUpdate(dtReal)
  if not state.auto then return end
  autoTimer = autoTimer + (dtReal or 0)
  if autoTimer < AUTO_DT then return end
  autoTimer = 0
  local veh = getPlayerVehicle and getPlayerVehicle(0)
  if not veh then return end
  local ok, kmh = pcall(roadLimitHere, veh)
  if not ok or not kmh then return end
  if candidate and math.abs(kmh - candidate) < 0.5 then candidateCount = candidateCount + 1
  else candidate, candidateCount = kmh, 1 end
  if candidateCount < AUTO_CONFIRM then return end
  local changed = roadLimit == nil or math.abs(roadLimit - kmh) > 0.5
  roadLimit = kmh
  if math.abs(state.limit - clampLimit(kmh)) > 0.5 then
    state.limit = clampLimit(kmh)
    save(); push()
  elseif changed then
    sendUI()
  end
end

-- from the car: is it holding you back right now
function M.report(limitingNow)
  limitingNow = limitingNow == true
  if limitingNow ~= limiting then limiting = limitingNow; sendUI() end
end

function M.onExtensionLoaded() loadSettings(); push() end
function M.onVehicleSwitched() limiting = false; push() end
function M.onVehicleSpawned(id)
  local veh = getPlayerVehicle and getPlayerVehicle(0)
  if veh and veh:getId() == id then push() end
end
function M.onClientPostStartMission() push() end

return M
