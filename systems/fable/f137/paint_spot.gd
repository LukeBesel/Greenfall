extends RefCounted
## F137. Where inside (or beside) its host tile a paint find may lie, using the game's own
## tests: TargetReach (dry, outside every building footprint, not steep, no solid collider,
## and a walk out) and a roof test (HexLeftovers.covered: something overhead). Not wired.
##
## The host tile and the find's id never change (F136). Only the spot is resolved, and
## only when the tile's footprints and colliders are loaded (near Lumi), as CdFinds does.

## Farthest a find may be moved off its tile's centre before the tile is called unusable.
const MAX_MOVE_M: float = 12.0


## {ok, spot, in_tile, moved_m, centre}: `centre` is why the tile's centre fails ("" if it
## does not). ok is false when no open, unroofed ground lies within MAX_MOVE_M.
## reach: TargetReach. roofed: Callable(world point) -> bool, optional.
static func resolve(reach: Object, field: Object, cell: int, roofed: Callable = Callable()) -> Dictionary:
	var centre: Vector3 = field.hex_center(cell)
	var why: String = reach.reach(centre)
	if why == "" and roofed.is_valid() and bool(roofed.call(centre)):
		why = "roof"
	var out := {"ok": false, "spot": centre, "in_tile": true, "moved_m": 0.0, "centre": why}
	# First choice: open ground inside the tile. Second: the nearest open ground at all.
	for stay: bool in [true, false]:
		var avoid := func(p: Vector3) -> bool:
			if roofed.is_valid() and bool(roofed.call(p)):
				return true
			return stay and int(field.hex_at(p)) != cell
		var spot: Vector3 = reach.open_spot(centre, avoid)
		# open_spot hands back the centre when it found nothing: test what came back.
		if reach.reach(spot) != "" or bool(avoid.call(spot)):
			continue
		var moved := spot.distance_to(centre)
		if moved > MAX_MOVE_M:
			continue
		out["ok"] = true
		out["spot"] = spot
		out["in_tile"] = int(field.hex_at(spot)) == cell
		out["moved_m"] = moved
		return out
	return out
