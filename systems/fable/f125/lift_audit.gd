extends RefCounted
## [F125] What a section's last hexes need when the pieces left are too heavy, and the next job
## that can really be done. Domain code only, not wired into the game.
##
## The game's rules this reads (core/pace.gd, planet/orbit/sphere_field.gd):
## - Lumi lifts pieces up to his Lift Strength (0 small, 1 medium, 2 large). Robots take any piece.
## - A hex counts clean at 95% removed (remove_piece), so up to 5% may stay behind.
## - Pace.hex_clearable(field, h, lift): the pieces too heavy for `lift` fit inside that 5%.
##
## Nothing here changes a count. `fallback` only names a job; the hex still has to be cleaned by
## the game's own paths before any section, yard or planet number moves.

const HEX := "hex"      # a hex in the section that the current Lift can finish
const CREW := "crew"    # nothing left for Lumi; a robot that can get there can finish it
const LIFT := "lift"    # nothing left for Lumi and no robot can get there: this Lift level is needed
const DONE := "done"    # no counted trash left in the section


## Takes every piece of hex h that `lift` can take, through the field's own remove_piece (which
## applies the 95% rule and the leftover rule). Returns what is left.
static func solo_clean(field: SphereField, h: int, lift: int) -> Dictionary:
	if field.materialized[h] == 0:
		field.materialize(h)
	for pid: int in field.pieces_in(h):
		if field.is_clean(h):
			break
		if field.piece_alive[pid] == 1 and Pace.piece_size(field, pid) <= lift:
			field.remove_piece(pid)
	var heavy := 0
	for pid: int in field.pieces_in(h):
		if field.piece_alive[pid] == 1:
			heavy += 1
	return {"clean": field.is_clean(h), "removed": field.removed_fraction(h), "heavy_left": 0 if field.is_clean(h) else heavy}


static func _counts(field: SphereField, h: int) -> bool:
	return not field.is_water(h) and field.hex_hub[h] == 0 and not field.locked.has(h)


## Whether `lift` has anything to take in hex h (laid out if needed).
static func has_work(field: SphereField, h: int, lift: int) -> bool:
	if field.is_clean(h) or not _counts(field, h):
		return false
	if field.materialized[h] == 0:
		field.materialize(h)
	for pid: int in field.pieces_in(h):
		if field.piece_alive[pid] == 1 and Pace.piece_size(field, pid) <= lift:
			return true
	return false


## Hex h is unfinished, `lift` can take nothing more from it, and what is left keeps it under the
## clean line (Pace.hex_stuck with the Lift level given instead of read from the save).
static func stuck(field: SphereField, h: int, lift: int) -> bool:
	if field.is_clean(h) or not _counts(field, h):
		return false
	return not has_work(field, h, lift) and not Pace.hex_clearable(field, h, lift)


## The Lift level that lets hex h reach the clean line (Pace.hex_need from a given level).
static func need(field: SphereField, h: int, lift: int) -> int:
	for lv: int in range(lift + 1, Pace.SIZE_LARGE + 1):
		if Pace.hex_clearable(field, h, lv):
			return lv
	return Pace.SIZE_LARGE


## The next job in a section for Lumi at `lift`. order: the section's hexes, nearest first.
## crew_reaches: func(hex) -> bool, whether a robot can get to that hex now (false for the East
## Bank before the bridge, or when no robot is hired).
static func fallback(field: SphereField, order: PackedInt32Array, lift: int, crew_reaches: Callable) -> Dictionary:
	var left := 0
	var for_crew := PackedInt32Array()
	var lowest := Pace.SIZE_LARGE + 1
	for h: int in order:
		if field.is_clean(h) or not _counts(field, h):
			continue
		left += 1
		if has_work(field, h, lift):
			return {"job": HEX, "hex": h, "finishes": Pace.hex_clearable(field, h, lift)}
		if crew_reaches.is_valid() and bool(crew_reaches.call(h)):
			for_crew.append(h)
		lowest = mini(lowest, need(field, h, lift))
	if left == 0:
		return {"job": DONE}
	if not for_crew.is_empty():
		return {"job": CREW, "hexes": for_crew, "left": left}
	return {"job": LIFT, "level": lowest, "left": left}
