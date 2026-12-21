# Robberies

Crime that pays, if you get away: an original mod in the spirit of the popular PC robbery scripts.
The game's own convenience store holdups are left as they are.

Install: copy the `robbery` folder into `scripts/`. M opens the menu (also in the controller's
Mods menu).

- **Banks** (seven branches, blips): walk in with a gun and aim at a teller. The alarm goes off
  (three stars); keep the room covered while the bags fill (30 s). $25,000-60,000, yours once you
  lose the police; die or get arrested and it's gone. Each bank needs 20 minutes to refill.
- **ATMs**: stand at one, menu -> Crack this ATM: 10 s of work, $200-900, half the time a witness
  calls the police. Each ATM is empty for 10 minutes after.
- **Mugging**: aim at someone within 7 m: hands up, their wallet ($20-220), then they run. Now and
  then someone calls the police.
- **Cash trucks**: menu -> Find a cash truck: an armoured truck with two armed guards drives
  nearby. Stop it, deal with the guards, stand at the back doors and break in (8 s):
  $8,000-20,000, kept once you lose the police.

`robbery_test.lua` mugs, cracks an ATM, robs the Legion Square bank and a cash truck with the
times shortened, and puts the money back (`tools/scripts/run_tests.sh ... robbery`).
