-- survival_test.lua: checks Survival Needs: the bars run down (sped up here), buying only works at a
-- store, carried food can be eaten, empty food hurts, empty energy weakens, sleep restores.
-- Needs --gtav_scripts_test=true.
require("testkit").ready()  -- save loaded, and the runner has stopped pressing A (it selects in menus)

local S = require("survival_shared")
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
local function good(name) for _, g in ipairs(S.GOODS) do if g[1] == name then return g end end end

wait(3000)
check("survival needs is running", S.menus ~= nil and S.needs ~= nil)
if not S.menus then log("survival test done: 1 failure(s)") return end
local used = {"GET_CLOSEST_OBJECT_OF_TYPE", "DISABLE_CONTROL_ACTION", "SET_PED_MOVE_RATE_OVERRIDE", "IS_PED_SPRINTING",
  "IS_PED_RUNNING", "IS_PED_SWIMMING", "ADD_TO_CLOCK_TIME", "DO_SCREEN_FADE_OUT", "IS_SCREEN_FADED_OUT", "IS_HUD_HIDDEN"}
local missing = {}
for _, n in ipairs(used) do if not native.exists(n) then missing[#missing + 1] = n end end
check("every command Survival Needs uses exists", #missing == 0, table.concat(missing, " "))
local start_cash = S.cash()
local x0, y0, z0 = Nv.GET_ENTITY_COORDS(me(), true)

-- Running down, sped up (full to empty in 12 s).
S.needs.food, S.needs.water, S.needs.energy = 100, 100, 100
local saved_rates = S.config.minutes_to_empty
S.config.minutes_to_empty = {food = 0.2, water = 0.2, energy = 0.2}
wait(3000)
check("the bars run down", S.needs.food < 85 and S.needs.water < 85 and S.needs.energy < 95,
  string.format("%.0f %.0f %.0f", S.needs.food, S.needs.water, S.needs.energy))
S.config.minutes_to_empty = saved_rates

-- Buying: not out here, yes in a store.
N.SET_ENTITY_COORDS(me(), 200.0, -1500.0, 29.2, false, false, false, false)
wait(1500)
check("no buying away from a store", not S.buy(good("Water"), false))
N.SET_ENTITY_COORDS(me(), 25.7, -1347.3, 29.5, false, false, false, false)
wait(2500)
check("inside a 24/7", S.at_shop())
check("buy water to carry", S.buy(good("Water"), false) and (S.pockets["Water"] or 0) == 1, S.pockets["Water"])
if start_cash < 1e9 then check("it cost $2", S.cash() == start_cash - 2, start_cash .. " -> " .. S.cash()) end
check("the vending machine check runs", pcall(S.at_vending))
S.needs.water = 20
check("drink the water", S.use(good("Water")) and math.abs(S.needs.water - 65) < 1 and (S.pockets["Water"] or 0) == 0,
  S.needs.water)
check("can't drink what you don't have", not S.use(good("Water")))
check("buy a sandwich and eat it now", S.buy(good("Sandwich"), true))

-- Empty food hurts; empty energy weakens.
N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), false)
N.SET_ENTITY_HEALTH(me(), 200)
S.needs.food = 0
local h0 = N.GET_ENTITY_HEALTH(me())
wait(7000)
check("an empty stomach costs health", N.GET_ENTITY_HEALTH(me()) < h0, h0 .. " -> " .. N.GET_ENTITY_HEALTH(me()))
S.needs.food, S.needs.energy = 100, 0
wait(500)
check("no energy: weak", S.state.weak == true)

-- Sleep.
local hour = N.GET_CLOCK_HOURS()
check("sleep", S.sleep())
check("8 hours passed", N.GET_CLOCK_HOURS() == (hour + 8) % 24, hour .. " -> " .. N.GET_CLOCK_HOURS())
check("energy full again", S.needs.energy > 99 and not S.state.weak, S.needs.energy)
wait_until(function() return Nb.IS_SCREEN_FADED_IN() end, 5000)

-- Put things back.
S.needs.food, S.needs.water, S.needs.energy = 100, 100, 100
if start_cash < 1e9 then N.STAT_SET_INT(joaat("SP" .. (({[0x0D7114C9] = 0, [0x9B22DBAF] = 1, [0x9B810FA2] = 2})[N.GET_ENTITY_MODEL(me()) & 0xFFFFFFFF]) .. "_TOTAL_CASH"), start_cash, true) end
N.SET_ENTITY_COORDS(me(), x0, y0, z0, false, false, false, false)
log("survival test done: " .. failures .. " failure(s)")
