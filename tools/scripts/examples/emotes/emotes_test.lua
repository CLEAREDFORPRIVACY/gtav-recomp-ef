-- emotes_test.lua: plays every Emotes action, gesture, dance and walk style and lists any the
-- 360 data lacks; checks X opens the menu, stops an emote, and Shift + X repeats it.
-- Needs --gtav_scripts_test=true.
require("testkit").ready()  -- save loaded, and the runner has stopped pressing A (it selects in menus)

local E = require("emotes_shared")
local Menu = require("menu")
local failures = 0
local function check(name, ok, detail)
  if not ok then failures = failures + 1 end
  log((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (": " .. tostring(detail)) or ""))
end
local function press(k) key.inject(k, true) wait(0) wait(0) key.inject(k, false) wait(150) end
local function wait_until(f, ms)
  local t0 = game.time()
  while game.time() - t0 < ms do if f() then return true end wait(50) end
  return f()
end
local function me() return N.PLAYER_PED_ID() end

wait(3000)
check("emotes is running", E.menus ~= nil)
if not E.menus then log("emotes test done: 1 failure(s)") return end
local used = {"TASK_START_SCENARIO_IN_PLACE", "TASK_PLAY_ANIM", "REQUEST_ANIM_DICT", "HAS_ANIM_DICT_LOADED",
  "STOP_ANIM_TASK", "REQUEST_ANIM_SET", "HAS_ANIM_SET_LOADED", "SET_PED_MOVEMENT_CLIPSET", "RESET_PED_MOVEMENT_CLIPSET",
  "IS_PED_USING_ANY_SCENARIO", "IS_ENTITY_PLAYING_ANIM"}
local missing = {}
for _, n in ipairs(used) do if not native.exists(n) then missing[#missing + 1] = n end end
check("every command Emotes uses exists", #missing == 0, table.concat(missing, " "))
N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), true)

press(E.config.menu_key)
check("X opens the menu", wait_until(function() return Menu.Active() == "emotes" end, 1000), Menu.Active())
press(E.config.menu_key)
check("X closes it", Menu.Active() == nil, Menu.Active())

-- Every action (scenario).
local bad = {}
for _, a in ipairs(E.ACTIONS) do
  E.play({kind = "action", name = a[1], scenario = a[2]})
  if not wait_until(function() return Nb.IS_PED_USING_ANY_SCENARIO(me()) end, 2500) then bad[#bad + 1] = a[2] end
  E.stop()
  wait_until(function() return not Nb.IS_PED_USING_ANY_SCENARIO(me()) end, 3000)
  N.CLEAR_PED_TASKS_IMMEDIATELY(me())
  wait(200)
end
check("every action plays (" .. #E.ACTIONS .. ")", #bad == 0, table.concat(bad, " "))

-- Every gesture and dance.
bad = {}
for _, list in ipairs({E.GESTURES, E.DANCES}) do
  for _, g in ipairs(list) do
    local e = {kind = "anim", name = g[1], dict = g[2], clip = g[3], flags = g[4]}
    if not E.play(e) or not wait_until(function() return Nb.IS_ENTITY_PLAYING_ANIM(me(), g[2], g[3], 3) end, 1500) then
      bad[#bad + 1] = g[2] .. "/" .. g[3]
    end
    E.stop()
    wait(200)
  end
end
check("every gesture and dance plays (" .. (#E.GESTURES + #E.DANCES) .. ")", #bad == 0, table.concat(bad, " "))

-- Every walk style.
bad = {}
for i, w in ipairs(E.WALKS) do
  if w[2] then
    N.REQUEST_ANIM_SET(w[2])
    if not wait_until(function() return Nb.HAS_ANIM_SET_LOADED(w[2]) end, 3000) then bad[#bad + 1] = w[2] end
  end
end
check("every walk style loads (" .. (#E.WALKS - 1) .. ")", #bad == 0, table.concat(bad, " "))
check("a walk style can be set", E.set_walk(2) and E.state.walk == 2)
check("and back to normal", E.set_walk(1) and E.state.walk == 1)

-- X stops an emote; Shift + X repeats the last one.
E.play({kind = "action", name = "Smoke", scenario = "WORLD_HUMAN_SMOKING"})
wait(1500)
press(E.config.menu_key)
check("X stops the emote", E.state.playing == nil and Menu.Active() == nil)
wait(1500)
key.inject(E.config.repeat_mod, true)
press(E.config.menu_key)
key.inject(E.config.repeat_mod, false)
check("Shift + X plays it again", E.state.playing ~= nil and E.state.playing.name == "Smoke")
E.stop()
N.CLEAR_PED_TASKS_IMMEDIATELY(me())
N.SET_PLAYER_INVINCIBLE(N.PLAYER_ID(), false)
log("emotes test done: " .. failures .. " failure(s)")
