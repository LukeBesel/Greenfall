extends GutTest
## O084: magnet reach versus lift limits with mixed heavy debris. A piece Lumi
## cannot lift must never take a pull slot or a scoop/Auto Collect pick, and
## must never cost a legal (liftable) pickup. Production selectors only; see
## systems/opus/o084/heavy_block_search.gd for the mixed-vs-clean method.

const Search := preload("res://systems/opus/o084/heavy_block_search.gd")
const SEEDS := [4471, 1, 77, 2024]

var _saved_upgrades: Dictionary
var _saved_research: Variant


func before_each() -> void:
	_saved_upgrades = GameState.upgrades.duplicate(true)
	_saved_research = GameState.flags.get("research")


func after_each() -> void:
	GameState.upgrades = _saved_upgrades
	if _saved_research == null:
		GameState.flags.erase("research")
	else:
		GameState.flags["research"] = _saved_research


## The state the question needs is reachable on data: Field Magnet research
## adds magnet_radius with no Lift Strength prerequisite, while the Magnetizer
## upgrade itself requires Lift Strength 2 (= SIZE_LARGE, nothing is heavy).
func test_magnet_with_partial_lift_is_a_reachable_state() -> void:
	assert_eq(int(Economy.upgrade_defs["magnet_arm"]["requires"].get("lift_strength", 0)), 2,
		"Magnetizer needs Lift Strength 2: with it nothing is too heavy")
	GameState.upgrades = {}
	assert_eq(Pace.lift_class(), Pace.SIZE_SMALL)
	GameState.upgrades = {"lift_strength": 1}
	assert_eq(Pace.lift_class(), Pace.SIZE_MEDIUM)
	GameState.upgrades = {"lift_strength": 2}
	assert_eq(Pace.lift_class(), Pace.SIZE_LARGE)
	GameState.upgrades = {}
	# Fixture: research marked done directly (not earned play).
	GameState.flags["research"] = {"done": ["scoop_beam", "wide_beam", "bigger_hopper", "auto_sort", "field_magnet"]}
	assert_almost_eq(Economy.stat("magnet_radius"), 0.8, 0.001, "Field Magnet pulls at Lift 0")
	assert_eq(Pace.lift_class(), Pace.SIZE_SMALL)


## Minimal adversarial case: a wall of heavy pieces closer than one small piece,
## in front, behind and on the sides of the mouth, more heavy pieces than slots.
func test_heavy_wall_never_takes_the_pick_or_the_pull_slot() -> void:
	var s := Search.new()
	s.setup(4471)
	var cells := s.mixed_cells(1)
	assert_eq(cells.size(), 1)
	var cell: int = cells[0]
	var f := s.field
	var origin := s.origin_in(cell, Vector2.ZERO)
	var fwd := s.heading(origin, 0.0)
	var ids := f.pieces_in(cell)
	assert_gt(ids.size(), 8, "the cell has enough pieces to rebuild")
	f.piece_alive.fill(0)
	var right := fwd.cross(origin.normalized())
	var at := func(pid: int, off: Vector3, size: int) -> void:
		f.piece_alive[pid] = 1
		f.piece_size[pid] = size
		f.piece_embed[pid] = 0.0
		f.piece_hex[pid] = cell
		s.view.move_piece(pid, (origin + off).normalized() * (origin.length() - 0.2))
	# Six heavy pieces at 0.4-1.2 m all around, one small piece 2.0 m ahead.
	for i: int in 6:
		at.call(ids[i], fwd.rotated(origin.normalized(), TAU * i / 6.0) * (0.4 + 0.15 * i), Pace.SIZE_LARGE)
	var small := ids[6]
	at.call(small, fwd * 2.0 + right * 0.1, Pace.SIZE_SMALL)
	var reach := Economy.base_stat("scoop_reach")
	var width := Economy.base_stat("scoop_width")
	assert_eq(Pace.find_scoop_target(f, origin, fwd, reach, width, Pace.SIZE_SMALL), small, "held scoop skips the heavy wall")
	assert_eq(Pace.MagnetArm.nearest_loose(f, origin, reach, Pace.SIZE_SMALL), small, "Auto Collect skips the heavy wall")
	# One pull slot only (the tightest limit): it still goes to the small piece.
	var arm := Pace.MagnetArm.new()
	var before := f.piece_pos.duplicate()
	arm.step(f, s.view, origin, reach + 0.8, 1.0 / 60.0, 1, Pace.SIZE_SMALL)
	assert_eq(arm._ids, PackedInt32Array([small]))
	assert_ne(f.piece_pos[small], before[small], "the small piece moves")
	for i: int in 6:
		assert_eq(f.piece_pos[ids[i]], before[ids[i]], "heavy pieces are never pulled")
	# The same with Lift II: the large pieces become the nearer, legal targets.
	assert_ne(Pace.MagnetArm.nearest_loose(f, origin, reach, Pace.SIZE_LARGE), small)
	s.free_view()


## Bounded search over seeded fields: production pieces as laid, Lift 0 and
## Lift I, Field Magnet (0.8 m) and a stronger 0.8 + 3.6 m arm, held scoop
## and Auto Collect. Heavy pieces must change nothing for liftable pieces.
func test_seeded_mixed_fields_lose_no_legal_pickup() -> void:
	var total := {}
	var reach := Economy.base_stat("scoop_reach")
	var width := Economy.base_stat("scoop_width")
	for sd: int in SEEDS:
		var s := Search.new()
		s.setup(sd)
		var cells := s.mixed_cells(5)
		assert_gt(cells.size(), 2, "seed %d has mixed cells" % sd)
		var r: Dictionary = s.search(cells, [Pace.SIZE_SMALL, Pace.SIZE_MEDIUM], [0.8, 4.4], reach, width, 3, 8, 2.0, 60, 3.0)
		print("[o084] seed %d cells %s %s" % [sd, str(cells), str(r)])
		for k: String in r:
			if r[k] is int:
				total[k] = int(total.get(k, 0)) + int(r[k])
		assert_eq(r["first"], {}, "seed %d first counterexample" % sd)
		s.free_view()
	print("[o084] total %s" % str(total))
	assert_gt(int(total["with_heavy_in_reach"]), 50, "the search is not vacuous: heavy pieces inside scoop reach")
	assert_gt(int(total["with_heavy_in_magnet"]), 50, "heavy pieces inside magnet reach")
	assert_gt(int(total["manual_taken"]) + int(total["magnet_taken"]), 200, "liftable pickups exercised")
	assert_eq(int(total["blocked_manual"]), 0, "held scoop: no liftable pickup lost to a heavy piece")
	assert_eq(int(total["blocked_passive"]), 0, "Auto Collect: none lost")
	assert_eq(int(total["blocked_magnet"]), 0, "magnet + pickup: none lost")
	assert_eq(int(total["heavy_slots"]), 0, "no heavy piece ever holds a pull slot")
	assert_eq(int(total["heavy_selected"]), 0, "no heavy piece is ever selected")
	assert_eq(int(total["position_diffs"]), 0, "liftable pieces end in exactly the same places")
