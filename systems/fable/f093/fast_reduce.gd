extends RefCounted
## F093 candidate. SphereField.reduce_to with the leftover rule asked once,
## after the pieces are taken, in place of once per piece.
##
## Why: between 80% and 95% cleared, every remove_piece runs the leftover rule
## (SphereField._leftover_flip), and in the game that rule's test is
## HexLeftovers.findable: a ray and a shape query against the world, about
## 2.3 ms a call. A robot finishing a tile near Lumi removes about 30 pieces in
## that band in one call, so one tile costs about 70 ms of physics queries whose
## answers cannot change the outcome.
##
## Same end state as the shipped loop (tests/test_fable_093.gd compares them):
## if the rule would have fired part way, every piece still alive then was not
## findable, the pieces alive at the end are among them, so asking at the end
## fires it too. If it would not have fired after the last piece, it does not
## fire here either, because that is the same question on the same pieces.
## The one difference is which list a piece is reported in: more of them come
## back from this call and fewer through hex_swept.
##
## Not wired. Codex owns planet/orbit/sphere_field.gd; the same change as a
## diff for that file is in docs/fable/F093.md.

const ALL_FINDABLE := "_all_findable"


static func _all_findable(_pid: int) -> bool:
	return true


## Drop-in for field.reduce_to(cell, left). Returns the pieces it removed.
static func reduce_to(field: Object, cell: int, left: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	if field.materialized[cell] == 0:
		return out
	var rule: Callable = field.leftover_check
	# With a test that calls every piece findable, the rule can only fire when
	# no piece is left alive, which costs no query.
	field.leftover_check = Callable(load("res://systems/fable/f093/fast_reduce.gd"), ALL_FINDABLE)
	for pid: int in field.pieces_in(cell):
		if field.removed_fraction(cell) >= 1.0 - left - 0.001:
			break
		if field.piece_alive[pid] == 1:
			field.remove_piece(pid)
			out.append(pid)
	field.leftover_check = rule
	if not out.is_empty() and field.hex_clean[cell] == 0 and field._leftover_flip(cell):
		field.sweep_cell(cell)
		field.clear_junk_landmark(cell)
	return out
