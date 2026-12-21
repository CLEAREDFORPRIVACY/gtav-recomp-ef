-- dealer_test.lua: checks Car Dealer: every catalogue car is in the 360 data, the showroom, buying,
-- storing, delivering, selling and a test drive. The money it moves is put back.
-- Needs --gtav_scripts_test=true.
require("testkit").ready()  -- save loaded, and the runner has stopped pressing A (it selects in menus)

local D = require("dealer_shared")
local failures = 0
local function check(name, ok, detail)
  if not ok then failures = failures + 1 end
  log((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
end
local function wait_until(f, ms)
  local t0 = game.time()
  while game.time() - t0 < ms do if f() then return true end wait(50) end
  return f()
end
local function me() return N.PLAYER_PED_ID() end

wait(3000)
check("car dealer is running", D.menus ~= nil)
if not D.menus then log("dealer test done: 1 failure(s)") return end
local used = {"GET_VEHICLE_COLOURS", "GET_VEHICLE_EXTRA_COLOURS", "SET_VEHICLE_EXTRA_COLOURS", "GET_VEHICLE_NUMBER_PLATE_TEXT",
  "SET_VEHICLE_NUMBER_PLATE_TEXT", "GET_DISPLAY_NAME_FROM_VEHICLE_MODEL", "GET_VEHICLE_CLASS", "GET_VEHICLE_BODY_HEALTH",
  "GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "SET_VEHICLE_DOORS_LOCKED"}
local missing = {}
for _, n in ipairs(used) do if not native.exists(n) then missing[#missing + 1] = n end end
check("every command Car Dealer uses exists", #missing == 0, table.concat(missing, " "))
local absent, count = {}, 0
for _, c in ipairs(D.CATALOGUE) do
  for _, m in ipairs(c[2]) do
    count = count + 1
    if not Nb.IS_MODEL_IN_CDIMAGE(joaat(m[1])) then absent[#absent + 1] = m[1] end
  end
end
check("every catalogue car is in the game (" .. count .. ")", #absent == 0, table.concat(absent, " "))

N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), true)
local x0, y0, z0 = Nv.GET_ENTITY_COORDS(me(), true)
local start_cash = D.cash()
local before = D.saved or ""
D.load_garage("")
check("no buying away from the dealer", D.buy("BLISTA", 16000) == nil)

-- At the dealership.
N.SET_ENTITY_COORDS(me(), D.DEALER.x, D.DEALER.y, D.DEALER.z, false, false, false, false)
check("the showroom fills", wait_until(function() return #D.shown() >= 4 end, 15000), #D.shown())
D.add_cash(100000)
local c0 = D.cash()
local v = D.buy("BLISTA", 16000)
check("buy a Blista", v ~= nil and #D.garage == 1, #D.garage)
check("it cost $16000", D.cash() == c0 - 16000, c0 .. " -> " .. D.cash())
check("it is saved", (D.saved or ""):find(tostring(joaat("BLISTA"))) ~= nil, D.saved)

-- Store it, deliver it again.
if v then
  N.SET_PED_INTO_VEHICLE(me(), v, -1)
  wait(500)
  check("store it", D.store_current() and not Nb.DOES_ENTITY_EXIST(v))
end
local d = D.deliver(1)
check("deliver it", d ~= nil and Nb.DOES_ENTITY_EXIST(d) and (N.GET_ENTITY_MODEL(d) & 0xFFFFFFFF) == (joaat("BLISTA") & 0xFFFFFFFF))
if d then
  local plate = (Ns.GET_VEHICLE_NUMBER_PLATE_TEXT(d) or ""):gsub("%s+$", "")
  check("with its plate", D.garage[1] and plate == D.garage[1].plate, plate)
  -- Sell it.
  N.SET_PED_INTO_VEHICLE(me(), d, -1)
  wait(500)
  local c1 = D.cash()
  local got = D.sell_current()
  check("sell it", got and got > 1000 and D.cash() == c1 + got, got)
  check("and it leaves the garage", #D.garage == 0, #D.garage)
end

-- A test drive (shortened).
N.SET_ENTITY_COORDS(me(), D.DEALER.x, D.DEALER.y, D.DEALER.z, false, false, false, false)
wait(1000)
D.config.test_drive_seconds = 4
local t = D.test_drive("BUFFALO")
check("a test drive puts you in the car", t ~= nil and Nb.IS_PED_IN_VEHICLE(me(), t, false))
check("it ends by itself", wait_until(function() return D.drive() == nil end, 9000))
check("and brings you back", D.near_dealer(15.0) and not Nb.IS_PED_IN_ANY_VEHICLE(me(), false))
wait_until(function() return Nb.IS_SCREEN_FADED_IN() end, 3000)

-- Put things back.
D.add_cash(start_cash - D.cash())
D.load_garage(before)
N.SET_ENTITY_COORDS(me(), x0, y0, z0, false, false, false, false)
N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), false)
log("dealer test done: " .. failures .. " failure(s)")
