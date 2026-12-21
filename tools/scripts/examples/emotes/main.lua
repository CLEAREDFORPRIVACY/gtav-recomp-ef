-- Emotes: an original example mod in the spirit of the popular PC animation and emote menus.
--
-- X (on foot; change it in `config` below; also in the controller's Mods menu) opens the menu:
--   Actions      the game's ambient actions (scenarios): smoke, drink coffee, lean, sit, fish,
--                work out, take photos, play music, ...; they bring their props
--   Gestures     wave, point, shrug, hands up, cross arms, ...
--   Dances
--   Walk style   drunk, injured, gangster, business, ... (kept until changed)
-- Shift + X repeats the last emote. Moving (or X again with the menu closed) stops it.

local Menu = require("menu")
local E = require("emotes_shared")

local config = {menu_key = "X", repeat_mod = "Left Shift"}
local ACTIONS = {
  {"Smoke", "WORLD_HUMAN_SMOKING"}, {"Coffee", "WORLD_HUMAN_AA_COFFEE"}, {"Drink", "WORLD_HUMAN_DRINKING"},
  {"Lean on a wall", "WORLD_HUMAN_LEANING"}, {"Hang out", "WORLD_HUMAN_HANG_OUT_STREET"},
  {"Phone", "WORLD_HUMAN_STAND_MOBILE"}, {"Take photos", "WORLD_HUMAN_PAPARAZZI"},
  {"Tourist map", "WORLD_HUMAN_TOURIST_MAP"}, {"Binoculars", "WORLD_HUMAN_BINOCULARS"},
  {"Clipboard", "WORLD_HUMAN_CLIPBOARD"}, {"Guard", "WORLD_HUMAN_GUARD_STAND"}, {"Cop idle", "WORLD_HUMAN_COP_IDLES"},
  {"Play music", "WORLD_HUMAN_MUSICIAN"}, {"Party", "WORLD_HUMAN_PARTYING"}, {"Cheer", "WORLD_HUMAN_CHEERING"},
  {"Statue", "WORLD_HUMAN_HUMAN_STATUE"}, {"Push-ups", "WORLD_HUMAN_PUSH_UPS"}, {"Sit-ups", "WORLD_HUMAN_SIT_UPS"},
  {"Flex", "WORLD_HUMAN_MUSCLE_FLEX"}, {"Yoga", "WORLD_HUMAN_YOGA"}, {"Jog on the spot", "WORLD_HUMAN_JOG_STANDING"},
  {"Sunbathe", "WORLD_HUMAN_SUNBATHE"}, {"Sunbathe (back)", "WORLD_HUMAN_SUNBATHE_BACK"},
  {"Picnic", "WORLD_HUMAN_PICNIC"}, {"Fish", "WORLD_HUMAN_STAND_FISHING"}, {"Hammer", "WORLD_HUMAN_HAMMERING"},
  {"Weld", "WORLD_HUMAN_WELDING"}, {"Garden", "WORLD_HUMAN_GARDENER_PLANT"}, {"Leaf blower", "WORLD_HUMAN_GARDENER_LEAF_BLOWER"},
  {"Clean", "WORLD_HUMAN_MAID_CLEAN"}, {"Passed out", "WORLD_HUMAN_BUM_SLUMPED"}, {"Stupor", "WORLD_HUMAN_STUPOR"},
}
-- {name, dictionary, clip, flags}: 49 = loop, upper body only, can move; 1 = loop; 0 = once.
local GESTURES = {
  {"Wave", "gestures@m@standing@casual", "gesture_hello", 48}, {"Point", "gestures@m@standing@casual", "gesture_point", 48},
  {"Shrug", "gestures@m@standing@casual", "gesture_shrug_hard", 48}, {"Come here", "gestures@m@standing@casual", "gesture_come_here_soft", 48},
  {"No way", "gestures@m@standing@casual", "gesture_no_way", 48}, {"Easy now", "gestures@m@standing@casual", "gesture_easy_now", 48},
  {"Bring it on", "gestures@m@standing@casual", "gesture_bring_it_on", 48},
  {"Hands up", "missminuteman_1ig_2", "handsup_base", 49}, {"Cross arms", "amb@world_human_hang_out_street@female_arms_crossed@base", "base", 49},
  {"Surrender (kneel)", "random@arrests", "kneeling_arrest_idle", 1},
}
local DANCES = {
  {"Groove", "misschinese2_crystalmazemcs1_cs", "dance_loop_tao", 1},
  {"Mountain dance", "special_ped@mountain_dancer@monologue_3@monologue_3a", "mnt_dnc_buttwag", 1},
  {"Club", "mini@strip_club@private_dance@part1", "priv_dance_p1", 1},
  {"Shuffle", "missfbi3_sniping", "dance_m_default", 1},
  {"Celebrate", "rcmfanatic1celebrate", "celebrate", 1},
}
local WALKS = {
  {"Normal", nil}, {"Drunk", "move_m@drunk@verydrunk"}, {"Tipsy", "move_m@drunk@slightlydrunk"},
  {"Injured", "move_m@injured"}, {"Business", "move_m@business@a"}, {"Gangster", "move_m@gangster@generic"},
  {"Hipster", "move_m@hipster@a"}, {"Quick", "move_m@quick"}, {"Sad", "move_m@sad@a"},
  {"Shady", "move_m@shadyped@a"},
  {"Brave", "move_m@brave"}, {"Sassy", "move_f@sexy@a"},
}
E.ACTIONS, E.GESTURES, E.DANCES, E.WALKS, E.config = ACTIONS, GESTURES, DANCES, WALKS, config

local state = {playing = nil, last = nil, walk = storage.get("walk", 1), started = 0}
E.state = state
local function me() return N.PLAYER_PED_ID() end
local function notify(text)
  N.BEGIN_TEXT_COMMAND_THEFEED_POST("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(text)
  N.END_TEXT_COMMAND_THEFEED_POST_TICKER(false, false)
end
local function can_emote()
  local p = me()
  return not Nb.IS_PED_IN_ANY_VEHICLE(p, false) and not Nb.IS_ENTITY_DEAD(p) and not Nb.IS_PED_FALLING(p)
    and not Nb.IS_PED_SWIMMING(p) and not Nb.IS_PED_RAGDOLL(p)
end

local function stop()
  if not state.playing then return end
  local p = me()
  if state.playing.kind == "action" then N.CLEAR_PED_TASKS(p)
  else N.STOP_ANIM_TASK(p, state.playing.dict, state.playing.clip, 2.0) N.CLEAR_PED_SECONDARY_TASK(p) end
  if state.playing.dict then N.REMOVE_ANIM_DICT(state.playing.dict) end
  state.playing = nil
end
E.stop = stop

local function load_dict(dict)
  N.REQUEST_ANIM_DICT(dict)
  local t0 = game.time()
  while not Nb.HAS_ANIM_DICT_LOADED(dict) do
    if game.time() - t0 > 3000 then return false end
    wait(0)
  end
  return true
end
E.load_dict = load_dict

-- Plays one: {kind = "action", name, scenario} or {kind = "anim", name, dict, clip, flags}.
local function play(e)
  if not can_emote() then notify("Emotes: not now") return false end
  stop()
  local p = me()
  if e.kind == "action" then
    N.CLEAR_PED_TASKS(p)
    N.TASK_START_SCENARIO_IN_PLACE(p, e.scenario, 0, true)
  else
    if not load_dict(e.dict) then notify("Emotes: " .. e.name .. " isn't in this game") return false end
    N.TASK_PLAY_ANIM(p, e.dict, e.clip, 4.0, -4.0, -1, e.flags, 0.0, false, false, false)
  end
  state.playing, state.last, state.started = e, e, game.time()
  return true
end
E.play = play

local function set_walk(i)
  state.walk = i
  storage.set("walk", i)
  local p = me()
  local set = WALKS[i][2]
  if not set then N.RESET_PED_MOVEMENT_CLIPSET(p, 0.5) return true end
  N.REQUEST_ANIM_SET(set)
  local t0 = game.time()
  while not Nb.HAS_ANIM_SET_LOADED(set) do
    if game.time() - t0 > 3000 then notify("Emotes: that walk isn't in this game") return false end
    wait(0)
  end
  N.SET_PED_MOVEMENT_CLIPSET(p, set, 0.5)
  return true
end
E.set_walk = set_walk

--- menu -------------------------------------------------------------------------------------------

local main = Menu.new("Emotes", "MOVE TO STOP")
local function section(title, list, make)
  local sub = Menu.new(title, "MOVE TO STOP")
  for _, it in ipairs(list) do
    local e = make(it)
    sub:Action(it[1], function() if play(e) then Menu.Close() end end)
  end
  main:Submenu(title, sub)
end
section("Actions", ACTIONS, function(it) return {kind = "action", name = it[1], scenario = it[2]} end)
local function anim(it) return {kind = "anim", name = it[1], dict = it[2], clip = it[3], flags = it[4]} end
section("Gestures", GESTURES, anim)
section("Dances", DANCES, anim)
local names = {}
for i, w in ipairs(WALKS) do names[i] = w[1] end
main:List("Walk style", names, state.walk, function(_, i) set_walk(i) end)
main:Action("Stop", stop)
E.menus = {main = main}

--- every frame ------------------------------------------------------------------------------------

local function moving()
  return math.abs(Nf.GET_CONTROL_NORMAL(0, 30)) > 0.3 or math.abs(Nf.GET_CONTROL_NORMAL(0, 31)) > 0.3
    or Nb.IS_CONTROL_PRESSED(0, 22) or Nb.IS_CONTROL_PRESSED(0, 24) or Nb.IS_CONTROL_PRESSED(0, 25)
end

local function update()
  if not state.playing then return end
  if not can_emote() then state.playing = nil return end
  -- Moving stops it (gestures with "can move" set keep playing while walking).
  if game.time() - state.started > 600 and moving() and (state.playing.flags or 0) & 32 == 0 then stop() end
end

function on_stop()
  stop()
  if state.walk ~= 1 then N.RESET_PED_MOVEMENT_CLIPSET(me(), 0.0) end
end

-- The saved walk style, once the game has loaded (and again after a character switch).
local walk_ped = nil

function tick()
  local p = me()
  if p ~= walk_ped and Nb.IS_SCREEN_FADED_IN() then
    walk_ped = p
    if state.walk ~= 1 then set_walk(state.walk) end
  end
  if key.pressed(config.menu_key) then
    if Menu.IsOpen() then
      Menu.Close()
    elseif not Menu.Active() and not Nb.IS_PED_IN_ANY_VEHICLE(p, false) then  -- (in a car X is duck)
      if key.down(config.repeat_mod) then
        if state.last then play(state.last) end
      elseif state.playing then
        stop()
      else
        Menu.Open(main)
      end
    end
  end
  local ok, err = pcall(update)
  if not ok then log("update failed: " .. tostring(err)) end
  Menu.Update(nil, main)
end

log("Emotes loaded: " .. config.menu_key .. " (on foot) opens the menu")
