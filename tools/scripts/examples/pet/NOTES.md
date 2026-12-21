# Pet Companion

A dog of your own, an original mod in the spirit of the popular PC pet companion scripts.

Install: copy the `pet` folder into `scripts/`.

| Key | Does |
|---|---|
| Right Ctrl | the menu: adopt (five breeds), name, follow, stay, pet, call, send home |
| Right Ctrl while aiming at someone | send the dog after them |

The dog follows you, jumps into your car when there is a free seat and out when you get out, and
joins your fights. Petting it heals it; if it is hurt too badly the vet has it back in two
minutes. Falling more than 120 m behind, it catches up. Its breed and name are remembered, and it
comes back when you play again or switch character.

`pet_test.lua` checks every breed is in the 360 data, then adopts, follows, stays, rides, attacks,
pets, goes to the vet and back, and goes home (`tools/scripts/run_tests.sh ... pet`).
