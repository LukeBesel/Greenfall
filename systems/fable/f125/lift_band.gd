extends RefCounted
## [F125 follow-up] "Lift Strength I should finish some hexes" (Lucas, 15 Dec 2026).
##
## Today the start area (StartArea.radius_m, 50 m) holds only small pieces and every hex beyond
## it holds large pieces worth more than the 5% that may stay behind, so Lift I finishes nothing
## that Lift 0 cannot. The proposal is a second ring, the same kind of rule as
## SphereField.small_only: out to `radius_m` from the pad no piece is larger than medium.
## Lift 0 keeps its 50 m, Lift I gets the ring, Lift II and the crew get the rest.
##
## This file only works out the ring and stands in for the swap on a laid-out field (a large
## piece becomes a medium one of the same volume), so the game's own remove_piece and 95% rule
## can be run against it. Not wired into the game.

const RADIUS_M := 80.0  # proposed, see docs/fable/F125.md


## Hexes of the ring: within radius_m of the pad, outside the small-only start area.
static func cells(field: SphereField, pad: int, radius_m: float = RADIUS_M) -> Dictionary:
	var out: Dictionary = {}
	for c: int in field.grid.cells_within(field.grid.centers[pad], radius_m, pad):
		if not field.small_only.has(c):
			out[c] = true
	return out


## Stands in for the layout swap: every large piece in the ring counts as medium.
## Returns how many pieces changed.
static func apply(field: SphereField, ring: Dictionary) -> int:
	var changed := 0
	for h: int in ring:
		if h >= field.hex_pieces.size() or field.is_water(h):
			continue
		if field.materialized[h] == 0:
			field.materialize(h)
		for pid: int in field.pieces_in(h):
			if field.piece_alive[pid] == 1 and Pace.piece_size(field, pid) > Pace.SIZE_MEDIUM:
				field.piece_size[pid] = Pace.SIZE_MEDIUM
				changed += 1
	return changed
