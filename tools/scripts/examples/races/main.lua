-- Street Races: an original example mod in the spirit of the popular PC street racing scripts.
--
-- N opens the menu (change it in `config`; also in the controller's Mods menu). In a car:
--   pick a track, the number of rivals (1-7), the entry fee, then Start: you and your rivals line
--   up on the grid, 3-2-1, go. Drive through every checkpoint (the yellow route shows the way);
--   the HUD shows your position, checkpoint, lap and time.
--   Prizes: 1st takes three times the fee, 2nd one and a half (with three or more racers).
--   Best times are kept per track.
--   Record a track: drive, and Shift + N drops a checkpoint where you are; save it (three slots).
-- Leaving your car for 10 s, or wrecking it, is a DNF.

local Menu = require("menu")
local ui = require("ui")
local R = require("races_shared")

local config = {menu_key = "N", add_mod = "Left Shift", checkpoint_radius = 10.0}
local TRACKS = {
  {id = "downtown", name = "Downtown Sprint", laps = 1, points = {
    {195.0, -934.0, 30.0}, {398.0, -850.0, 29.0}, {401.0, -600.0, 29.0}, {245.0, -560.0, 43.0}, {90.0, -420.0, 41.0},
    {-110.0, -270.0, 45.0}, {-290.0, -180.0, 39.0}, {-470.0, -100.0, 39.0}}},
  {id = "beach", name = "Beach Run", laps = 1, points = {
    {-1630.0, -890.0, 9.0}, {-1440.0, -1020.0, 5.0}, {-1270.0, -1170.0, 5.0}, {-1170.0, -1380.0, 5.0},
    {-1060.0, -1590.0, 5.0}, {-950.0, -1830.0, 19.0}, {-900.0, -2100.0, 9.0}, {-1010.0, -2440.0, 14.0}}},
  {id = "circuit", name = "Mission Row Circuit", laps = 2, points = {
    {200.0, -1000.0, 29.0}, {400.0, -1050.0, 29.0}, {460.0, -900.0, 28.0}, {400.0, -760.0, 29.0},
    {230.0, -740.0, 33.0}, {120.0, -900.0, 30.0}}},
  {id = "eastside", name = "East Side Dash", laps = 1, points = {
    {780.0, -1000.0, 26.0}, {950.0, -980.0, 39.0}, {1150.0, -730.0, 57.0}, {1190.0, -480.0, 66.0},
    {1100.0, -240.0, 69.0}, {950.0, -170.0, 73.0}, {780.0, -50.0, 80.0}}},
}
local RIVAL_CARS = {"BANSHEE", "CARBONIZZARE", "COQUETTE", "FELTZER2", "RAPIDGT", "NINEF", "SURANO", "ELEGY2",
  "SULTAN", "BUFFALO", "DOMINATOR", "PENUMBRA", "FUTO"}
local DRIVERS = {"A_M_Y_STLAT_01", "A_M_Y_SKATER_01", "A_M_Y_HIPSTER_01", "A_F_Y_HIPSTER_02", "A_M_Y_BUSINESS_02"}
local FEES = {0, 500, 2000, 10000}
R.TRACKS, R.config, R.RIVAL_CARS = TRACKS, config, RIVAL_CARS

local setup = {track = 1, rivals = 3, fee = 2}
local race = nil   -- see start_race
R.setup = setup
R.race = function() return race end

local function me() return N.PLAYER_PED_ID() end
local function notify(text)
  N.BEGIN_TEXT_COMMAND_THEFEED_POST("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(text)
  N.END_TEXT_COMMAND_THEFEED_POST_TICKER(false, false)
end
local function beep(name, set) N.PLAY_SOUND_FRONTEND(-1, name, set or "HUD_MINI_GAME_SOUNDSET", true) end
local function driving()
  local p = me()
  if not Nb.IS_PED_IN_ANY_VEHICLE(p, false) then return nil end
  local v = N.GET_VEHICLE_PED_IS_IN(p, false)
  if N.GET_PED_IN_VEHICLE_SEAT(v, -1) ~= p then return nil end
  return v
end
local CHARACTERS = {[0x0D7114C9] = 0, [0x9B22DBAF] = 1, [0x9B810FA2] = 2}
local function cash_stat()
  local c = CHARACTERS[N.GET_ENTITY_MODEL(me()) & 0xFFFFFFFF]
  return c and joaat("SP" .. c .. "_TOTAL_CASH")
end
local function cash()
  local s = cash_stat()
  if not s then return 0 end
  local r = native.ref()
  N.STAT_GET_INT(s, r, -1)
  return r:int()
end
local function add_cash(n) local s = cash_stat() if s then N.STAT_SET_INT(s, cash() + n, true) end end
R.cash, R.add_cash = cash, add_cash
local function load_model(m)
  if not Nb.IS_MODEL_IN_CDIMAGE(m) then return false end
  N.REQUEST_MODEL(m)
  local t0 = game.time()
  while not Nb.HAS_MODEL_LOADED(m) do
    if game.time() - t0 > 5000 then return false end
    wait(0)
  end
  return true
end
local function heading_to(x1, y1, x2, y2) return (math.deg(math.atan(x1 - x2, y2 - y1)) + 360) % 360 end

-- The nearest road point (once the road data around it is loaded: near the player).
local function snap(p)
  if p.snapped then return end
  local pos = native.ref()
  if Nb.GET_CLOSEST_VEHICLE_NODE(p[1], p[2], p[3], pos, 1, 3.0, 0) then
    local x, y, z = pos:vec()
    if (x - p[1]) ^ 2 + (y - p[2]) ^ 2 < 80 * 80 then p[1], p[2], p[3] = x, y, z end
    p.snapped = true
  end
end
R.snap = snap

--- recorded tracks --------------------------------------------------------------------------------

local function load_custom()
  for slot = 1, 3 do
    local line = storage.get("track" .. slot, "")
    local pts = {}
    for x, y, z in line:gmatch("(%-?[%d.]+),(%-?[%d.]+),(%-?[%d.]+)") do pts[#pts + 1] = {tonumber(x), tonumber(y), tonumber(z), snapped = true} end
    TRACKS[4 + slot] = {id = "custom" .. slot, name = "My track " .. slot, laps = 1, points = pts, custom = true}
  end
end
load_custom()
local recording = nil
R.recording = function() return recording end
local function add_point()
  if not recording then return end
  local x, y, z = Nv.GET_ENTITY_COORDS(me(), true)
  recording[#recording + 1] = {x, y, z, snapped = true}
  beep("CHECKPOINT_NORMAL")
  notify(string.format("Checkpoint %d", #recording))
end
R.add_point = add_point
local function save_recording(slot)
  if not recording or #recording < 2 then notify("A track needs two checkpoints or more") return false end
  local parts = {}
  for i, p in ipairs(recording) do parts[i] = string.format("%.1f,%.1f,%.1f", p[1], p[2], p[3]) end
  storage.set("track" .. slot, table.concat(parts, ";"))
  TRACKS[4 + slot].points = recording
  R.saved_track = table.concat(parts, ";")
  recording = nil
  notify("Saved as My track " .. slot)
  return true
end
R.save_recording = save_recording
R.start_recording = function() recording = {} notify("Recording: Shift + N drops a checkpoint") end

--- the race ---------------------------------------------------------------------------------------

local function cleanup()
  if not race then return end
  if race.cp then N.DELETE_CHECKPOINT(race.cp) end
  if race.blip then N.REMOVE_BLIP(native.ref(race.blip)) end
  for _, r in ipairs(race.rivals) do
    if r.blip then N.REMOVE_BLIP(native.ref(r.blip)) end
    if Nb.DOES_ENTITY_EXIST(r.ped) then N.SET_PED_AS_NO_LONGER_NEEDED(native.ref(r.ped)) end
    if Nb.DOES_ENTITY_EXIST(r.car) then N.SET_VEHICLE_AS_NO_LONGER_NEEDED(native.ref(r.car)) end
  end
  if Nb.DOES_ENTITY_EXIST(race.car) then N.FREEZE_ENTITY_POSITION(race.car, false) end
  race = nil
end
R.cleanup = cleanup

-- Checkpoints are numbered from 2 (1 is the start line). A sprint ends at its last point; a lap
-- race ends back at the start line after the last lap.
local function total(rc) return rc.laps == 1 and #rc.points or #rc.points * rc.laps + 1 end
local function point(rc, n) return rc.points[(n - 1) % #rc.points + 1] end

local function show_next()
  if race.cp then N.DELETE_CHECKPOINT(race.cp) race.cp = nil end
  local n = race.next
  if n > total(race) then return end
  local p = point(race, n)
  snap(p)
  local last = n == total(race)
  local q = last and p or point(race, n + 1)
  race.cp = N.CREATE_CHECKPOINT(last and 4 or 0, p[1], p[2], p[3] - 1.0, q[1], q[2], q[3], config.checkpoint_radius,
    255, 200, 40, 160, 0)
  N.SET_CHECKPOINT_CYLINDER_HEIGHT(race.cp, 6.0, 6.0, config.checkpoint_radius)
  if race.blip then N.REMOVE_BLIP(native.ref(race.blip)) end
  race.blip = N.ADD_BLIP_FOR_COORD(p[1], p[2], p[3])
  N.SET_BLIP_COLOUR(race.blip, 5)
  N.SET_BLIP_ROUTE(race.blip, true)
  N.SET_BLIP_ROUTE_COLOUR(race.blip, 5)
  if last then N.SET_BLIP_SPRITE(race.blip, 38) end
end

local function rival_drive(r)
  local p = point(race, r.next)
  if (r.stuck or 0) >= 3 then
    -- Wedged (against a wall, a car or the player): put it back on the road 20 m on, facing the way.
    local x, y, z = Nv.GET_ENTITY_COORDS(r.car, true)
    local dx, dy = p[1] - x, p[2] - y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 1.0 then
      local f = math.min(20.0, d) / d
      local pos, h = native.ref(), native.ref()
      if Nb.GET_CLOSEST_VEHICLE_NODE_WITH_HEADING(x + dx * f, y + dy * f, z, pos, h, 1, 3.0, 0) then
        local nx, ny, nz = pos:vec()
        N.SET_ENTITY_COORDS(r.car, nx, ny, nz, false, false, false, false)
        N.SET_ENTITY_HEADING(r.car, h:float())
        N.SET_VEHICLE_ON_GROUND_PROPERLY(r.car)
      end
    end
    r.stuck = 0
  end
  if (r.stuck or 0) >= 2 then  -- (the long-range route didn't get it moving: drive straight at it)
    N.TASK_VEHICLE_DRIVE_TO_COORD(r.ped, r.car, p[1], p[2], p[3], 40.0, 1, N.GET_ENTITY_MODEL(r.car), 786469, 8.0, 1.0)
  else
    N.TASK_VEHICLE_DRIVE_TO_COORD_LONGRANGE(r.ped, r.car, p[1], p[2], p[3], 60.0, 786469, 8.0)
  end
  r.check_at = game.time() + 3000
end

local function start_race()
  local v = driving()
  if not v then notify("Get in a car to race") return false end
  local t = TRACKS[setup.track]
  if #t.points < 2 then notify("That track has no checkpoints yet") return false end
  local fee = FEES[setup.fee]
  if fee > 0 and cash_stat() and cash() < fee then notify("~r~Not enough money for the entry fee~s~") return false end
  cleanup()
  local pts = {}
  for i, p in ipairs(t.points) do pts[i] = {p[1], p[2], p[3], snapped = p.snapped} end
  -- ("setup" until the grid is ready: the frame update leaves it alone while this waits.)
  race = {track = t, points = pts, laps = t.laps, car = v, rivals = {}, next = 1, fee = fee, stage = "setup",
    finished = {}, out_since = nil}
  -- The grid: behind the start, facing the first checkpoint (the start line is checkpoint 1 of
  -- the list; the race runs from 2, and a lap ends back at 1).
  N.DO_SCREEN_FADE_OUT(400)
  wait(500)
  local s = pts[1]
  N.REQUEST_COLLISION_AT_COORD(s[1], s[2], s[3])
  N.SET_ENTITY_COORDS(v, s[1], s[2], s[3] + 1.0, false, false, false, false)
  local t0 = game.time()
  while game.time() - t0 < 1500 do wait(0) end
  snap(pts[1])
  snap(pts[2])
  local h = heading_to(s[1], s[2], pts[2][1], pts[2][2])
  local fx, fy = -math.sin(math.rad(h)), math.cos(math.rad(h))
  local rx, ry = fy, -fx
  local function slot(i)  -- 0 = the player
    local row, side = math.floor(i / 2), (i % 2 == 0) and -1 or 1
    return s[1] - fx * (6 + row * 8) + rx * side * 2.6, s[2] - fy * (6 + row * 8) + ry * side * 2.6, s[3] + 0.5
  end
  local px, py, pz = slot(0)
  N.SET_ENTITY_COORDS(v, px, py, pz, false, false, false, false)
  N.SET_ENTITY_HEADING(v, h)
  N.SET_VEHICLE_ON_GROUND_PROPERLY(v)
  N.FREEZE_ENTITY_POSITION(v, true)
  local driver_model = joaat(DRIVERS[1])
  for i = 1, setup.rivals do
    local model = joaat(RIVAL_CARS[math.random(#RIVAL_CARS)])
    if not load_model(model) then model = joaat("BANSHEE") load_model(model) end
    driver_model = joaat(DRIVERS[math.random(#DRIVERS)])
    load_model(driver_model)
    local x, y, z = slot(i)
    local car = N.CREATE_VEHICLE(model, x, y, z, h, false, false)
    if car ~= 0 then
      N.SET_VEHICLE_ON_GROUND_PROPERLY(car)
      N.FREEZE_ENTITY_POSITION(car, true)
      N.SET_VEHICLE_IS_RACING(car, true)
      N.SET_VEHICLE_COLOURS(car, math.random(0, 150), math.random(0, 150))
      local ped = N.CREATE_PED_INSIDE_VEHICLE(car, 4, driver_model, -1, false, false)
      N.SET_DRIVER_ABILITY(ped, 1.0)
      N.SET_DRIVER_AGGRESSIVENESS(ped, 0.8)
      N.SET_DRIVER_RACING_MODIFIER(ped, 1.0)
      N.SET_BLOCKING_OF_NON_TEMPORARY_EVENTS(ped, true)
      N.SET_PED_KEEP_TASK(ped, true)
      local blip = N.ADD_BLIP_FOR_ENTITY(car)
      N.SET_BLIP_COLOUR(blip, 1)
      N.SET_BLIP_SCALE(blip, 0.7)
      race.rivals[#race.rivals + 1] = {car = car, ped = ped, blip = blip, next = 2, done = false, name = "Racer " .. i}
    end
    N.SET_MODEL_AS_NO_LONGER_NEEDED(model)
  end
  N.SET_MODEL_AS_NO_LONGER_NEEDED(driver_model)
  if fee > 0 then add_cash(-fee) end
  race.next = 2
  show_next()
  N.DO_SCREEN_FADE_IN(400)
  race.go_at = game.time() + 4000
  race.stage = "grid"
  return true
end
R.start_race = start_race

local function racers() return #race.rivals + 1 end

local function progress_of(next_n, car)
  if not Nb.DOES_ENTITY_EXIST(car) then return -1e9 end
  local p = point(race, math.min(next_n, total(race) + 1))
  local x, y = Nv.GET_ENTITY_COORDS(car, true)
  return next_n * 1e6 - math.sqrt((x - p[1]) ^ 2 + (y - p[2]) ^ 2)
end
local function position()
  if race.player_place then return race.player_place end
  local mine, place = progress_of(race.next, race.car), 1 + #race.finished
  for _, r in ipairs(race.rivals) do
    if not r.done and progress_of(r.next, r.car) > mine then place = place + 1 end
  end
  return place
end
R.position = function() return race and position() end

local function finish(dnf)
  local place = nil
  if not dnf then place = #race.finished + 1 end
  race.player_place = place
  local elapsed = (game.time() - race.started) / 1000.0
  local msg
  if not place then
    msg = "~r~DNF~s~"
  else
    msg = string.format("Finished %d of %d in %.2f s", place, racers(), elapsed)
    local key = "best." .. race.track.id
    local best = storage.get(key, 0)
    if best == 0 or elapsed < best then
      storage.set(key, elapsed)
      R.last_best = elapsed
      msg = msg .. "  ~y~new best time~s~"
    end
    local prize = 0
    if race.fee > 0 then
      if place == 1 then prize = race.fee * 3 elseif place == 2 and racers() >= 3 then prize = math.floor(race.fee * 1.5) end
    end
    if prize > 0 then add_cash(prize) msg = msg .. string.format("  ~g~+$%d~s~", prize) end
    R.last_prize = prize
  end
  beep(place == 1 and "RACE_PLACED" or "CHECKPOINT_PERFECT", place == 1 and "HUD_AWARDS" or "HUD_MINI_GAME_SOUNDSET")
  notify(msg)
  R.last_result = {place = place, time = elapsed}
  -- Rivals drive on and are released.
  for _, r in ipairs(race.rivals) do
    if Nb.DOES_ENTITY_EXIST(r.ped) then N.TASK_VEHICLE_DRIVE_WANDER(r.ped, r.car, 20.0, 786603) end
  end
  cleanup()
end

local function update()
  if not race or race.stage == "setup" then return end
  local t = game.time()
  local car = race.car
  if not Nb.DOES_ENTITY_EXIST(car) or Nb.IS_ENTITY_DEAD(car) or Nb.IS_ENTITY_DEAD(me()) then finish(true) return end
  if race.stage == "grid" then
    local left = math.ceil((race.go_at - t) / 1000)
    if left ~= race.shown and left >= 1 and left <= 3 then race.shown = left beep("3_2_1", "HUD_MINI_GAME_SOUNDSET") end
    ui.text(left > 0 and tostring(math.min(left, 3)) or "GO", 0.5, 0.35, {centre = true, scale = 1.6, outline = true})
    if t >= race.go_at then
      race.stage, race.started = "racing", t
      beep("GO", "HUD_MINI_GAME_SOUNDSET")
      N.FREEZE_ENTITY_POSITION(car, false)
      for _, r in ipairs(race.rivals) do
        N.FREEZE_ENTITY_POSITION(r.car, false)
        N.SET_VEHICLE_ENGINE_ON(r.car, true, true, false)
        rival_drive(r)
      end
    end
    return
  end
  -- Out of the car too long: DNF.
  if not Nb.IS_PED_IN_VEHICLE(me(), car, false) then
    race.out_since = race.out_since or t
    if t - race.out_since > 10000 then finish(true) return end
  else
    race.out_since = nil
  end
  -- The player's checkpoint.
  local x, y, z = Nv.GET_ENTITY_COORDS(car, true)
  local p = point(race, race.next)
  if not p.snapped and (x - p[1]) ^ 2 + (y - p[2]) ^ 2 < 400 * 400 then snap(p) show_next() end
  if (x - p[1]) ^ 2 + (y - p[2]) ^ 2 < config.checkpoint_radius ^ 2 and math.abs(z - p[3]) < 8 then
    if race.next == total(race) then
      race.next = race.next + 1
      finish(false)
      return
    end
    race.next = race.next + 1
    beep("CHECKPOINT_NORMAL")
    show_next()
  end
  -- Rivals.
  for _, r in ipairs(race.rivals) do
    if not r.done and Nb.DOES_ENTITY_EXIST(r.car) and not Nb.IS_ENTITY_DEAD(r.car) then
      local rp = point(race, r.next)
      local rx, ry = Nv.GET_ENTITY_COORDS(r.car, true)
      if t > (r.check_at or 0) then
        -- Stuck (blocked on the grid, or no route yet)? Ask again; after two tries, drive straight.
        if Nf.GET_ENTITY_SPEED(r.car) < 2.0 then r.stuck = (r.stuck or 0) + 1 rival_drive(r)
        else r.stuck, r.check_at = 0, t + 3000 end
      end
      if (rx - rp[1]) ^ 2 + (ry - rp[2]) ^ 2 < 18 * 18 then
        r.stuck = 0
        r.next = r.next + 1
        if r.next > total(race) then
          r.done = true
          race.finished[#race.finished + 1] = r
          N.TASK_VEHICLE_DRIVE_WANDER(r.ped, r.car, 20.0, 786603)
        else
          rival_drive(r)
        end
      end
    end
  end
  -- HUD.
  local elapsed = (t - race.started) / 1000.0
  local cps = #race.points
  local lap = math.min(race.laps, math.floor((race.next - 2) / cps) + 1)
  ui.text(string.format("POS %d/%d", position(), racers()), 0.86, 0.70, {scale = 0.6, outline = true})
  ui.text(string.format("CHECKPOINT %d/%d", race.next - 1, total(race) - 1), 0.86, 0.75, {scale = 0.35, outline = true})
  if race.laps > 1 then ui.text(string.format("LAP %d/%d", lap, race.laps), 0.86, 0.78, {scale = 0.35, outline = true}) end
  ui.text(string.format("%d:%05.2f", math.floor(elapsed / 60), elapsed % 60), 0.86, 0.81, {scale = 0.45, outline = true})
end

--- menu -------------------------------------------------------------------------------------------

local main = Menu.new("Street Races", "IN A CAR")
local names = {}
local function track_names()
  for i, t in ipairs(TRACKS) do
    local best = storage.get("best." .. t.id, 0)
    names[i] = t.name .. (best > 0 and string.format("  (best %.1f s)", best) or "")
  end
  return names
end
main:List("Track", track_names(), setup.track, function(_, i) setup.track = i end)
main:List("Rivals", {"1", "2", "3", "4", "5", "6", "7"}, setup.rivals, function(_, i) setup.rivals = i end)
main:List("Entry fee", {"Free", "$500", "$2000", "$10000"}, setup.fee, function(_, i) setup.fee = i end)
main:Action("Start the race", function() Menu.Close() start_race() end)
main:Action("Quit the race", function() if race then finish(true) end end)
local rec = Menu.new("Record a track", "SHIFT + N: CHECKPOINT")
rec:Action("Start recording", R.start_recording)
rec:Action("Drop a checkpoint here", add_point)
for slot = 1, 3 do rec:Action("Save as My track " .. slot, function() save_recording(slot) track_names() end) end
main:Submenu("Record a track", rec)
R.menus = {main = main, record = rec}

function on_stop() cleanup() end

function tick()
  if recording and key.down(config.add_mod) and key.pressed(config.menu_key) then
    add_point()
  else
    Menu.Update(config.menu_key, main)
  end
  local ok, err = pcall(update)
  if not ok then log("race failed: " .. tostring(err)) cleanup() end
end

log("Street Races loaded: " .. config.menu_key .. " opens the menu")
