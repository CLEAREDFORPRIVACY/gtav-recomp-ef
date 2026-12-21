# Survival Needs

Hunger, thirst and sleep, an original mod in the spirit of the popular PC survival scripts.

Install: copy the `survival` folder into `scripts/`. F9 opens the menu (also in the controller's
Mods menu).

- Three bars, bottom right: food, water, energy. From full they last about 45, 30 and 60 real
  minutes at rest, faster when you run, sprint, swim or fight.
- **Buy** in any of 19 convenience stores (24/7, LTD, Rob's: stand inside) or at a vending machine:
  snack bar, sandwich, hot dog, water, soda, coffee, energy drink; have it now or carry it.
- **Eat or drink** what you carry, anywhere.
- **Sleep** on foot with no wanted level: 8 hours pass, energy and health are full, you wake a
  little hungrier.
- Below a quarter you are warned. Empty food or water costs health; empty energy means no
  sprinting and a slower walk.
- Michael, Franklin and Trevor each have their own needs and pockets, saved. Money comes from
  the character you play (this changes your save). Dying leaves you at 70% or more of each.

`config` at the top of `main.lua` sets the times and the key.

`survival_test.lua` speeds up the bars, buys at the Strawberry 24/7, eats, runs out of food and
energy, and sleeps (`tools/scripts/run_tests.sh ... survival`).
