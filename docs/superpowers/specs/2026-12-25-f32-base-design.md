# F32 Forward base: design

Idea 1 of `docs/IDEAS.md`. Yardstick: the forward base of Squad and Arma: somebody carries the radio, digs in, and from then on the
place is worth something to both sides.

## The decision

Near the enemy the base is a short way back to ammunition and bearers, but it is found soon. Far away it is safe and of little use.
Digging in costs money, weight and minutes; every radio call for supplies gives the place away a little more.

## What the player does

1. **Carry it there.** Base radio: 11 kg. Empty sandbags: 4 kg a bundle, one bundle is one wall of 1.7 m. Both from traders.
2. **Set it up here** (inventory, like the trip flare): the radio stands 1.2 m in front of you. Open ground, no camp within 150 m, no foe
   within 40 m. One base at a time.
3. **Fill and lay here** (inventory, on a bundle, within 25 m of the radio): 20 s of digging, in place, with empty hands; each companion
   within 10 m saves 4 s, down to 8 s. Walking away more than 2.5 m or getting hurt breaks it off, the bundle stays yours. Then a wall
   stands across your view. At most eight.
4. **Supplies** by the paper map: "Base: order supplies". 2500 RU, there after 45 minutes of the game's clock. Bearers do not come while foes
   are within 60 m. One delivery is four helpings, eight is all the place holds.
5. **Take a helping** with the use key at the radio: 60 rounds for the gun in your hands and two bandages.
6. **Pack up** by the map, within 5 m of the radio: radio and bundles are back in your pack, supplies are lost.
7. **Bearers (F20)** come to the base instead of a pickup point if it is within 250 m, and need no smoke there.

## How it is found

`exposure` from 0 to 1, raised once a minute of real time while you are on the level:

- every hostile squad within 250 m adds `0.10 * (1 - d/250)^2`; an order adds 0.15; nothing near takes 0.01 away.
- At 0.5: "Somebody has been looking at our base." The map margin always says quiet, noticed or found.
- At 1 the attack comes, by the faction whose squad was nearest. Not while a point is held (F30) and not within 6 game hours of the last.

## The attack

- You are within 120 m: one or two squads start 110 to 170 m from the base, out of sight where the ground allows it, and go for you there.
- You are farther away, or on another level: a call over the radio (if you carry one). You have 5 minutes of real time to come within 120 m;
  then they are there and it is fought out. Otherwise the base is lost.
- **Lost:** a foe within 12 m of the radio for 15 s with neither you nor a companion within 25 m of it. The radio is smashed, supplies are gone.
- **Held:** at most one of them left. Exposure back to 0.

## State

One table of plain data: place, level, id of the radio, walls `{ id }`, stock, order, exposure, attack. Ids are only trusted together with the
section name, because the game uses ids again. A change of level keeps the base; only on its own level are objects looked at.
F30's code for squads (`E.start`, `E.squad`, `E.urge`, `E.left`, `E.dismiss`) is used through its `E`; the attack has its own state and its own
`on_enemy_eval`, so that F30 stays as it is.

The radio is an object, not an item: nobody can pick it up and walk away with it.
