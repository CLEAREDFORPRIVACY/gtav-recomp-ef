-- Robberies: an original example mod in the spirit of the popular PC robbery scripts. (The
-- game's own convenience store holdups stay as they are.)
--
--   Banks       walk into a bank branch (the blips) with a gun out: aim at a teller and keep the
--               room covered while the bags fill (bar at the bottom). The alarm goes off at once.
--               The money is yours when you lose the police; die or get caught and it's gone.
--   ATMs        stand at an ATM, M menu -> Crack this ATM: 10 s of work, cash, maybe a witness.
--   Mugging     aim at someone close: they put their hands up and hand over their wallet.
--   Cash trucks M menu -> Find a cash truck: one drives nearby (blip). Stop it, deal with the
--               guards, and break into the back. Police come; lose them to keep it.
-- Each bank and ATM can be hit again after a while. M opens the menu (change it in `config`;
-- also in the controller's Mods menu).

local Menu = require("menu")
local ui = require("ui")
local R = require("robbery_shared")

local config = {
  menu_key = "M", bank_seconds = 30, atm_seconds = 10, truck_seconds = 8, mug_range = 7.0,
  bank_cooldown_minutes = 20, atm_cooldown_minutes = 10,
}
local BANKS = {
  {"Fleeca, Legion Square", 147.0, -1044.0, 29.4}, {"Fleeca, Hawick", 311.0, -282.0, 54.2},
  {"Fleeca, Burton", -351.0, -49.0, 49.0}, {"Fleeca, Rockford Hills", -1212.0, -330.0, 37.8},
  {"Fleeca, Banham Canyon", -2962.6, 482.6, 15.7}, {"Fleeca, Route 68", 1175.0, 2706.0, 38.1},
  {"Blaine County Savings, Paleto", -104.0, 6477.0, 31.6},
}
local ATMS = {"prop_atm_01", "prop_atm_02", "prop_atm_03", "prop_fleeca_atm"}
local TELLERS = {"A_F_Y_BUSINESS_01", "A_M_Y_BUSINESS_01", "A_F_M_BUSINESS_02"}
R.config, R.BANKS, R.ATMS, R.TELLERS = config, BANKS, ATMS, TELLERS

local function me() return N.PLAYER_PED_ID() end
local function player() return N.PLAYER_ID() end
local function notify(text)
  N.BEGIN_TEXT_COMMAND_THEFEED_POST("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(text)
  N.END_TEXT_COMMAND_THEFEED_POST_TICKER(false, false)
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
local function pay(n, why)
  local s = cash_stat()
  if s then N.STAT_SET_INT(s, cash() + n, true) end
  N.PLAY_SOUND_FRONTEND(-1, "PICK_UP", "HUD_FRONTEND_DEFAULT_SOUNDSET", true)
  notify(string.format("%s: ~g~$%d~s~", why, n))
end
R.cash = cash
local function wanted(level)
  if N.GET_PLAYER_WANTED_LEVEL(player()) < level then
    N.SET_PLAYER_WANTED_LEVEL(player(), level, false)
    N.SET_PLAYER_WANTED_LEVEL_NOW(player(), false)
  end
end
local function load_model(m)
  N.REQUEST_MODEL(m)
  local t0 = game.time()
  while not Nb.HAS_MODEL_LOADED(m) do
    if game.time() - t0 > 5000 then return false end
    wait(0)
  end
  return true
end
local function dist2(x1, y1, x2, y2) return (x1 - x2) ^ 2 + (y1 - y2) ^ 2 end

-- Cooldowns, in game time ms (real time), kept for the session.
local cooldown = {}
local function cooling(id) return cooldown[id] and game.time() < cooldown[id] end

--- hot money: paid when the police are lost ------------------------------------------------------

local hot = 0
R.hot = function() return hot end
local function take_hot(n, why)
  hot = hot + n
  notify(string.format("%s: $%d. ~y~Lose the police to keep it.~s~", why, n))
end

--- mugging ----------------------------------------------------------------------------------------

local mugged = {}  -- ped -> true
local function mug(ped)
  if mugged[ped] or Nb.IS_PED_A_PLAYER(ped) or Nb.IS_ENTITY_DEAD(ped) or not Nb.IS_PED_HUMAN(ped) then return false end
  if Nb.IS_PED_IN_ANY_VEHICLE(ped, false) then return false end
  mugged[ped] = true
  N.SET_BLOCKING_OF_NON_TEMPORARY_EVENTS(ped, true)
  N.CLEAR_PED_TASKS(ped)
  N.TASK_HANDS_UP(ped, 3000, me(), -1, false)
  local t0 = game.time()
  while game.time() - t0 < 2500 do wait(0) end
  if Nb.IS_ENTITY_DEAD(ped) then return false end
  pay(math.random(20, 220), "Wallet")
  N.SET_BLOCKING_OF_NON_TEMPORARY_EVENTS(ped, false)
  N.TASK_SMART_FLEE_PED(ped, me(), 200.0, -1, false, false)
  if math.random() < 0.3 then wanted(1) end
  return true
end
R.mug = mug

--- ATMs -------------------------------------------------------------------------------------------

local function atm_here()
  local x, y, z = Nv.GET_ENTITY_COORDS(me(), true)
  for _, m in ipairs(ATMS) do
    local o = N.GET_CLOSEST_OBJECT_OF_TYPE(x, y, z, 2.0, joaat(m), false, false, false)
    if o ~= 0 then return o end
  end
  return nil
end
R.atm_here = atm_here

local job = nil  -- the job in progress: {kind, ends, ...}
R.job = function() return job end

local function crack_atm()
  local atm = atm_here()
  if not atm then notify("Stand at an ATM") return false end
  local ax, ay = Nv.GET_ENTITY_COORDS(atm, true)
  local id = string.format("atm%.0f,%.0f", ax, ay)
  if cooling(id) then notify("This ATM is empty for now") return false end
  job = {kind = "atm", id = id, started = game.time(), ends = game.time() + config.atm_seconds * 1000, x = ax, y = ay}
  N.TASK_START_SCENARIO_IN_PLACE(me(), "WORLD_HUMAN_HAMMERING", 0, true)
  return true
end
R.crack_atm = crack_atm

--- banks ------------------------------------------------------------------------------------------

local function bank_here()
  local x, y, z = Nv.GET_ENTITY_COORDS(me(), true)
  for i, b in ipairs(BANKS) do
    if dist2(x, y, b[2], b[3]) < 15 * 15 and math.abs(z - b[4]) < 6 then return i end
  end
  return nil
end
R.bank_here = bank_here

local function start_bank(i)
  local b = BANKS[i]
  if cooling("bank" .. i) then notify(b[1] .. " has nothing left in the drawers yet") return false end
  if job then return false end
  -- Tellers: whoever works there, and staff of ours if nobody does.
  local tellers = {}
  local x, y, z = Nv.GET_ENTITY_COORDS(me(), true)
  for _, ped in ipairs(world.peds()) do
    if ped ~= me() and Nb.IS_PED_HUMAN(ped) and not Nb.IS_ENTITY_DEAD(ped) then
      local px, py = Nv.GET_ENTITY_COORDS(ped, true)
      if dist2(px, py, b[2], b[3]) < 14 * 14 then tellers[#tellers + 1] = ped end
    end
  end
  local ours = {}
  if #tellers == 0 then
    for k = 1, 2 do
      local m = joaat(TELLERS[k])
      if load_model(m) then
        local ped = N.CREATE_PED(4, m, b[2] + k * 1.5 - 2.0, b[3] + 1.0, b[4], 0.0, false, false)
        N.SET_MODEL_AS_NO_LONGER_NEEDED(m)
        if ped ~= 0 then tellers[#tellers + 1], ours[#ours + 1] = ped, ped end
      end
    end
  end
  for _, ped in ipairs(tellers) do
    N.SET_BLOCKING_OF_NON_TEMPORARY_EVENTS(ped, true)
    N.CLEAR_PED_TASKS(ped)
    N.TASK_HANDS_UP(ped, config.bank_seconds * 1000 + 5000, me(), -1, false)
  end
  job = {kind = "bank", id = "bank" .. i, bank = i, started = game.time(), ends = game.time() + config.bank_seconds * 1000,
    x = b[2], y = b[3], tellers = tellers, ours = ours, loot = math.random(25, 60) * 1000}
  wanted(3)
  notify("~r~The alarm is ringing.~s~ Keep the room covered while the bags fill.")
  return true
end
R.start_bank = start_bank

--- cash trucks ------------------------------------------------------------------------------------

local truck = nil  -- {vehicle, guards, blip}
R.truck = function() return truck end
local function release_truck()
  if not truck then return end
  if truck.blip then N.REMOVE_BLIP(native.ref(truck.blip)) end
  for _, g in ipairs(truck.guards) do if Nb.DOES_ENTITY_EXIST(g) then N.SET_PED_AS_NO_LONGER_NEEDED(native.ref(g)) end end
  if Nb.DOES_ENTITY_EXIST(truck.vehicle) then N.SET_VEHICLE_AS_NO_LONGER_NEEDED(native.ref(truck.vehicle)) end
  truck = nil
end
local function find_truck()
  release_truck()
  local model, guard = joaat("STOCKADE"), joaat("S_M_M_SECURITY_01")
  if not load_model(model) or not load_model(guard) then notify("No cash trucks today") return nil end
  local px, py, pz = Nv.GET_ENTITY_COORDS(me(), true)
  local a = math.random() * 2 * math.pi
  local pos, h = native.ref(), native.ref()
  local x, y, z = px + math.cos(a) * 250, py + math.sin(a) * 250, pz
  if Nb.GET_CLOSEST_VEHICLE_NODE_WITH_HEADING(x, y, z, pos, h, 1, 3.0, 0) then x, y, z = pos:vec() end
  local v = N.CREATE_VEHICLE(model, x, y, z, h:float(), false, false)
  local guards = {}
  for seat = -1, 0 do
    local g = N.CREATE_PED_INSIDE_VEHICLE(v, 4, guard, seat, false, false)
    N.GIVE_WEAPON_TO_PED(g, joaat("WEAPON_PISTOL"), 120, false, true)
    N.SET_PED_COMBAT_ATTRIBUTES(g, 46, true)
    guards[#guards + 1] = g
  end
  N.SET_MODEL_AS_NO_LONGER_NEEDED(model)
  N.SET_MODEL_AS_NO_LONGER_NEEDED(guard)
  N.TASK_VEHICLE_DRIVE_WANDER(guards[1], v, 14.0, 786603)
  local blip = N.ADD_BLIP_FOR_ENTITY(v)
  N.SET_BLIP_SPRITE(blip, 67)
  N.SET_BLIP_COLOUR(blip, 2)
  truck = {vehicle = v, guards = guards, blip = blip, loot = math.random(8, 20) * 1000}
  notify("A cash truck is on the move nearby (green). Stop it.")
  return v
end
R.find_truck = find_truck

local function at_truck_back()
  if not truck or not Nb.DOES_ENTITY_EXIST(truck.vehicle) then return false end
  local x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(truck.vehicle, 0.0, -4.2, 0.0)
  local px, py = Nv.GET_ENTITY_COORDS(me(), true)
  return dist2(x, y, px, py) < 2.5 * 2.5 and Nf.GET_ENTITY_SPEED(truck.vehicle) < 1.0
end
R.at_truck_back = at_truck_back
local function break_in()
  if not at_truck_back() then notify("Stop the truck and stand at its back doors") return false end
  for _, g in ipairs(truck.guards) do
    if Nb.DOES_ENTITY_EXIST(g) and not Nb.IS_ENTITY_DEAD(g) and Nb.IS_PED_IN_VEHICLE(g, truck.vehicle, false) then
      N.TASK_LEAVE_VEHICLE(g, truck.vehicle, 0)
      N.TASK_COMBAT_PED(g, me(), 0, 16)
    end
  end
  job = {kind = "truck", started = game.time(), ends = game.time() + config.truck_seconds * 1000}
  wanted(2)
  return true
end
R.break_in = break_in

--- the job in progress ----------------------------------------------------------------------------

local function end_job(ok)
  local j = job
  job = nil
  if not j then return end
  if j.kind == "atm" then
    N.CLEAR_PED_TASKS(me())
    if ok then
      cooldown[j.id] = game.time() + config.atm_cooldown_minutes * 60000
      pay(math.random(200, 900), "ATM")
      if math.random() < 0.5 then wanted(1) end
    end
  elseif j.kind == "bank" then
    for _, ped in ipairs(j.tellers) do
      if Nb.DOES_ENTITY_EXIST(ped) then
        N.SET_BLOCKING_OF_NON_TEMPORARY_EVENTS(ped, false)
        N.TASK_COWER(ped, -1)
      end
    end
    for _, ped in ipairs(j.ours) do if Nb.DOES_ENTITY_EXIST(ped) then N.SET_PED_AS_NO_LONGER_NEEDED(native.ref(ped)) end end
    if ok then
      cooldown[j.id] = game.time() + config.bank_cooldown_minutes * 60000
      take_hot(j.loot, BANKS[j.bank][1])
    else
      notify("The job is off")
    end
  elseif j.kind == "truck" then
    if ok and truck then
      N.SET_VEHICLE_DOOR_OPEN(truck.vehicle, 2, false, false)
      N.SET_VEHICLE_DOOR_OPEN(truck.vehicle, 3, false, false)
      take_hot(truck.loot, "Cash truck")
      release_truck()
    end
  end
end
R.end_job = end_job

local function job_update()
  local t = game.time()
  local p = me()
  if Nb.IS_ENTITY_DEAD(p) then end_job(false) return end
  local px, py = Nv.GET_ENTITY_COORDS(p, true)
  local frac = math.min(1.0, (t - job.started) / (job.ends - job.started))
  if job.kind == "atm" then
    if dist2(px, py, job.x, job.y) > 3 * 3 then notify("You walked away from the ATM") end_job(false) return end
    ui.bar("CRACKING THE ATM", frac, 0.425, 0.90)
  elseif job.kind == "bank" then
    if dist2(px, py, job.x, job.y) > 25 * 25 then end_job(false) return end
    ui.bar("FILLING THE BAGS", frac, 0.425, 0.90)
    -- Tellers with nobody covering them stop cooperating (only after a grace period).
    if t - job.started > 4000 and not Nb.IS_PLAYER_FREE_AIMING(player()) and not R.test_covering then
      job.uncovered = (job.uncovered or 0) + Nf.GET_FRAME_TIME()
      if job.uncovered > 6.0 then notify("~r~You lost control of the room~s~") end_job(false) return end
      ui.text("Keep the room covered (aim)", 0.5, 0.86, {centre = true, scale = 0.35, outline = true})
    end
  elseif job.kind == "truck" then
    if not at_truck_back() then notify("You left the back doors") end_job(false) return end
    ui.bar("BREAKING IN", frac, 0.425, 0.90)
  end
  if t >= job.ends then end_job(true) end
end

local function update()
  local p, pl = me(), player()
  if job then job_update() end
  -- Hot money: kept when the police are lost, gone on death or arrest.
  if hot > 0 then
    if Nb.IS_ENTITY_DEAD(p) or Nb.IS_PLAYER_BEING_ARRESTED(pl, true) then
      notify("~r~The money is gone~s~")
      hot = 0
    elseif N.GET_PLAYER_WANTED_LEVEL(pl) == 0 then
      pay(hot, "You got away with it")
      hot = 0
    else
      ui.text(string.format("$%d  lose the police", hot), 0.86, 0.75, {scale = 0.4, outline = true, colour = {255, 210, 60, 255}})
    end
  end
  -- Aiming at someone: a bank teller starts a bank job; anyone else close is mugged.
  if not job and Nb.IS_PLAYER_FREE_AIMING(pl) then
    local e = native.ref()
    if Nb.GET_ENTITY_PLAYER_IS_FREE_AIMING_AT(pl, e) and Nb.IS_ENTITY_A_PED(e:int()) then
      local ped = e:int()
      local bank = bank_here()
      if bank and not cooling("bank" .. bank) then
        start_bank(bank)
      else
        local x, y = Nv.GET_ENTITY_COORDS(ped, true)
        local px, py = Nv.GET_ENTITY_COORDS(p, true)
        if dist2(x, y, px, py) < config.mug_range ^ 2 and not mugged[ped] then mug(ped) end
      end
    end
  end
  if truck and not job then
    if not Nb.DOES_ENTITY_EXIST(truck.vehicle) then release_truck()
    elseif Nb.IS_ENTITY_DEAD(truck.vehicle) then notify("The truck burned, and the cash with it") release_truck() end
  end
end

--- menu and blips ---------------------------------------------------------------------------------

local main = Menu.new("Robberies", "BANKS, ATMS, TRUCKS")
main:Action("Crack this ATM", function() Menu.Close() crack_atm() end)
main:Action("Find a cash truck", find_truck)
main:Action("Break into the truck", function() Menu.Close() break_in() end)
main:Action("Give up the job in progress", function() end_job(false) end)
R.menus = {main = main}

local blips = {}
for _, b in ipairs(BANKS) do
  local bl = N.ADD_BLIP_FOR_COORD(b[2], b[3], b[4])
  N.SET_BLIP_SPRITE(bl, 108)
  N.SET_BLIP_COLOUR(bl, 2)
  N.SET_BLIP_AS_SHORT_RANGE(bl, true)
  N.BEGIN_TEXT_COMMAND_SET_BLIP_NAME("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME("Bank (robbery)")
  N.END_TEXT_COMMAND_SET_BLIP_NAME(bl)
  blips[#blips + 1] = bl
end

function on_stop()
  if job then end_job(false) end
  release_truck()
  for _, bl in ipairs(blips) do N.REMOVE_BLIP(native.ref(bl)) end
end

function tick()
  local ok, err = pcall(update)
  if not ok then log("update failed: " .. tostring(err)) end
  Menu.Update(config.menu_key, main)
end

log("Robberies loaded: " .. config.menu_key .. " opens the menu")
