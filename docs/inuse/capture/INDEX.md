# Ladder outline/collision capture index (Phase 1, 2026-12-05)

Captured with `tmp/ladder_capture.tscn` (`--debug-collisions`, 960x540, zoom 1). Re-run: `Godot.exe --path . --debug-collisions res://tmp/ladder_capture.tscn -- <scene> <out_dir> ladder:<Node> pt:<name>:<x>:<y>[:<zoom>]`.
Coordinates are global, read off the shots (±10 px). Nothing was changed in the game. The problem types are what the capture bots reported; the items marked *verify* are not yet confirmed.

Player-top test: the player is dropped 40 px left and right of the ladder-shape top, then physics runs for 90 frames. The player origin rests ~27 px above the floor. A fall in the cave means there is no floor within 40 px of the ladder centre (an open shaft), not necessarily a bad step-off.

## Ladder shape extents (measured)

| Zone | Ladder | Shape top | Shape bottom |
|---|---|---|---|
| Cemetery | LadderToZoneB | (7230, 620) | (7230, 876) |
| OuterGraveyardMoonlit | Level/Ladder (shape offset to art: x 7631.5, not the node x 7865) | (7631.5, 187) | (7631.5, 631) |
| cemetery_road | MouthLadder | (-6180, 1370) | (-6180, ~2378) |

## Problems

| Screenshot | Zone | Coordinates | Type | Note |
|---|---|---|---|---|
| cemetery_road/MouthLadder_top.png | cemetery_road | -6180, 1300 | collision ≠ art | Ceiling slab collision bottom ~1300, only ~70 px above ladder top; art outline ~1285 |
| cemetery_road/Mouth_ceiling.png | cemetery_road | -6090, 1285 | step | Dark lip under ceiling slab (x -6270..-6000) hangs ~15 px below outline, no collision |
| cemetery_road/MouthLadder_top.png | cemetery_road | -6360, 1330 | sharp corner | Slab left corner meets wall at a vertical seam; thin dark gap at x ~-6355 |
| cemetery_road/Mouth_leftledge.png | cemetery_road | -6180, 1425 | step | Floors beside shaft ~55 px below ladder top; left ledge (x -6360..-6295) narrow |
| cemetery_road/Burrow_strip.png | cemetery_road | -6885..-6880, 2603..2677 | collision ≠ art | **Rock57** (UndergroundNetwork/Collision) 5 px sliver, no art (verified in tscn) |
| cemetery_road/BurrowLoopLadder_top.png | cemetery_road | -6900, 2700 | step | Three stacked stair steps left of ladder (Rock57 staircase), slope ends ~35 px from ladder |
| cemetery_road/BurrowLoopLadder_top.png | cemetery_road | -6848, 2540 | sharp corner | Right rock block top (~y 2405) hard rectangular corner, art differs |
| cemetery_road/BurrowLoopLadder_bottom.png | cemetery_road | -6820, 2830 | collision ≠ art | Small slab x -6877..-6770 beside ladder without art outline *verify* |
| cemetery_road/BurrowLoopLadder_bottom.png | cemetery_road | -6690, 2995 | sharp corner | Boxy ~100 px ledge mid-shaft *verify* |
| cemetery_road/Hollow_top.png | cemetery_road | -6832, 4480 | collision ≠ art | Box ledge x -6872..-6765, y 4455..4510, no art outline *verify* |
| cemetery_road/HollowLadder_top.png | cemetery_road | -6832, 4615 | step | Floors on both sides ~25 px below ladder top; shaft wider than ladder |
| cemetery_road/HollowLadder_bottom.png | cemetery_road | -6832, 5166 | sharp corner | Ceiling hole x -6872..-6792 boxy, wider than ladder (floor flush with bottom: OK) |
| cemetery_road/DeepSpineLadder_top.png | cemetery_road | -4872, 2525 | gap | 1 px notch at right end of left floor; step down at x -5075 |
| cemetery_road/DeepSpine_step.png | cemetery_road | -4872, 2650 | step | Right shelf ends in a notch at ladder; wall below recessed ~70 px |
| cemetery_road/DeepSpine_ceiling.png | cemetery_road | -4892, 2400 | sharp corner | Ceiling block drops ~220 px with hard corner; small notch at its base |
| cemetery_road/DeepSpineLadder_bottom.png | cemetery_road | -4872, 3528 | collision ≠ art | Floor slab x -5100..-4640 with odd rounded right end |
| cemetery_road/CoinCacheLadder_top.png | cemetery_road | -6930, 2200 | collision ≠ art | No floor beside ladder top; ladder in open cave *verify* |
| cemetery_road/CoinCacheLadder_top.png | cemetery_road | -6880, 2470 | sharp corner | Right wall slopes in to a sharp tip |
| cemetery_road/CoinCacheLadder_bottom.png | cemetery_road | -6930, 2440 | gap | Second ladder starts ~170 px lower at x -6840; no floor at either end *verify* |
| cemetery_road/EntryA_top.png | cemetery_road | -832, 664 | sharp corner | Ladder passes a 56 px hole in slab; slab top flush with ladder top; square hole edges |
| cemetery_road/EntryA_bot.png | cemetery_road | -832, 1024 | gap | Ladder ends ~66 px above room floor (y ~1090) |
| cemetery_road/EntryB_top.png | cemetery_road | -608, 2214 | sharp corner | Ladder through 80 px slab hole; diagonal seam in left slab collision |
| cemetery_road/EntryB_bot.png | cemetery_road | -608, 2614 | gap | Ladder bottom ~14 px above room floor (y ~2628) |
| Cemetery/LadderToUpperRoute_top.png | Cemetery | 3138, 492 | gap | Ladder cuts a seam in the platform top (art seam at x 3138) |
| Cemetery/LadderToUpperRoute_bottom.png | Cemetery | 3138, 748 | step | Ladder bottom at ground line; ground art has a small bump there |
| Cemetery/LadderToZoneAEast_top.png | Cemetery | 6658, 148 | gap | Ladder splits the platform floor into two halves, art seam |
| Cemetery/LadderToZoneB_top.png | Cemetery | 7180..7284, 620 | gap | 2-tile platform with a seam where the ladder passes |
| Cemetery/LadderToZoneB_top.png | Cemetery | 7130..7330, 640..760 | collision ≠ art | Large blue rect over pillars/ladder with no art (may be an Area2D, not terrain) *verify* |
| Cemetery/LadderToZoneB_bottom.png | Cemetery | 7130..7330, 876 | collision ≠ art | Rect bottom 876 vs island art top ~870 |
| OuterGraveyardMoonlit/Ladder_top.png | OuterGraveyardMoonlit | 7531 / 8041, 179 | sharp corner | Platform rect top corners square, poke past the rounded grass edge |
| OuterGraveyardMoonlit/Ladder_top.png | OuterGraveyardMoonlit | 7531 / 8041, 289 | collision ≠ art | Platform rect bottom corners overhang air beside rounded rock underside |
| OuterGraveyardMoonlit/Ladder_mid.png | OuterGraveyardMoonlit | 7631, 410 | collision ≠ art | Platform rect bottom flat; art underside rounded and ragged |
| OuterGraveyardMoonlit/Ladder_top.png | OuterGraveyardMoonlit | 7631, 187 | step | Ladder shape top at grass line, art starts ~25 px lower; floor ~11 px above shape top |
| OuterGraveyardMoonlit/Ladder_bottom.png | OuterGraveyardMoonlit | 7631, 631 | gap | Shape ends ~5 px below last rung; no landing reported below *verify* |

## Player at ladder top (`*_player_top.png`)

| Zone | Ladder | Result |
|---|---|---|
| Cemetery | LadderToUpperRoute / LadderToZoneAEast / LadderToZoneB | Lands on top floor both sides (dy -27.2 = standing) |
| OuterGraveyardMoonlit | Ladder | Lands both sides (y 149.2), floor ~11 px above shape top |
| cemetery_road | BurrowLoopLadder, DeepSpineLadder | Left side lands (dy 29.7 / 18.0); right side falls to bottom |
| cemetery_road | MouthLadder, HollowLadder, CoinCacheLadder | Falls both sides (no floor within 40 px; open shaft) |
| cemetery_road | both EntryLadders | Not tested (two nodes share the name EntryLadder) |

## Open questions from the plan

- **Screenshot 2:** the thin blue strip is collision polygon **Rock57** (`UndergroundNetwork/Collision`, cemetery_road.tscn ~line 25890), the sliver x -6885..-6880, y 2602.9..2677.1 next to BurrowLoopLadder. It has no art. Verified in the tscn.
- **Screenshot 7:** not settled. In 07 the ladder top sits ~100 px below a floor line with a step on its left. No current capture shows this: MouthLadder ends in open air and both EntryLadders now reach their floor. It may show the EntryLadders before today's A2 fix (they stopped 37-48 px below the floor). The user needs to say where 07 was taken.
