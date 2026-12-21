# Street Races

Checkpoint races against AI rivals, an original mod in the spirit of the popular PC street
racing scripts.

Install: copy the `races` folder into `scripts/`.

| Key | Does |
|---|---|
| N (in a car) | the menu: track, rivals (1-7), entry fee, start, quit, record a track |
| Shift + N | while recording: drop a checkpoint where you are |

- Four tracks: Downtown Sprint, Beach Run, Mission Row Circuit (two laps), East Side Dash, plus
  three of your own (record them by driving).
- Start: you and your rivals line up on the grid behind the start, 3-2-1-go. The yellow route
  leads to the next checkpoint; the HUD shows position, checkpoint, lap and time.
- Entry fee $0, $500, $2000 or $10000: first takes three times the fee, second one and a half
  (three racers or more). Best times are kept per track and shown in the menu.
- Out of the car for 10 s, or a wrecked car, is a DNF.

Rival cars and drivers come from the game's own (sports cars, muscle cars); their AI drives to
each checkpoint in turn. A rival that stays stuck for about 9 s is put back on the road 20 m
on, so a race never waits on a wedged car. Checkpoints snap to the nearest road as you approach them.

`races_test.lua` checks every track point is near a road, records a track, races it (grid,
countdown, rivals driving, prize, best time), runs two laps and a DNF
(`tools/scripts/run_tests.sh ... races`).
