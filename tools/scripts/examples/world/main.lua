-- World Control: an original example mod in the spirit of the popular PC weather and world
-- scripts.
--
-- F8 opens the menu (change it in `config` below; it is also in the controller's Mods menu):
--   Weather       any of the game's weather types, changed at once or blended over 15 s; "Game"
--                 gives it back to the game
--   Time          set the hour; freeze it; run it faster; or sync it to this computer's clock
--   Traffic       vehicle, parked car and pedestrian density, from none to normal
--   Blackout      the city's lights go out
--   Riots         everyone fights everyone
--   Wind, gravity
-- Every setting is remembered and applied again at the next start. Turning the mod off (Mods
-- page) gives the game its weather, clock, lights and gravity back.

local Menu = require("menu")
local W = require("world_shared")

local config = {menu_key = "F8"}
local WEATHERS = {"Game", "EXTRASUNNY", "CLEAR", "CLOUDS", "SMOG", "FOGGY", "OVERCAST", "RAIN", "THUNDER", "CLEARING",
  "NEUTRAL", "SNOW", "BLIZZARD", "SNOWLIGHT"}
local WEATHER_NAMES = {"Game's own", "Extra sunny", "Clear", "Clouds", "Smog", "Foggy", "Overcast", "Rain", "Thunder",
  "Clearing", "Neutral", "Snow", "Blizzard", "Light snow"}
local DENSITIES = {0.0, 0.25, 0.5, 0.75, 1.0}
local DENSITY_NAMES = {"None", "25%", "50%", "75%", "Normal"}
local TIME_MODES = {"Game", "Frozen", "Fast (x4)", "Very fast (x15)", "This computer's clock"}
local GRAVITY_NAMES = {"Normal", "Low", "Very low", "None"}
local WIND_NAMES = {"Game", "Calm", "Breeze", "Windy", "Storm"}
local WIND_SPEEDS = {nil, 0.0, 3.0, 8.0, 12.0}

local s = {
  weather = storage.get("weather", 1), blend = storage.get("blend", true), time_mode = storage.get("time_mode", 1),
  hour = storage.get("hour", -1), traffic = storage.get("traffic", 5), parked = storage.get("parked", 5),
  peds = storage.get("peds", 5), blackout = storage.get("blackout", false), riots = storage.get("riots", false),
  wind = storage.get("wind", 1), gravity = storage.get("gravity", 1),
}
W.settings, W.config, W.WEATHERS = s, config, WEATHERS
local frozen_at = nil   -- {h, m, s} while the clock is frozen
local fast_carry = 0.0

local function set(key, value) s[key] = value storage.set(key, value) end

--- applying -------------------------------------------------------------------------------------

local function apply_weather(instant)
  if s.weather == 1 then
    N.CLEAR_OVERRIDE_WEATHER()
    N.CLEAR_WEATHER_TYPE_PERSIST()
    return
  end
  local w = WEATHERS[s.weather]
  if s.blend and not instant then
    N.SET_WEATHER_TYPE_OVERTIME_PERSIST(w, 15.0)
  else
    N.SET_WEATHER_TYPE_NOW_PERSIST(w)
    N.SET_WEATHER_TYPE_NOW(w)
  end
  N.SET_OVERRIDE_WEATHER(w)
end
local function apply_world()
  N.SET_ARTIFICIAL_LIGHTS_STATE(s.blackout)
  N.SET_RIOT_MODE_ENABLED(s.riots)
  N.SET_GRAVITY_LEVEL(s.gravity - 1)
  if WIND_SPEEDS[s.wind] then N.SET_WIND_SPEED(WIND_SPEEDS[s.wind]) end
end
local function local_time()
  local y, mo, d, h, mi, se = native.ref(), native.ref(), native.ref(), native.ref(), native.ref(), native.ref()
  N.GET_LOCAL_TIME(y, mo, d, h, mi, se)
  return h:int(), mi:int(), se:int()
end
W.local_time = local_time

local function set_time_mode(i)
  set("time_mode", i)
  frozen_at = nil
  N.PAUSE_CLOCK(false)
  if i == 2 then frozen_at = {N.GET_CLOCK_HOURS(), N.GET_CLOCK_MINUTES(), 0} N.PAUSE_CLOCK(true) end
end
W.set_time_mode = set_time_mode
local function set_hour(h)
  set("hour", h)
  N.SET_CLOCK_TIME(h, 0, 0)
  if frozen_at then frozen_at = {h, 0, 0} end
end
W.set_hour = set_hour

--- menu -------------------------------------------------------------------------------------------

local main = Menu.new("World Control", "WEATHER, TIME, TRAFFIC")
local items = {}
items.weather = main:List("Weather", WEATHER_NAMES, s.weather, function(_, i) set("weather", i) apply_weather(false) end)
main:Toggle("Blend into new weather (15 s)", s.blend, function(v) set("blend", v) end)
local hours = {}
for h = 0, 23 do hours[#hours + 1] = string.format("%02d:00", h) end
main:List("Set the time", hours, math.max(1, s.hour + 1), function(_, i) set_hour(i - 1) end)
items.time_mode = main:List("Clock", TIME_MODES, s.time_mode, function(_, i) set_time_mode(i) end)
items.traffic = main:List("Traffic", DENSITY_NAMES, s.traffic, function(_, i) set("traffic", i) end)
items.parked = main:List("Parked cars", DENSITY_NAMES, s.parked, function(_, i) set("parked", i) end)
items.peds = main:List("Pedestrians", DENSITY_NAMES, s.peds, function(_, i) set("peds", i) end)
items.blackout = main:Toggle("Blackout", s.blackout, function(v) set("blackout", v) apply_world() end)
items.riots = main:Toggle("Riots", s.riots, function(v) set("riots", v) apply_world() end)
items.wind = main:List("Wind", WIND_NAMES, s.wind, function(_, i) set("wind", i) apply_world() end)
items.gravity = main:List("Gravity", GRAVITY_NAMES, s.gravity, function(_, i) set("gravity", i) apply_world() end)
local DEFAULTS = {weather = 1, time_mode = 1, traffic = 5, parked = 5, peds = 5, blackout = false, riots = false,
  wind = 1, gravity = 1}
local function reset()
  for k, v in pairs(DEFAULTS) do
    set(k, v)
    if type(v) == "boolean" then items[k].value = v else items[k].index = v end
  end
  set_time_mode(1)
  apply_weather(true)
  apply_world()
end
W.reset = reset
main:Action("Everything back to the game's", reset)
W.menus = {main = main}

--- every frame ------------------------------------------------------------------------------------

local function update()
  -- Density has to be set every frame.
  local t, p, pk = DENSITIES[s.traffic], DENSITIES[s.peds], DENSITIES[s.parked]
  if t < 1.0 then
    N.SET_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME(t)
    N.SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME(t)
  end
  if pk < 1.0 then N.SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME(pk) end
  if p < 1.0 then
    N.SET_PED_DENSITY_MULTIPLIER_THIS_FRAME(p)
    N.SET_SCENARIO_PED_DENSITY_MULTIPLIER_THIS_FRAME(p, p)
  end
  -- The clock.
  if s.time_mode == 2 and frozen_at then
    N.SET_CLOCK_TIME(frozen_at[1], frozen_at[2], frozen_at[3])  -- (missions unpause it)
  elseif s.time_mode == 3 or s.time_mode == 4 then
    -- The game's minute is 2 real seconds; add the extra minutes.
    fast_carry = fast_carry + Nf.GET_FRAME_TIME() * (s.time_mode == 3 and 3 or 14) / 2.0
    if fast_carry >= 1.0 then
      local m = math.floor(fast_carry)
      fast_carry = fast_carry - m
      N.ADD_TO_CLOCK_TIME(0, m, 0)
    end
  elseif s.time_mode == 5 then
    N.SET_CLOCK_TIME(local_time())
  end
end

function on_stop()
  N.PAUSE_CLOCK(false)
  N.CLEAR_OVERRIDE_WEATHER()
  N.CLEAR_WEATHER_TYPE_PERSIST()
  N.SET_ARTIFICIAL_LIGHTS_STATE(false)
  N.SET_RIOT_MODE_ENABLED(false)
  N.SET_GRAVITY_LEVEL(0)
end

-- Saved settings, applied once the game has loaded.
while Nb.IS_PLAYER_SWITCH_IN_PROGRESS() or not Nb.IS_SCREEN_FADED_IN() do wait(500) end
if s.weather ~= 1 then apply_weather(true) end
if s.time_mode == 2 then set_time_mode(2) end
apply_world()

function tick()
  local ok, err = pcall(update)
  if not ok then log("update failed: " .. tostring(err)) end
  Menu.Update(config.menu_key, main)
end

log("World Control loaded: " .. config.menu_key .. " opens the menu")
