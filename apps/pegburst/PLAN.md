# PegBurst design

## Player loop

One thumb controls placement, horizontal aim, launch and rescue. Each table has eight rounds, with the eighth target acting as the boss. A draft precedes the first ball of every round. Three launch balls are available, and meeting the target ends that round after the active cascade. A loss still earns gear badges when leaving the result. Every ten badges unlocks another starting peg arrangement up to four. The UTC Daily challenge fixes the table, seed, starter and offers. Daily records are local. Sharing is voluntary.

| Table | Physical identity | Access |
| --- | --- | --- |
| Walnut Parlor | 640 units/s², regular spacing | Free forever |
| Neon Arcade | 730 units/s² | Full or expansion |
| Brass Clockwork | 570 units/s², shifted rows | Full |
| Magma Foundry | 800 units/s², uneven sockets | Full |
| Zero-G Orbital | 395 units/s² | Full |

Split adds two orbs. Crit raises the multiplier and chains to neighbors. Magnet attracts and doubles orb value up to eight, with a short cooldown to release trapped balls. Flame ignites adjacent pegs. Place a compatible peg within 65 units to fuse it with the first matching neighbor. The partner socket becomes reusable.

| Pair | Wonder |
| --- | --- |
| Split + Flame | Meteor Forge |
| Crit + Magnet | Storm Coil |
| Flame + Magnet | Solar Magnet |
| Crit + Split | Nova Prism |

Spark starts at double multiplier. Goldsmith adds ten percent to scores. Orbiter doubles starting orb value. Twins launches two balls. Endless repeats eight-round cycles with increasing targets. Reaching a full board reopens the least-used socket.

## Cabinet and feedback

Canvas coordinates span 360 by 780. The fixed-step board starts 96 units below the top. Art uses a cached wood texture, gradient metal, cut gems, a title plaque and capped live effects. The DOM supplies accessible localized controls. Audio comes from short pentatonic envelopes and a separate music loop. A hit emits three sparks, a chain ten and a large event 32. Large events pause simulation for eight display frames. Motion and flash controls are independent. An OS reduced-motion request suppresses both classes of effects.

A shot uses 60 physics steps per simulated second at every speed. The engine retains at most 48 balls. Extra children become one score pulse per step. The renderer caps live sparks at 144, hits at 20 and arcs at eight. Offline saves contain one current run, one backup, settings, daily records and claim keys.

## Purchases and rewards

Products share the prefix `com.laura.pegburst.`. Prices below are US reference prices. Live checkout uses store-provided prices.

| Suffix | Reference | Benefit |
| --- | --- | --- |
| full_unlock | $4.99 | Tables 2–5, all four characters, Endless Overdrive and custom seeds |
| table_pack_1 | $1.99 | Neon Arcade and 20 optional modifiers across four peg types and five levels |
| reroll_pack_s | $0.99 | Five draft refreshes |
| reroll_pack_l | $2.99 | Twenty draft refreshes |

The optional expansion overlaps the full unlock on table 2. Its modifiers are separate. A refresh previews the next three choices and never awards random permanent property. The first run of the UTC day adds one refresh and two badges. A first table win adds five badges. CN has no purchase UI. Only a completed, opted-in CN video can grant a rescue after loss, once per eligible run and six times per UTC day. Daily excludes videos, refreshes and paid modifiers.

The storage ledger rejects duplicate keys. Backward clock changes beyond one minute block timed claims. A forward gap over 48 hours starts a one-day observation window. This can defer a legitimate returning player's reward. Offline checks cannot establish trusted time or prevent deliberate local data editing.
