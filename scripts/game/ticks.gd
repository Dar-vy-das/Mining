class_name Ticks
extends RefCounted
## The game is tick-based: nothing happens while the car stands still. The
## car's actions spend ticks, and the worm takes one turn for every
## Worm.TICKS_PER_TURN ticks spent (Worm.add_ticks):
## - MOVE for every cell the car drives or flies into (left, right, up, down);
## - a fall pays MOVE for its first row (digging down drops 1 row a block)
##   and FALL_ROW (half a move) for every row after;
## - DRILL_HIT for every drill hit (harder rock needs more hits, so it costs
##   more ticks; drill power saves ticks).
## Digging takes most of the ticks: a dirt row (3 hits + the 1-row drop) is
## ~0.7 worm turns, stone (9 hits) ~1.3, granite (16) ~2.0; driving or
## flying one cell 0.4, a 10-row fall 2.2.

const MOVE := 4
## Every row of a fall after the first.
const FALL_ROW := 2
const DRILL_HIT := 1
