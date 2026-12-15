extends GutTest
## [F109] Crew clumping on a winding strip against a round blob at equal debris, and the
## work-spreading prototype (systems/fable/f109/work_spread.gd, not wired into the game).
## The full sweep (1,080 runs) is tools/fable/f109/sweep.sh; its tables are in docs/fable/F109.md.
## These tests pin the fixture, the prototype's rules and the direction of the measurements on
## five seeds with a fast crew (6 Scoopies and 2 Haul Bugs, Mk IV).

const Probe := preload("res://tools/fable/f109/clump_probe.gd")
const Spread := preload("res://systems/fable/f109/work_spread.gd")
const SEEDS: Array[int] = [1, 2, 3, 4, 5]
const TILES: int = 24

var _g: SphereGrid
var _rows: Dictionary = {}


func before_all() -> void:
	_g = Probe.new_grid()


func _run(sd: int, shape: String, policy: String, gate: bool = false) -> Dictionary:
	var key: String = "%d/%s/%s/%s" % [sd, shape, policy, gate]
	if _rows.has(key):
		return _rows[key]
	var sh: Dictionary = Probe.shapes(_g, sd, TILES)
	var p := Probe.new()
	var crew := p.build(_g, policy, 9000 + sd, gate)
	add_child(crew)
	var blk: Array[int] = []
	blk.assign(sh[shape])
	p.lay_out(blk, sh["junk"], 6, 2, 3)
	p.run(14400.0)
	var r: Dictionary = p.row()
	crew.free()
	_rows[key] = r
	return r


func _sum(shape: String, policy: String, key: String) -> float:
	var s: float = 0.0
	for sd: int in SEEDS:
		s += float(_run(sd, shape, policy)[key])
	return s


func test_the_two_shapes_carry_the_same_work() -> void:
	for sd: int in SEEDS:
		var sh: Dictionary = Probe.shapes(_g, sd, TILES)
		assert_eq((sh["serpentine"] as Array).size(), TILES)
		assert_eq((sh["compact"] as Array).size(), TILES)
		assert_eq((sh["junk"] as Array).size(), TILES, "one list of debris for both")
		assert_almost_eq(Probe.mean_dist_m(_g, sh["serpentine"]), Probe.mean_dist_m(_g, sh["compact"]), 6.0, "as far from the base on average")
		# A strip one tile wide: every tile touches the one before and after it and no other.
		var s: Array = sh["serpentine"]
		for i: int in s.size():
			var touching: int = 0
			for n: int in _g.neighbors(int(s[i])):
				if s.has(n):
					touching += 1
			assert_eq(touching, 1 if i == 0 or i == s.size() - 1 else 2, "seed %d tile %d" % [sd, i])
		assert_almost_eq(Spread.stretch_of(_g, s), 1.0, 0.001)
		assert_lt(Spread.stretch_of(_g, sh["compact"]), 0.35, "a blob is short for its size")


func test_split_cuts_a_strip_into_runs_and_covers_every_open_tile() -> void:
	var s: Array = Probe.shapes(_g, 1, TILES)["serpentine"]
	for k: int in [2, 3, 4, 6]:
		var parts: Array = Spread.split(_g, s, s, k)
		assert_eq(parts.size(), k)
		var seen: Dictionary = {}
		for p: Dictionary in parts:
			assert_gt(p.size(), 0)
			var idx: Array = []
			for cell: int in p:
				assert_false(seen.has(cell), "a tile belongs to one territory")
				seen[cell] = true
				idx.append(s.find(cell))
			idx.sort()
			assert_eq(int(idx[-1]) - int(idx[0]) + 1, idx.size(), "k=%d: a territory is one unbroken run of the strip" % k)
			assert_between(p.size(), int(TILES / k / 2), int(ceil(float(TILES) / k * 1.6)), "k=%d: no cleaner is left a sliver" % k)
		assert_eq(seen.size(), TILES)
	# Part of the strip already clean: only what is open is handed out.
	var open: Array = s.slice(5, 17)
	var two: Array = Spread.split(_g, s, open, 2)
	assert_eq((two[0] as Dictionary).size() + (two[1] as Dictionary).size(), open.size())
	assert_eq(Spread.split(_g, s, open, 1).size(), 1)
	assert_eq(Spread.split(_g, s, [s[3]], 4).size(), 1, "never more territories than tiles")


func test_every_run_cleans_each_tile_once_and_delivers_every_bale() -> void:
	for sd: int in SEEDS:
		for shape: String in ["serpentine", "compact"]:
			for policy: String in ["head", "spread"]:
				var r: Dictionary = _run(sd, shape, policy)
				var what: String = "seed %d %s %s" % [sd, shape, policy]
				assert_gt(float(r["block_s"]), 0.0, what + ": block finished")
				assert_gt(float(r["hauled_s"]), 0.0, what + ": every bale delivered")
				assert_eq(int(r["cleaned"]), TILES, what)
				assert_eq(int(r["cleaned_twice"]), 0, what)
				assert_eq(int(r["stolen"]), 0, what + ": a tile being worked is never taken away")
		assert_eq(int(_run(sd, "serpentine", "spread")["bales"]) > 0, true)


func test_cleaners_bunch_up_and_leapfrog_more_on_a_winding_strip() -> void:
	assert_gt(_sum("serpentine", "head", "leapfrog"), _sum("compact", "head", "leapfrog") * 1.3, "new tiles that do not touch the last one")
	assert_gt(_sum("serpentine", "head", "clean_go_m"), _sum("compact", "head", "clean_go_m") * 1.15, "driving between tiles")
	assert_gt(_sum("serpentine", "head", "block_s"), _sum("compact", "head", "block_s") * 1.05, "and the block takes longer")
	for sd: int in SEEDS:
		assert_gt(float(_run(sd, "serpentine", "head")["beside"]), 0.5, "seed %d: most of the time another cleaner is on the next tile" % sd)


func test_spreading_cuts_the_driving_on_a_strip_and_gains_nothing_on_a_blob() -> void:
	assert_lt(_sum("serpentine", "spread", "clean_go_m"), _sum("serpentine", "head", "clean_go_m") * 0.92)
	assert_lt(_sum("serpentine", "spread", "leapfrog"), _sum("serpentine", "head", "leapfrog") * 0.6)
	assert_lt(_sum("serpentine", "spread", "beside"), _sum("serpentine", "head", "beside") * 0.5)
	assert_lt(_sum("serpentine", "spread", "block_s"), _sum("serpentine", "head", "block_s"), "the strip is finished sooner")
	assert_gt(_sum("compact", "spread", "block_s"), _sum("compact", "head", "block_s") * 0.97, "nothing to gain on a blob")
	# The prototype's own gate therefore leaves a blob to the crew's rule: the very same run.
	for sd: int in [1, 2]:
		var gated: Dictionary = _run(sd, "compact", "spread", true)
		var head: Dictionary = _run(sd, "compact", "head")
		assert_eq(int(gated["redirects"]), 0)
		for key: String in ["block_s", "hauled_s", "clean_go_m", "haul_m", "bales"]:
			assert_eq(gated[key], head[key], "seed %d %s" % [sd, key])
		assert_gt(int(_run(sd, "serpentine", "spread", true)["redirects"]), 0, "and still spreads a strip")
