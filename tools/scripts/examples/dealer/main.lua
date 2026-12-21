-- Car Dealer: an original example mod in the spirit of the popular PC dealership and garage
-- scripts.
--
-- F11 opens the menu (change it in `config`; also in the controller's Mods menu):
--   Showroom (at the dealership in Pillbox Hill, the yellow car blip): pick a class and a car,
--     test drive it for a minute, or buy it: it waits outside with your plate.
--   Sell this car: at the dealership, in the driver's seat: 40% of its price (cars not on the
--     list: by class).
--   Garage: every car you bought. Deliver one to the nearest road, or store the one you drive
--     (colours and plate kept). Up to 12.
-- Money is your character's (this changes your save, as buying anything would). Five showroom
-- cars stand in the dealership while you are near.

local Menu = require("menu")
local D = require("dealer_shared")

local config = {menu_key = "F11", test_drive_seconds = 60, sell_share = 0.4, max_garage = 12}
local DEALER = {x = -56.8, y = -1096.6, z = 26.4, radius = 35.0}
local LOT = {x = -31.0, y = -1090.0, z = 26.4, h = 340.0}       -- where bought cars wait
local DISPLAY = {{-47.6, -1101.3, 26.4, 30.0}, {-42.3, -1095.9, 26.4, 120.0}, {-37.2, -1102.6, 26.4, 300.0},
  {-49.7, -1094.0, 26.4, 210.0}, {-45.0, -1091.8, 26.4, 160.0}}
local CATALOGUE = {
  {"Super", {{"ADDER", 1000000}, {"ENTITYXF", 795000}, {"CHEETAH", 650000}, {"INFERNUS", 440000}, {"VACCA", 240000},
    {"BULLET", 155000}, {"VOLTIC", 150000}}},
  {"Sports", {{"CARBONIZZARE", 195000}, {"COQUETTE", 138000}, {"BANSHEE", 105000}, {"FELTZER2", 145000},
    {"RAPIDGT", 132000}, {"NINEF", 120000}, {"SURANO", 110000}, {"ELEGY2", 95000}, {"SULTAN", 12000}}},
  {"Muscle", {{"DOMINATOR", 35000}, {"GAUNTLET", 32000}, {"VIGERO", 21000}, {"PHOENIX", 25000}, {"BUFFALO", 35000}}},
  {"SUVs", {{"BALLER", 90000}, {"CAVALCADE", 60000}, {"GRANGER", 35000}, {"LANDSTALKER", 58000},
    {"SERRANO", 60000}}},
  {"Sedans and coupes", {{"SCHAFTER2", 65000}, {"TAILGATER", 55000}, {"FELON", 90000}, {"ORACLE", 80000},
    {"ZION", 60000}, {"STANIER", 10000}, {"PRIMO", 9000}, {"ASEA", 12000}}},
  {"Compacts", {{"BLISTA", 16000}, {"ISSI2", 18000}, {"DILETTANTE", 25000}}},
  {"Off-road and vans", {{"SANDKING", 45000}, {"REBEL", 22000}, {"BISON", 30000}, {"BODHI2", 25000}}},
  {"Motorcycles", {{"BATI", 15000}, {"AKUMA", 9000}, {"CARBONRS", 40000}, {"DOUBLE", 12000}, {"PCJ", 9000},
    {"SANCHEZ", 8000}, {"FAGGIO2", 4000}}},
}
local CLASS_PRICE = {[0] = 12000, 15000, 40000, 25000, 30000, 80000, 100000, 400000, 10000, 30000, 30000, 20000, 25000, 500}
local PRICE = {}
for _, c in ipairs(CATALOGUE) do for _, m in ipairs(c[2]) do PRICE[joaat(m[1]) & 0xFFFFFFFF] = m[2] end end
D.CATALOGUE, D.config, D.DEALER, D.LOT = CATALOGUE, config, DEALER, LOT

local function me() return N.PLAYER_PED_ID() end
local function notify(text)
  N.BEGIN_TEXT_COMMAND_THEFEED_POST("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(text)
  N.END_TEXT_COMMAND_THEFEED_POST_TICKER(false, false)
end
local function car_name(model) return Ns.GET_DISPLAY_NAME_FROM_VEHICLE_MODEL(model) end
-- The plate as stored: no padding spaces, no separators.
local function plate_of(v)
  local p = (Ns.GET_VEHICLE_NUMBER_PLATE_TEXT(v) or ""):gsub("[,;]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return p
end

local CHARACTERS = {[0x0D7114C9] = 0, [0x9B22DBAF] = 1, [0x9B810FA2] = 2}
local function char() return CHARACTERS[N.GET_ENTITY_MODEL(me()) & 0xFFFFFFFF] end
local function cash()
  local c = char()
  if not c then return 0 end
  local r = native.ref()
  N.STAT_GET_INT(joaat("SP" .. c .. "_TOTAL_CASH"), r, -1)
  return r:int()
end
local function add_cash(n)
  local c = char()
  if not c then return false end
  N.STAT_SET_INT(joaat("SP" .. c .. "_TOTAL_CASH"), cash() + n, true)
  return true
end
D.cash, D.add_cash = cash, add_cash

local function load_model(model)
  if not Nb.IS_MODEL_IN_CDIMAGE(model) then return false end
  N.REQUEST_MODEL(model)
  local t0 = game.time()
  while not Nb.HAS_MODEL_LOADED(model) do
    if game.time() - t0 > 5000 then return false end
    wait(0)
  end
  return true
end
local function near_dealer(r)
  local x, y = Nv.GET_ENTITY_COORDS(me(), true)
  return (x - DEALER.x) ^ 2 + (y - DEALER.y) ^ 2 < (r or DEALER.radius) ^ 2
end
D.near_dealer = near_dealer

--- the garage -------------------------------------------------------------------------------------
-- A car: model, primary, secondary, pearl, wheel colour, plate (one line each in storage).

local garage = {}
D.garage = garage
local function save_garage()
  local lines = {}
  for i, c in ipairs(garage) do lines[i] = table.concat({c.model, c.p, c.s, c.pearl, c.wheel, c.plate}, ",") end
  D.saved = table.concat(lines, ";")
  storage.set("garage" .. (char() or 9), D.saved)
  if D.rebuild_garage then D.rebuild_garage() end
end
local function load_garage(text)
  for i = #garage, 1, -1 do garage[i] = nil end
  for line in (text or storage.get("garage" .. (char() or 9), "")):gmatch("[^;]+") do
    local m, p, s, pearl, wheel, plate = line:match("^(%-?%d+),(%d+),(%d+),(%d+),(%d+),(.*)$")
    if m then garage[#garage + 1] = {model = tonumber(m), p = tonumber(p), s = tonumber(s), pearl = tonumber(pearl),
      wheel = tonumber(wheel), plate = plate} end
  end
end
D.load_garage = load_garage

local function snapshot(v)
  local p, s, pearl, wheel = native.ref(), native.ref(), native.ref(), native.ref()
  N.GET_VEHICLE_COLOURS(v, p, s)
  N.GET_VEHICLE_EXTRA_COLOURS(v, pearl, wheel)
  return {model = N.GET_ENTITY_MODEL(v), p = p:int(), s = s:int(), pearl = pearl:int(), wheel = wheel:int(),
    plate = plate_of(v)}
end
local function spawn(c, x, y, z, h)
  if not load_model(c.model) then return nil end
  local v = N.CREATE_VEHICLE(c.model, x, y, z, h, false, false)
  N.SET_MODEL_AS_NO_LONGER_NEEDED(c.model)
  if v == 0 then return nil end
  N.SET_VEHICLE_ON_GROUND_PROPERLY(v)
  if c.p then
    N.SET_VEHICLE_COLOURS(v, c.p, c.s)
    N.SET_VEHICLE_EXTRA_COLOURS(v, c.pearl, c.wheel)
  end
  if c.plate and c.plate ~= "" then N.SET_VEHICLE_NUMBER_PLATE_TEXT(v, c.plate) end
  return v
end

local function plate_for()
  local names = {[0] = "MICHAEL", "FRANKLIN", "TREVOR"}
  return (names[char()] or "OWNED"):sub(1, 5) .. string.format("%03d", math.random(0, 999))
end

local function buy(model_name, price)
  if not near_dealer() then notify("Buy at the dealership (the car blip)") return nil end
  if #garage >= config.max_garage then notify("Your garage is full (" .. config.max_garage .. ")") return nil end
  if cash() < price then notify("~r~Not enough money~s~ (" .. string.format("$%d", price) .. ")") return nil end
  local model = joaat(model_name)
  local c = {model = model, plate = plate_for()}
  local v = spawn(c, LOT.x, LOT.y, LOT.z, LOT.h)
  if not v then notify("That car isn't in this game") return nil end
  add_cash(-price)
  local snap = snapshot(v)
  garage[#garage + 1] = snap
  save_garage()
  N.SET_VEHICLE_AS_NO_LONGER_NEEDED(native.ref(v))
  N.PLAY_SOUND_FRONTEND(-1, "PROPERTY_PURCHASE", "HUD_AWARDS", true)
  notify(string.format("You bought a %s for ~g~$%d~s~. It's waiting outside.", car_name(model), price))
  return v
end
D.buy = buy

local function price_of(v)
  local model = N.GET_ENTITY_MODEL(v) & 0xFFFFFFFF
  return PRICE[model] or CLASS_PRICE[N.GET_VEHICLE_CLASS(v)] or 10000
end
local function sell_current()
  local p = me()
  if not near_dealer() then notify("Sell cars at the dealership") return nil end
  if not Nb.IS_PED_IN_ANY_VEHICLE(p, false) then notify("Drive the car you want to sell here") return nil end
  local v = N.GET_VEHICLE_PED_IS_IN(p, false)
  if N.GET_PED_IN_VEHICLE_SEAT(v, -1) ~= p then return nil end
  local value = math.floor(price_of(v) * config.sell_share * math.max(0.0, math.min(1.0, Nf.GET_VEHICLE_BODY_HEALTH(v) / 1000.0)) + 0.5)
  value = math.max(value, 100)
  local model = N.GET_ENTITY_MODEL(v)
  -- Sold cars leave the garage too (the first one of that model and plate).
  local plate = plate_of(v)
  for i, c in ipairs(garage) do
    if c.model == model and c.plate == plate then table.remove(garage, i) save_garage() break end
  end
  N.TASK_LEAVE_VEHICLE(p, v, 16)
  wait(1500)
  N.SET_ENTITY_AS_MISSION_ENTITY(v, true, true)
  N.DELETE_VEHICLE(native.ref(v))
  add_cash(value)
  notify(string.format("Sold the %s for ~g~$%d~s~", car_name(model), value))
  return value
end
D.sell_current = sell_current

local function deliver(i)
  local c = garage[i]
  if not c then return nil end
  local x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 0.0, 8.0, 0.0)
  local pos, h = native.ref(), native.ref()
  if Nb.GET_CLOSEST_VEHICLE_NODE_WITH_HEADING(x, y, z, pos, h, 1, 3.0, 0) then
    local rx, ry, rz = pos:vec()
    if (rx - x) ^ 2 + (ry - y) ^ 2 < 60 * 60 then x, y, z = rx, ry, rz end
  end
  local v = spawn(c, x, y, z, h:float())
  if v then
    N.SET_VEHICLE_AS_NO_LONGER_NEEDED(native.ref(v))
    notify("Your " .. car_name(c.model) .. " is here")
  end
  return v
end
D.deliver = deliver

local function store_current()
  local p = me()
  if not Nb.IS_PED_IN_ANY_VEHICLE(p, false) then notify("Get in the car to store it") return false end
  local v = N.GET_VEHICLE_PED_IS_IN(p, false)
  local snap = snapshot(v)
  local found = nil
  for i, c in ipairs(garage) do if c.model == snap.model and c.plate == snap.plate then found = i end end
  if not found then notify("You can only store cars you bought") return false end
  garage[found] = snap  -- new colours kept
  save_garage()
  N.TASK_LEAVE_VEHICLE(p, v, 16)
  wait(1500)
  N.SET_ENTITY_AS_MISSION_ENTITY(v, true, true)
  N.DELETE_VEHICLE(native.ref(v))
  notify("Stored in your garage")
  return true
end
D.store_current = store_current

--- test drives ------------------------------------------------------------------------------------

local drive = nil  -- {vehicle, ends, x, y, z, h}
D.drive = function() return drive end
local function end_test_drive(why)
  if not drive then return end
  local p = me()
  N.DO_SCREEN_FADE_OUT(500)
  wait(600)
  if Nb.DOES_ENTITY_EXIST(drive.vehicle) then
    N.SET_ENTITY_AS_MISSION_ENTITY(drive.vehicle, true, true)
    N.DELETE_VEHICLE(native.ref(drive.vehicle))
  end
  N.SET_ENTITY_COORDS(p, drive.x, drive.y, drive.z, false, false, false, false)
  drive = nil
  N.DO_SCREEN_FADE_IN(500)
  notify(why or "Test drive over")
end
local function test_drive(model_name)
  if not near_dealer() then notify("Test drives start at the dealership") return nil end
  if drive then end_test_drive() end
  local x, y, z = Nv.GET_ENTITY_COORDS(me(), true)
  local v = spawn({model = joaat(model_name), plate = "TESTDRV"}, LOT.x, LOT.y, LOT.z, LOT.h)
  if not v then notify("That car isn't in this game") return nil end
  N.SET_PED_INTO_VEHICLE(me(), v, -1)
  drive = {vehicle = v, ends = game.time() + config.test_drive_seconds * 1000, x = x, y = y, z = z}
  notify(string.format("Test drive: %d seconds", config.test_drive_seconds))
  return v
end
D.test_drive, D.end_test_drive = test_drive, end_test_drive

--- the showroom -----------------------------------------------------------------------------------

local shown = {}
local function showroom(on)
  if on and #shown == 0 then
    local picks = {}
    for i = 1, #DISPLAY do
      local c = CATALOGUE[(i - 1) % #CATALOGUE + 1]
      picks[i] = c[2][math.random(#c[2])][1]
    end
    for i, d in ipairs(DISPLAY) do
      local v = spawn({model = joaat(picks[i])}, d[1], d[2], d[3], d[4])
      if v then
        N.SET_VEHICLE_DOORS_LOCKED(v, 2)
        N.FREEZE_ENTITY_POSITION(v, true)
        N.SET_ENTITY_INVINCIBLE(v, true)
        N.SET_ENTITY_AS_MISSION_ENTITY(v, true, true)
        shown[#shown + 1] = v
      end
    end
  elseif not on and #shown > 0 then
    for _, v in ipairs(shown) do
      if Nb.DOES_ENTITY_EXIST(v) then N.DELETE_VEHICLE(native.ref(v)) end
    end
    shown = {}
  end
end
D.shown = function() return shown end

--- menu -------------------------------------------------------------------------------------------

local main = Menu.new("Car Dealer", "BUY, SELL, GARAGE")
local shop = Menu.new("Showroom", "AT THE DEALERSHIP")
for _, c in ipairs(CATALOGUE) do
  local class = Menu.new(c[1], "PICK A CAR")
  for _, m in ipairs(c[2]) do
    local car = Menu.new(m[1], string.format("$%d", m[2]))
    car:Action(string.format("Buy for $%d", m[2]), function() if buy(m[1], m[2]) then Menu.Close() end end)
    car:Action("Test drive", function() if test_drive(m[1]) then Menu.Close() end end)
    class:Submenu(string.format("%-14s $%d", m[1], m[2]), car)
  end
  shop:Submenu(c[1], class)
end
main:Submenu("Showroom", shop)
main:Action("Sell this car", sell_current)
local garage_menu = Menu.new("Garage", "YOUR CARS")
local function rebuild_garage()
  garage_menu:Clear()
  garage_menu:Action("Store the car I'm in", store_current)
  for i, c in ipairs(garage) do
    garage_menu:Action(string.format("Deliver: %s (%s)", car_name(c.model), c.plate), function() deliver(i) Menu.Close() end)
  end
end
D.rebuild_garage = rebuild_garage
main:Submenu("Garage", garage_menu)
D.menus = {main = main, shop = shop, garage = garage_menu}

--- every frame ------------------------------------------------------------------------------------

local blip = N.ADD_BLIP_FOR_COORD(DEALER.x, DEALER.y, DEALER.z)
N.SET_BLIP_SPRITE(blip, 225)
N.SET_BLIP_COLOUR(blip, 5)
N.SET_BLIP_AS_SHORT_RANGE(blip, true)
N.BEGIN_TEXT_COMMAND_SET_BLIP_NAME("STRING")
N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME("Car dealer")
N.END_TEXT_COMMAND_SET_BLIP_NAME(blip)

local garage_char, last_check = nil, 0
local function update()
  if char() ~= garage_char then garage_char = char() load_garage() rebuild_garage() end
  local t = game.time()
  if t - last_check > 1000 then
    last_check = t
    showroom(near_dealer(120.0))
  end
  if drive then
    local left = (drive.ends - t) / 1000
    if left <= 0 or not Nb.DOES_ENTITY_EXIST(drive.vehicle) or Nb.IS_ENTITY_DEAD(me()) then end_test_drive()
    elseif not Nb.IS_PED_IN_VEHICLE(me(), drive.vehicle, false) then end_test_drive("Test drive over: you got out")
    else
      N.BEGIN_TEXT_COMMAND_PRINT("STRING")
      N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(string.format("Test drive: %d s", math.ceil(left)))
      N.END_TEXT_COMMAND_PRINT(100, true)
    end
  end
end

function on_stop()
  showroom(false)
  if drive and Nb.DOES_ENTITY_EXIST(drive.vehicle) then
    N.SET_ENTITY_AS_MISSION_ENTITY(drive.vehicle, true, true)
    N.DELETE_VEHICLE(native.ref(drive.vehicle))
  end
  N.REMOVE_BLIP(native.ref(blip))
end

function tick()
  local ok, err = pcall(update)
  if not ok then log("update failed: " .. tostring(err)) end
  Menu.Update(config.menu_key, main)
end

log("Car Dealer loaded: " .. config.menu_key .. " opens the menu")
