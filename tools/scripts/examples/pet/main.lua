-- Pet Companion: an original example mod in the spirit of the popular PC pet and dog companion
-- scripts.
--
-- Right Ctrl opens the menu (change it in `config`; also in the controller's Mods menu): adopt a
-- dog (eight breeds), name it, tell it to follow, stay, or go home, pet it.
-- While aiming at someone, Right Ctrl sends the dog after them instead.
-- It follows you on foot, jumps in when you get in a car with a free seat and out when you get out,
-- and joins any fight you are in. Hurt, it gets better when you pet it. If it dies, the vet has
-- it back after two minutes. Your dog is remembered and comes back when you play again.

local Menu = require("menu")
local P = require("pet_shared")

local config = {menu_key = "Right Ctrl", vet_seconds = 120}
local BREEDS = {
  {"Rottweiler", "A_C_ROTTWEILER"}, {"Husky", "A_C_HUSKY"}, {"Retriever", "A_C_RETRIEVER"},
  {"Shepherd", "A_C_SHEPHERD"}, {"Big rottweiler", "A_C_CHOP"},
}
local NAMES = {"Buddy", "Rex", "Luna", "Max", "Daisy", "Duke", "Bella", "Rocky", "Biscuit", "Ziggy"}
P.BREEDS, P.config = BREEDS, config

local state = {
  breed = storage.get("breed", 0), name = storage.get("name", "Buddy"), ped = nil, blip = nil, mode = "follow",
  dead_at = nil, in_car = nil, attack = nil,
}
P.state = state
local function me() return N.PLAYER_PED_ID() end
local function notify(text)
  N.BEGIN_TEXT_COMMAND_THEFEED_POST("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(text)
  N.END_TEXT_COMMAND_THEFEED_POST_TICKER(false, false)
end
local function alive() return state.ped and Nb.DOES_ENTITY_EXIST(state.ped) and not Nb.IS_ENTITY_DEAD(state.ped) end
P.alive = alive

local function follow()
  if not alive() then return end
  state.mode, state.attack = "follow", nil
  if not Nb.IS_PED_GROUP_MEMBER(state.ped, N.GET_PED_GROUP_INDEX(me())) then
    N.SET_PED_AS_GROUP_MEMBER(state.ped, N.GET_PED_GROUP_INDEX(me()))
    N.SET_PED_NEVER_LEAVES_GROUP(state.ped, true)
  end
  N.CLEAR_PED_TASKS(state.ped)
  N.TASK_FOLLOW_TO_OFFSET_OF_ENTITY(state.ped, me(), 0.5, -1.0, 0.0, 7.0, -1, 2.0, true)
end
local function stay()
  if not alive() then return end
  state.mode, state.attack = "stay", nil
  N.SET_PED_NEVER_LEAVES_GROUP(state.ped, false)
  N.REMOVE_PED_FROM_GROUP(state.ped)  -- (a group member keeps following whatever it is told)
  N.CLEAR_PED_TASKS(state.ped)
  N.TASK_STAND_STILL(state.ped, -1)
end
P.follow, P.stay = follow, stay

local function remove()
  if state.blip then N.REMOVE_BLIP(native.ref(state.blip)) state.blip = nil end
  if state.ped and Nb.DOES_ENTITY_EXIST(state.ped) then
    N.REMOVE_PED_FROM_GROUP(state.ped)
    N.SET_ENTITY_AS_MISSION_ENTITY(state.ped, true, true)
    N.DELETE_PED(native.ref(state.ped))
  end
  state.ped, state.in_car = nil, nil
end

local function spawn()
  remove()
  local b = BREEDS[state.breed]
  if not b then return false end
  local model = joaat(b[2])
  if not Nb.IS_MODEL_IN_CDIMAGE(model) then notify(b[1] .. " isn't in this game") return false end
  N.REQUEST_MODEL(model)
  local t0 = game.time()
  while not Nb.HAS_MODEL_LOADED(model) do
    if game.time() - t0 > 5000 then return false end
    wait(0)
  end
  local x, y, z = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(me(), 1.0, -1.5, 0.0)
  local ped = N.CREATE_PED(28, model, x, y, z, Nf.GET_ENTITY_HEADING(me()), false, false)
  N.SET_MODEL_AS_NO_LONGER_NEEDED(model)
  if ped == 0 then return false end
  N.SET_ENTITY_AS_MISSION_ENTITY(ped, true, true)
  N.SET_PED_RELATIONSHIP_GROUP_HASH(ped, N.GET_PED_RELATIONSHIP_GROUP_HASH(me()))
  local group = N.GET_PED_GROUP_INDEX(me())
  N.SET_PED_AS_GROUP_MEMBER(ped, group)
  N.SET_PED_NEVER_LEAVES_GROUP(ped, true)
  N.SET_PED_CAN_BE_TARGETTED_BY_PLAYER(ped, N.PLAYER_ID(), false)
  N.SET_PED_COMBAT_ABILITY(ped, 2)
  N.SET_ENTITY_MAX_HEALTH(ped, 400)
  N.SET_ENTITY_HEALTH(ped, 400)
  N.SET_BLOCKING_OF_NON_TEMPORARY_EVENTS(ped, false)
  state.ped = ped
  state.blip = N.ADD_BLIP_FOR_ENTITY(ped)
  N.SET_BLIP_COLOUR(state.blip, 3)
  N.SET_BLIP_SCALE(state.blip, 0.7)
  N.BEGIN_TEXT_COMMAND_SET_BLIP_NAME("STRING")
  N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(state.name)
  N.END_TEXT_COMMAND_SET_BLIP_NAME(state.blip)
  state.dead_at = nil
  follow()
  return true
end
P.spawn = spawn

local function adopt(i)
  state.breed = i
  storage.set("breed", i)
  if spawn() then notify("Meet " .. state.name .. ", your " .. BREEDS[i][1]:lower()) end
end
P.adopt = adopt

local function attack(target)
  if not alive() or not target or target == 0 or target == state.ped then return false end
  state.mode, state.attack = "attack", target
  N.CLEAR_PED_TASKS(state.ped)
  N.TASK_COMBAT_PED(state.ped, target, 0, 16)
  return true
end
P.attack = attack

local function pet_it()
  if not alive() then return false end
  local x, y = Nv.GET_ENTITY_COORDS(state.ped, true)
  local px, py = Nv.GET_ENTITY_COORDS(me(), true)
  if (x - px) ^ 2 + (y - py) ^ 2 > 9 then notify(state.name .. " is too far away") return false end
  N.SET_ENTITY_HEALTH(state.ped, 400)
  N.TASK_TURN_PED_TO_FACE_ENTITY(me(), state.ped, 1500)
  N.PLAY_SOUND_FRONTEND(-1, "PICK_UP", "HUD_FRONTEND_DEFAULT_SOUNDSET", true)
  notify(state.name .. " is happy")
  return true
end
P.pet_it = pet_it

local function go_home()
  remove()
  state.breed = 0
  storage.set("breed", 0)
  notify("Your dog went home. Adopt again from the menu any time.")
end
P.go_home = go_home

--- menu -------------------------------------------------------------------------------------------

local main = Menu.new("Pet Companion", "YOUR DOG")
local adopt_menu = Menu.new("Adopt a dog", "PICK A BREED")
for i, b in ipairs(BREEDS) do adopt_menu:Action(b[1], function() adopt(i) Menu.Close() end) end
main:Submenu("Adopt a dog", adopt_menu)
local name_index = 1
for i, n in ipairs(NAMES) do if n == state.name then name_index = i end end
main:List("Name", NAMES, name_index, function(v)
  state.name = v
  storage.set("name", v)
  if state.blip then
    N.BEGIN_TEXT_COMMAND_SET_BLIP_NAME("STRING")
    N.ADD_TEXT_COMPONENT_SUBSTRING_PLAYER_NAME(v)
    N.END_TEXT_COMMAND_SET_BLIP_NAME(state.blip)
  end
end)
main:Action("Follow me", follow)
main:Action("Stay here", stay)
main:Action("Pet", pet_it)
main:Action("Call it to me", function() if state.breed > 0 then spawn() end end)
main:Action("Send it home", go_home)
P.menus = {main = main}

--- every frame ------------------------------------------------------------------------------------

local pet_ped_owner = nil
local function update()
  local p = me()
  if state.breed == 0 then return end
  -- A character switch or a fresh start: the dog comes along.
  if p ~= pet_ped_owner and Nb.IS_SCREEN_FADED_IN() and not Nb.IS_PLAYER_SWITCH_IN_PROGRESS() then
    pet_ped_owner = p
    if not state.dead_at then spawn() end
    return
  end
  if state.ped and Nb.DOES_ENTITY_EXIST(state.ped) and Nb.IS_ENTITY_DEAD(state.ped) and not state.dead_at then
    state.dead_at = game.time()
    notify("~r~" .. state.name .. " is hurt badly.~s~ The vet will have it back in " .. config.vet_seconds .. " s.")
    if state.blip then N.REMOVE_BLIP(native.ref(state.blip)) state.blip = nil end
  end
  if state.dead_at then
    if game.time() - state.dead_at > config.vet_seconds * 1000 then
      spawn()
      notify(state.name .. " is back from the vet")
    end
    return
  end
  if not alive() then return end
  -- Cars: in with you, out with you.
  local in_vehicle = Nb.IS_PED_IN_ANY_VEHICLE(p, false)
  if in_vehicle and not state.in_car then
    local v = N.GET_VEHICLE_PED_IS_IN(p, false)
    for _, seat in ipairs({0, 1, 2}) do
      if seat < N.GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS(v) and Nb.IS_VEHICLE_SEAT_FREE(v, seat) then
        N.SET_PED_INTO_VEHICLE(state.ped, v, seat)
        state.in_car = v
        break
      end
    end
    if not state.in_car then state.in_car = -1 end  -- no seat: it waits
  elseif not in_vehicle and state.in_car then
    if state.in_car ~= -1 and Nb.IS_PED_IN_ANY_VEHICLE(state.ped, false) then
      N.TASK_LEAVE_VEHICLE(state.ped, state.in_car, 16)
    end
    state.in_car = nil
    if state.mode == "follow" then follow() end
  end
  -- An attack ends when the target is down.
  if state.mode == "attack" and (not state.attack or not Nb.DOES_ENTITY_EXIST(state.attack) or Nb.IS_ENTITY_DEAD(state.attack)) then
    follow()
  end
  -- Too far behind on foot: catch up.
  if state.mode == "follow" and not in_vehicle then
    local x, y, z = Nv.GET_ENTITY_COORDS(state.ped, true)
    local px, py, pz = Nv.GET_ENTITY_COORDS(p, true)
    if (x - px) ^ 2 + (y - py) ^ 2 > 120 * 120 then
      local ox, oy, oz = Nv.GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS(p, 1.0, -2.0, 0.0)
      N.SET_ENTITY_COORDS(state.ped, ox, oy, oz, false, false, false, false)
      follow()
    end
  end
end

function on_stop() remove() end

function tick()
  if key.pressed(config.menu_key) and not Menu.IsOpen() and Nb.IS_PLAYER_FREE_AIMING(N.PLAYER_ID()) and alive() then
    local target = native.ref()
    if Nb.GET_ENTITY_PLAYER_IS_FREE_AIMING_AT(N.PLAYER_ID(), target) and Nb.IS_ENTITY_A_PED(target:int()) then
      if attack(target:int()) then notify("Get them, " .. state.name .. "!") end
    end
  else
    Menu.Update(config.menu_key, main)
  end
  local ok, err = pcall(update)
  if not ok then log("update failed: " .. tostring(err)) end
end

log("Pet Companion loaded: " .. config.menu_key .. " opens the menu")
