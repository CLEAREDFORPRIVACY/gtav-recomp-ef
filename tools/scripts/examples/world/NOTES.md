# World Control

Weather, time and the world's mood, an original mod in the spirit of the popular PC weather and
world scripts.

Install: copy the `world` folder into `scripts/`. F8 opens the menu (also in the controller's
Mods menu).

| Setting | Does |
|---|---|
| Weather | any of the game's 13 weather types, at once or blended over 15 s; "Game's own" gives it back |
| Set the time | jump to any hour |
| Clock | the game's, frozen, x4, x15, or this computer's clock |
| Traffic, parked cars, pedestrians | none, 25%, 50%, 75%, normal |
| Blackout | the city's lights go out |
| Riots | everyone fights everyone |
| Wind | calm to storm |
| Gravity | normal, low, very low, none |

Every setting is remembered and applied again at the next start. "Everything back to the
game's" resets them; turning the mod off (`on_stop`) gives the game its weather, clock, lights,
riots and gravity back.

`world_test.lua` checks weather from the menu, the hour, frozen, fast and synced clocks, the other
switches and the reset (`tools/scripts/run_tests.sh ... world`).
