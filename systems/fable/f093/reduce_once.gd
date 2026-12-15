extends RefCounted
## [F093] SphereField.reduce_to with the leftover rule asked once instead of after every piece.
##
## reduce_to(cell, left) removes a cell's pieces one by one until the cell is `left` full. Each
## removal runs the leftover rule (SphereField._leftover_flip): once the cell is 80% cleared it
## asks leftover_check, per live piece, whether Lumi could still find it. In the game that check
## is HexLeftovers.findable, about 2.4 ms a call on Verdance, and between 80% and 95% it is asked
## again after every single piece: about 30 times for a 200-piece cell, 70 to 100 ms for one
## cell written clean in one call (a base keeper, a far crew near Lumi, Garden Marks).
##
## Here the pieces go first and the rule is asked once, on what is left. The outcome is the same:
## the rule only ever looks at live pieces, and the live pieces at the end are among those alive
## at any earlier point, so "nothing findable is left" earlier implies the same at the end; and
## the original asks after the last removal too. tests/test_fable_093.gd compares the two on twin
## fields, cell by cell and piece by piece.
##
## The same change inside SphereField (a hold flag instead of swapping the callable) is the
## candidate patch in docs/fable/F093.md.


## Returns the pieces removed by the walk, as SphereField.reduce_to does (pieces swept by a flip
## are reported by the field's own hex_swept signal in both versions).
static func reduce_to(field: SphereField, cell: int, left: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	if field.materialized[cell] == 0:
		return out
	var check: Callable = field.leftover_check
	field.leftover_check = _findable  # the rule cannot fire while the pieces go
	for pid: int in field.pieces_in(cell):
		if field.removed_fraction(cell) >= 1.0 - left - 0.001:
			break
		if field.piece_alive[pid] == 1:
			field.remove_piece(pid)
			out.append(pid)
	field.leftover_check = check
	if not out.is_empty() and field._leftover_flip(cell):  # the rule, once (as remove_piece's tail)
		field.sweep_cell(cell)
		field.clear_junk_landmark(cell)
	return out


static func _findable(_pid: int) -> bool:
	return true
