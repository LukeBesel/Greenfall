extends GutTest
## O057: active vs parked simulation cost; full-world scans on one cell update.
## Pins the two facts the O057 diffs rely on (docs/opus/O057.md):
##  1. SphereCells.world_counts, kept per cell write, equals a plain full recount after any mix
##     of single-cell writes (so the sky's haze can read it instead of walking every cell).
##  2. CdFinds.candidates gives exactly the list of the per-song Treasures.cd_hidden filter
##     (the one-pass hidden set must change no answer).
## Also: one cell write moves survey_revision at most once and world_counts by at most one.

const SEED := 57

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = {}


static func _plain_counts(c: SphereCells) -> Vector2i:
	var total := 0
	var clean := 0
	for i: int in c.n:
		if c.state[i] == 5 or c.flags[i] & SphereCells.F_HUB:
			continue
		total += 1
		if not c.is_dirty(i):
			clean += 1
	return Vector2i(clean, total)


func test_world_counts_match_a_full_recount_after_single_cell_writes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var c := SphereCells.new(4000)
	for i: int in c.n:
		c.state[i] = 5 if rng.randf() < 0.1 else 0
		c.junk[i] = rng.randf()
		if rng.randf() < 0.05:
			c.flags[i] = SphereCells.F_HUB
	c.refresh_all()
	assert_eq(c.world_counts, _plain_counts(c), "after refresh_all")
	for step: int in 20000:
		var i := rng.randi_range(0, c.n - 1)
		var before_rev := c.survey_revision
		var before := c.world_counts
		match rng.randi_range(0, 3):
			0:
				c.set_junk(i, rng.randf() * 0.2 if rng.randf() < 0.5 else rng.randf())
			1:
				c.set_state(i, [0, 1, 2, 5][rng.randi_range(0, 3)])
			2:
				c.set_flag(i, SphereCells.F_HUB, rng.randf() < 0.5)
			3:
				c.set_level(i, rng.randi_range(0, 4))
		assert_true(c.survey_revision - before_rev <= 1, "one write, at most one survey change")
		assert_true(absi(c.world_counts.x - before.x) <= 1 and absi(c.world_counts.y - before.y) <= 1, "one write moves the counts by at most one")
		if step % 997 == 0:
			assert_eq(c.world_counts, _plain_counts(c), "step %d" % step)
	assert_eq(c.world_counts, _plain_counts(c), "after 20,000 writes")


func test_haze_share_from_world_counts_is_bounded_against_clean_fraction() -> void:
	# The two rules differ only on hub ground (counted clean by clean_fraction, left out of
	# world_counts) and on land at or under CLEAN_LEFT with state 0 (clean for world_counts).
	var c := SphereCells.new(1000)
	for i: int in c.n:
		c.state[i] = 1 if i < 300 else 0
	c.refresh_all()
	var wc := c.world_counts
	assert_almost_eq(float(wc.x) / wc.y, c.clean_fraction(), 1e-6, "no hub ground, no crumbs: the same share")
	for i: int in range(300, 310):
		c.set_junk(i, 0.04)  # a crumb: set_junk does not flip state above 0, world_counts calls it clean
	wc = c.world_counts
	assert_almost_eq(float(wc.x) / wc.y - c.clean_fraction(), 10.0 / 1000.0, 1e-6)


func _old_candidates(planet: String, hub: int) -> Array[String]:
	var out: Array[String] = []
	var pend: Dictionary = CdFinds.pending()
	for id: String in Tunes.cds_left(planet):
		if Treasures.cd_hidden(planet, id):
			continue
		var p: Variant = pend.get(id)
		if p is Dictionary and int((p as Dictionary).get("hub", -1)) == hub and str((p as Dictionary).get("planet", "")) == planet:
			continue
		out.append(id)
	return out


func test_cd_candidates_equal_the_per_song_hidden_filter() -> void:
	var planets: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]
	var checked := 0
	for pid: String in planets:
		for hub: int in [0, 1, 3]:
			assert_eq(CdFinds.candidates(pid, hub), _old_candidates(pid, hub), "%s hub %d" % [pid, hub])
			checked += 1
	# With one CD lying in a district and one owned.
	var left: Array[String] = Tunes.cds_left("ochre")
	if left.size() >= 2:
		CdFinds.pending()[left[0]] = {"hub": 1, "hex": 9, "planet": "ochre"}
		(Tunes.st()["found"] as Array).append(left[1])
		for hub: int in [0, 1]:
			assert_eq(CdFinds.candidates("ochre", hub), _old_candidates("ochre", hub), "ochre hub %d with a pending and an owned CD" % hub)
			checked += 1
	assert_gt(checked, 14)
