# Car Dealer

Buy, sell and keep cars, an original mod in the spirit of the popular PC dealership and garage
scripts.

Install: copy the `dealer` folder into `scripts/`. F11 opens the menu (also in the controller's
Mods menu).

- **Showroom**, at the dealership in Pillbox Hill (the car blip): 48 cars in eight classes, from
  a $4000 scooter to a $1,000,000 supercar. Test drive any of them for a minute, or buy it: it
  waits outside with your character's plate. Five cars stand in the showroom while you are near.
- **Sell this car**: drive any car to the dealership: 40% of its price, less for damage (cars not
  on the list by class).
- **Garage**: every car you bought (up to 12): have one delivered to the nearest road, or store
  the one you drive (its colours are kept).

Each of the three characters has their own garage; money is the character's (this changes your
save).

`dealer_test.lua` checks every catalogue car is in the 360 data, then buys, stores, delivers,
sells and test drives (`tools/scripts/run_tests.sh ... dealer`); the money it moves is put back.
