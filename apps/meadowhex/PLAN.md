# Play and progression

The player builds a village by matching adjoining edges. An edge can be meadow, forest, village, wheat, river or railway. Land can touch a different land type without a bonus. A route facing an occupied edge requires its own type. Unoccupied exits are legal. Tile orientation is clockwise in six steps, starting from east. A connected component crosses matching edges only.

| Interaction | Outcome |
|---|---|
| Placement | 5 points plus 10 per match |
| Six matches | 120 more points and three tiles, plus a discovery |
| Forest 6 | Cherry shrine and four tiles |
| Seal a forest, wheat or village cluster of at least four tiles | 50 points and one tile per closed cluster |
| Starter wheat 4 | Mill and five tiles |
| Wheat 5 | Mill and five tiles |
| Village 4 | Clock tower and six tiles |
| River 4 | Lighthouse and four tiles |
| Railway 4 | Steam station and five tiles |

A fraction on the map marks an open quest. Reach or exceed its goal. An equals sign marks an exact quest. Reach the target size and surround every exposed edge of that terrain. Overshooting or sealing too early expires the task without deducting points or blocking the chapter. From chapter 4 onward, eligible land quests can be exact.

The first chapter starts with a field of three. The suggested sequence scores 35 points, then 25 after one turn, then 15 and a five-tile windmill reward. Other legal moves remain available. The second requires the windmill. The third requires a golden placement, with an exact center opening and new route pieces. Later chapters vary the map, stock, goal, starting orientation, seed and quest. The four ten-chapter groups are Sunlit Meadow, Sakura Valley, Alpine Snow and Oasis Dunes. Completing a chapter unlocks the next. The free storefront path includes chapters 1–3 and one daily board. The shopless domestic H5 build permits full chapter progression. Full Unlock adds continued chapter access, Zen, the cherry theme and unlimited daily attempts. The standalone theme is a cosmetic option for a new game.

A first win earns three stars. A first loss earns one. Check-ins give 1, 1, 2, 1, 2, 2 and 3 redraws in a repeating cycle that survives skipped days. Every fifth chapter gives five redraws. A first wonder gives two. Inventory has no artificial cap. Undo is free. Reward videos appear only after a loss on supported domestic hosts and grant three tiles after full completion, up to six times per UTC day.

The game uses small wooden taps for ordinary actions, ascending tones for clusters and a longer chord with a warm ring for a miracle, wonder or win. System motion preferences and in-game controls suppress movement and bright accents. The renderer caches terrain sprites separately from the animated layers. The portrait scene is the start screen, with a single start action. The postcard is a fresh render of game data only.

## Persistence boundaries

Content version 1.1.0 keeps schema 1. Older hands and undo frames retain their terrain and orientation. Migration reconstructs the second upcoming tile from the saved seed and treats legacy quests as open. A saved guide completion flag prevents repeated introductions.

A versioned local record stores independent chapter, daily and Zen games. Each commit writes a complete primary value then mirrors it to a backup. Recovery handles invalid JSON and invalid nested states. Corrupt boards can be discarded while preserving valid progression. The local receipt ledger prevents replay through undo or duplicate callbacks. Clock checks compare UTC against the last accepted time and a monotonic session baseline. A long gap over two days holds calendar rewards until a stable minute of foreground time has elapsed. An offline client cannot distinguish every clock change across restarts or prevent deliberate edits to local storage.
