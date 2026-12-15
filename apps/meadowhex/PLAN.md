# Play and progression

The player builds a village by matching adjoining edges. An edge can be meadow, forest, village, wheat, river or railway. Land can touch a different land type without a bonus. A route facing an occupied edge requires its own type. Unoccupied exits are legal. Tile orientation is clockwise in six steps, starting from east. A connected component crosses matching edges only.

| Interaction | Outcome |
|---|---|
| Placement | 5 points plus 10 per match |
| Six matches | 120 more points and three tiles, plus a discovery |
| Forest 6 | Cherry shrine and four tiles |
| Seal a forest, wheat or village cluster of at least four tiles | 50 points and one tile per closed cluster |
| Starter wheat 3 (whole fields) | Mill and five tiles |
| Wheat 5 | Mill and five tiles |
| Village 4 | Clock tower and six tiles |
| River 4 | Lighthouse and four tiles |
| Railway 4 | Steam station and five tiles |

A fraction on the map marks an open quest. Reach or exceed its goal. An equals sign marks an exact quest. Reach the target size and surround every exposed edge of that terrain. Overshooting or sealing too early expires the task without deducting points or blocking the chapter. From chapter 4 onward, eligible land quests can be exact.

Every chapter ends as soon as the score fills the gold meter, including on the final tile. Chapter 1 starts with wheat, forest and village. The starter task counts whole wheat tiles connected through wheat edges. The suggested moves earn 15, 25 and 25 points and a windmill worth five extra tiles. Mixed tiles earn edge points without counting as whole fields. Chapter 2 starts with five tiles and a four-field exact quest whose closure awards 50 points and one tile in addition to the mill. Chapter 3 introduces transport and the six-edge opening. Chapters 4–100 grow seeded islands of five to eight tiles. Chapters ending in 5 ease the target. Multiples of ten raise it. The four Atlas tabs cover Sunlit Meadow (1–25), Sakura Valley (26–50), Alpine Snow (51–75) and Oasis Dunes (76–100). Completing a chapter unlocks the next. The free storefront path includes chapters 1–5 and one daily board. The shopless domestic H5 build permits full chapter progression. Full Unlock adds continued chapter access, Zen, the cherry theme and unlimited daily attempts. The standalone theme is a cosmetic option for a new game.

A first win earns three stars. A first loss earns one. The starter inventory includes the first check-in. Players receive three Hints, two Redraws, one Wild and one Rescue. Later check-ins follow a repeating seven-day cycle that survives skipped days. Hints follow 1, 1, 1, 2, 1, 1, 2 and Redraws follow 1, 1, 2, 1, 2, 2, 3. Days 3 and 7 award a Wild. Days 5 and 7 award a Rescue. Each fifth chapter awards three Hints, five Redraws, two Wilds and two Rescues. A first miracle gives one of each. A new wonder gives the same plus one extra Redraw. Balances have no artificial cap. Optional domestic videos share a six-per-day limit. At zero balance they provide two Hints, Redraws or Wilds, or revive a lost board with five tiles. Only full views pay out.

Hints compare legal placements and rotations by completed quests, miracles, closed clusters and then matching edges. A recommendation only spends once per draw index in a game. Undo is free and preserves the paid indices. Redraw advances the draw even at full stock. Practice uses its own free hints and has no paid actions or rewards.

The game uses small wooden taps for ordinary actions, ascending tones for clusters and a longer chord with a warm ring for a miracle, wonder or win. System motion preferences and in-game controls suppress movement and bright accents. The renderer caches terrain sprites separately from the animated layers. The portrait scene is the start screen, with a single start action. The postcard is a fresh render of game data only.

## Persistence boundaries

Content version 1.3.0 keeps schema 1. Missing balances receive their starter quantities. Existing zeros remain zero. Legacy boards retain their current targets and terrain until completion or reset. The Starter Bundle grants once per local ledger even if a restore arrives under another transaction ID. Older hands and undo frames retain their terrain and orientation. Migration reconstructs the second upcoming tile from the saved seed and treats legacy quests as open. A saved guide completion flag prevents repeated introductions.

A versioned local record stores independent chapter, daily and Zen games. Each commit writes a complete primary value then mirrors it to a backup. Recovery handles invalid JSON and invalid nested states. Corrupt boards can be discarded while preserving valid progression. The local receipt ledger prevents replay through undo or duplicate callbacks. Clock checks compare UTC against the last accepted time and a monotonic session baseline. A long gap over two days holds calendar rewards until a stable minute of foreground time has elapsed. An offline client cannot distinguish every clock change across restarts or prevent deliberate edits to local storage.
