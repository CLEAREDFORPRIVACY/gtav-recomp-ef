-- pet_test.lua: checks Pet Companion: every breed is in the 360 data, adopting, following,
-- staying, riding along, attacking, the vet, petting, sending home. Needs --gtav_scripts_test=true.
require("testkit").ready()  -- save loaded, and the runner has stopped pressing A (it selects in menus)

local P = require("pet_shared")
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
local function dist(a, b)
  local x1, y1, z1 = Nv.GET_ENTITY_COORDS(a, true)
  local x2, y2, z2 = Nv.GET_ENTITY_COORDS(b, true)
  return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end
local function load(name)
  local m = joaat(name)
  N.REQUEST_MODEL(m)
  wait_until(function() return Nb.HAS_MODEL_LOADED(m) end, 5000)
  return m
end

wait(3000)
check("pet companion is running", P.menus ~= nil)
if not P.menus then log("pet test done: 1 failure(s)") return end
local used = {"TASK_FOLLOW_TO_OFFSET_OF_ENTITY", "TASK_STAND_STILL", "TASK_COMBAT_PED", "SET_PED_AS_GROUP_MEMBER",
  "SET_PED_NEVER_LEAVES_GROUP", "REMOVE_PED_FROM_GROUP", "GET_ENTITY_PLAYER_IS_FREE_AIMING_AT", "IS_PLAYER_FREE_AIMING",
  "SET_ENTITY_MAX_HEALTH", "SET_PED_CAN_BE_TARGETTED_BY_PLAYER"}
local missing = {}
for _, n in ipairs(used) do if not native.exists(n) then missing[#missing + 1] = n end end
check("every command Pet Companion uses exists", #missing == 0, table.concat(missing, " "))
local absent = {}
for _, b in ipairs(P.BREEDS) do if not Nb.IS_MODEL_IN_CDIMAGE(joaat(b[2])) then absent[#absent + 1] = b[2] end end
check("every breed is in the game (" .. #P.BREEDS .. ")", #absent == 0, table.concat(absent, " "))
N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), true)

P.adopt(1)
local dog = P.state.ped
check("adopt a dog", P.alive() and P.state.blip ~= nil)
if not P.alive() then log("pet test done: " .. failures .. " failure(s)") return end

-- Follows.
local x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 0.0, 15.0, 0.0)
N.SET_ENTITY_COORDS(me(), x, y, z, false, false, false, false)
check("it follows you", wait_until(function() return dist(dog, me()) < 6.0 end, 20000), string.format("%.1f m", dist(dog, me())))

-- Stays.
P.stay()
wait(1000)
local sx, sy = Nv.GET_ENTITY_COORDS(dog, true)
x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 0.0, 15.0, 0.0)
N.SET_ENTITY_COORDS(me(), x, y, z, false, false, false, false)
wait(5000)
local nx, ny = Nv.GET_ENTITY_COORDS(dog, true)
check("it stays", math.sqrt((nx - sx) ^ 2 + (ny - sy) ^ 2) < 2.0, string.format("moved %.1f m", math.sqrt((nx - sx) ^ 2 + (ny - sy) ^ 2)))
P.follow()

-- Rides along.
local m = load("BISON")
x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 4.0, 0.0, 0.0)
local car = N.CREATE_VEHICLE(m, x, y, z, 0.0, false, false)
N.SET_MODEL_AS_NO_LONGER_NEEDED(m)
N.SET_PED_INTO_VEHICLE(me(), car, -1)
check("it jumps in your car", wait_until(function() return Nb.IS_PED_IN_VEHICLE(dog, car, false) end, 4000))
N.TASK_LEAVE_VEHICLE(me(), car, 16)
check("and out with you", wait_until(function() return not Nb.IS_PED_IN_ANY_VEHICLE(dog, false) end, 8000))
wait(1000)
N.DELETE_VEHICLE(native.ref(car))

-- Attacks.
m = load("A_M_Y_HIPSTER_01")
x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 0.0, 8.0, 0.0)
local target = N.CREATE_PED(4, m, x, y, z, 0.0, false, false)
N.SET_MODEL_AS_NO_LONGER_NEEDED(m)
local h0 = N.GET_ENTITY_HEALTH(target)
check("send it after someone", P.attack(target))
check("it goes for them", wait_until(function()
  return Nb.IS_PED_IN_COMBAT(dog, target) or N.GET_ENTITY_HEALTH(target) < h0 or dist(dog, target) < 2.5
end, 8000), string.format("%.1f m away", dist(dog, target)))
N.SET_ENTITY_HEALTH(target, 0)
check("back to following when they're down", wait_until(function() return P.state.mode == "follow" end, 3000), P.state.mode)
N.DELETE_PED(native.ref(target))

-- Petting heals; the vet brings it back.
N.SET_ENTITY_HEALTH(dog, 250)
x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 1.0, 0.0, 0.0)
N.SET_ENTITY_COORDS(dog, x, y, z, false, false, false, false)
wait(300)
check("petting heals it", P.pet_it() and N.GET_ENTITY_HEALTH(dog) == 400, N.GET_ENTITY_HEALTH(dog))
P.config.vet_seconds = 3
N.SET_ENTITY_HEALTH(dog, 0)
check("hurt badly: to the vet", wait_until(function() return P.state.dead_at ~= nil end, 3000))
check("back from the vet", wait_until(function() return P.alive() and P.state.dead_at == nil end, 10000))

P.go_home()
check("sent home", not P.alive() and P.state.breed == 0)
N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), false)
log("pet test done: " .. failures .. " failure(s)")
