# Emotes

Animations on demand, an original mod in the spirit of the popular PC emote and animation menus.

Install: copy the `emotes` folder into `scripts/`.

| Key | Does |
|---|---|
| X (on foot) | the menu: actions, gestures, dances, walk style; X again stops the emote |
| Shift + X | the last emote again |

- **Actions**: the game's own ambient actions with their props: smoke, coffee, drink, lean, hang
  out, phone, photos, map, binoculars, clipboard, guard, cop, music, party, cheer, statue, push-ups,
  sit-ups, flex, yoga, jogging, sunbathing, picnic, fishing, hammer, weld, garden, leaf blower,
  clean, passed out.
- **Gestures**: wave, point, shrug, come here, no way, easy now, bring it on, hands up, crossed
  arms, kneel, salute. **Dances**: five.
- **Walk style**: drunk, tipsy, injured, business, gangster, hipster, tough, quick, sad, confident,
  posh, shady, brave, sassy; remembered.

Moving, jumping, aiming or shooting stops an emote (gestures that allow walking keep going). In a
car X is the game's duck, so the menu only opens on foot.

`emotes_test.lua` plays every action, gesture, dance and walk style and lists any the 360 data
lacks (`tools/scripts/run_tests.sh ... emotes`).
