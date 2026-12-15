extends GutTest
## [F084] Buried-part sites against walking clearance and the detector's lookup, and the
## deterministic re-seat. F084_REPORT=1 prints the tables for docs/fable/F084.md.

const Sites := preload("res://systems/fable/f084/part_sites.gd")
const Ledger := preload("res://systems/fable/f082/part_ledger.gd")
const HOME := 100

var grid: SphereGrid


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


## A world with a keep-out; `block_m` > 0 registers one solid building block of that side at
## `home` before any hex is made.
func _world(world_seed: int, home: int, block_m: float = 0.0) -> Dictionary:
	var cells := SphereCells.new(grid.cell_count())
	var terrain := SphereTerrain.new(grid)
	var f := SphereField.new(grid, terrain, cells, world_seed)
	var ko := YardKeepOut.new()
	ko.radius = terrain.R
	f.keep_out = ko.blocks
	var w := {"field": f, "ko": ko, "home": home}
	if block_m > 0.0:
		_block(w, block_m)
	return w


func _block(w: Dictionary, side: float, at: Vector2 = Vector2.ZERO) -> void:
	var f: SphereField = w["field"]
	var d: Vector3 = grid.centers[w["home"]]
	var fr := Transform3D(SphereGrid.frame(d), f.terrain.ground(d))
	(w["ko"] as YardKeepOut).add_world("b%d" % (w["ko"] as YardKeepOut).version, [[fr, Rect2(at.x - side / 2, at.y - side / 2, side, side)]])


func _make(w: Dictionary, rings: int, reverse: bool = false) -> PackedInt32Array:
	var region := grid.cells_around(w["home"], rings)
	if reverse:
		region.reverse()
	for c: int in region:
		(w["field"] as SphereField).materialize(c)
	return region


func test_the_rolled_spot_is_the_games_spot_wherever_nothing_moved_it() -> void:
	# Holds Sites.raw_dir to SphereField._roll_parts: open ground, no buildings.
	var n := 0
	for s: int in 6:
		var w := _world(4471 + s * 37, HOME + s * 400)
		var f: SphereField = w["field"]
		for c: int in _make(w, 14):
			for i: int in f.parts_in(c):
				n += 1
				var raw := f.terrain.ground(Sites.raw_dir(f, f._part_key[i]))
				if raw.distance_to(f.part_pos[i]) > 0.01 and Sites.off_centre_m(f, i) < 8.6:
					fail_test("part %d: rolled %s, the game has %s" % [f._part_key[i], raw, f.part_pos[i]])
				assert_almost_eq(Sites.site(f, f._part_key[i]).distance_to(f.part_pos[i]), 0.0, 0.01)
	assert_gt(n, 1500)


func test_open_country_has_no_impossible_site() -> void:
	var n := 0
	var bad := 0
	for s: int in 6:
		var w := _world(4471 + s * 37, HOME + s * 400)
		var region := _make(w, 14)
		bad += Sites.audit(w["field"], region).size()
		n += Ledger.ledger(w["field"], region).size()
	assert_eq(bad, 0, "of %d parts" % n)
	if OS.get_environment("F084_REPORT") != "":
		print("F084 | open country, 6 seeds | %d parts | %d failing sites" % [n, bad])


func test_a_building_put_up_after_the_hex_was_made_is_caught_and_reseated() -> void:
	for s: int in 4:
		var world_seed := 4471 + s * 37
		var home := HOME + s * 400
		var w := _world(world_seed, home)
		var f: SphereField = w["field"]
		var region := _make(w, 6)
		assert_eq(Sites.audit(f, region).size(), 0)
		var before := Ledger.ledger(f, region)
		# Lumi digs one part, then a 40 m block goes up over the middle of the region.
		var dug := -1
		for key: int in before:
			if Sites.off_centre_m(f, before[key]["index"]) < 9.0 and grid.distance_m(key >> 2, home) < 12.0:
				dug = key
				break
		if dug >= 0:
			f.part_found[int(before[dug]["index"])] = 1
		_block(w, 40.0)
		var bad := Sites.audit(f, region)
		assert_gt(bad.size(), 0, "seed %d: parts now lie inside the building and the game does not move them" % world_seed)
		for row: Dictionary in bad:
			assert_string_starts_with(row["why"], "unreachable")
		var moved := Sites.reseat(f, region)
		assert_eq(moved.size(), bad.size())
		assert_eq(Sites.audit(f, region).size(), 0, "every site is walkable and diggable again")
		var after := Ledger.ledger(f, region)
		assert_eq(after.size(), before.size())
		for key: int in before:
			assert_eq(float(after[key]["value"]), float(before[key]["value"]))
			assert_eq(int(after[key]["type"]), int(before[key]["type"]))
			if not moved.has(key):
				assert_eq(after[key]["pos"], before[key]["pos"], "a part that was fine stays put")
		if dug >= 0:
			assert_false(moved.has(dug), "an earned find is never touched")
			assert_true(Ledger.is_claimed(f, dug))
		# Deterministic: a fresh load that knows the building from the start, made in the other
		# order, has every part exactly where the re-seat put it.
		var w2 := _world(world_seed, home)
		_block(w2, 40.0)
		var f2: SphereField = w2["field"]
		_make(w2, 6, true)
		var fresh := Ledger.ledger(f2, region)
		for key: int in moved:
			assert_almost_eq((fresh[key]["pos"] as Vector3).distance_to(moved[key][1]), 0.0, 0.01, "seed %d part %d" % [world_seed, key])
			assert_lt(Sites.off_centre_m(f, after[key]["index"]), 45.0)


func test_parts_pushed_far_out_of_a_big_block_are_found_with_the_strays_lookup() -> void:
	var missed_by_game := 0
	var total := 0
	for side: float in [60.0, 90.0, 120.0]:
		var n := 0
		var blind := 0
		var weak := 0
		for s: int in 4:
			var w := _world(4471 + s * 37, HOME + s * 400, side)
			var f: SphereField = w["field"]
			var region := _make(w, 6)
			var stray := Sites.strays(f, region)
			for row: Dictionary in Sites.audit(f, region):
				assert_false(str(row["why"]).begins_with("unreachable"), "the game's own rule keeps them walkable")
				blind += 1 if row["why"] == "cannot be dug" else 0
				weak += 1 if row["why"] == "weak signal" else 0
			for c: int in region:
				for i: int in f.parts_in(c):
					n += 1
					var p: Vector3 = f.part_pos[i]
					if f.nearest_part(p, Sites.DIG_RANGE_M) != i:
						missed_by_game += 1
					assert_eq(Sites.nearest(f, p, Sites.DIG_RANGE_M, stray), i, "block %.0f m: standing on part %d finds it" % [side, f._part_key[i]])
		total += n
		if OS.get_environment("F084_REPORT") != "":
			print("F084 | solid block %.0f m, 4 seeds | %d parts | cannot be dug %d | weak signal %d" % [side, n, blind, weak])
	if missed_by_game > 0:
		pending("SphereField.nearest_part misses %d of %d parts standing on them when a solid block of 120 m pushed them out of their hex (see docs/fable/F084.md)" % [missed_by_game, total])
