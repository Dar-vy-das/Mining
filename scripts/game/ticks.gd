class_name Ticks
extends RefCounted
## The game is tick-based: nothing happens while the car stands still. The
## car's actions spend ticks, and the worm takes one turn for every
## Worm.TICKS_PER_TURN ticks spent (Worm.add_ticks):
## - MOVE for every cell the car moves into (left, right, up, down); a
##   fall pays MOVE for its first row (so digging down, a 1-row drop per
##   block, costs a full move) and FALL_ROW (half a move) for every row after;
## - DRILL_HIT for every drill hit (harder rock needs more hits, so it costs
##   more ticks; drill power saves ticks).
## Digging a dirt row (3 hits + a move) costs ~1.1 worm turns, driving one
## cell 0.8; stone (9 hits) ~1.7, granite ~2.4.

const MOVE := 8
## Every row of a fall after the first.
const FALL_ROW := 4
const DRILL_HIT := 1
