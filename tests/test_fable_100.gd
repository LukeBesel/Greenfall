extends GutTest
## [F100] Differential probes: what pull requests 140, 143 and 147 would change on the current
## codex/planet-one, each against the game as it is now.
## F100_REPORT=1 prints the numbers for docs/fable/F100.md. F100_CASES=n widens the site fuzz.

const Pr147Reach := preload("res://tools/fable/f100/pr147/site_reach.gd")
const N: int = 249  # SiteReach's grid: 2 x HALF_M / STEP + 1


func _cases() -> int:
	return int(OS.get_environment("F100_CASES")) if OS.get_environment("F100_CASES") != "" else 150


## A site grid: free ground (3) with random walls, some with gaps, some closed rooms.
func _site(rng: RandomNumberGenerator) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(N * N)
	s.fill(3)
	for _w: int in rng.randi_range(0, 14):
		var x0 := rng.randi_range(5, N - 60)
		var z0 := rng.randi_range(5, N - 60)
		var w := rng.randi_range(8, 50)
		var h := rng.randi_range(8, 50)
		var gap := rng.randi_range(0, 2)  # 0: a closed room
		for i: int in w:
			s[z0 * N + x0 + i] = 0
			s[(z0 + h) * N + x0 + i] = 0
		for j: int in h + 1:
			s[(z0 + j) * N + x0] = 0
			s[(z0 + j) * N + x0 + w] = 0
		for _g: int in gap:
			var gi := rng.randi_range(1, w - 3)
			s[z0 * N + x0 + gi] = 3
			s[z0 * N + x0 + gi + 1] = 3
	return s


func _pt(rng: RandomNumberGenerator, spread: float = 60.0) -> Vector3:
	return Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))


func test_pr147_site_reach_answers_as_the_current_fill_does() -> void:
	var rng := RandomNumberGenerator.new()
	var diff := 0
	var answers := 0
	var cut := 0
	var t_old := 0
	var t_new := 0
	for c: int in _cases():
		rng.seed = 147000 + c
		var state := _site(rng)
		var discs: Array = []
		var many := 70 if c % 25 == 24 else rng.randi_range(1, 26)  # past the 62 discs the bit mask holds
		for _d: int in many:
			discs.append([_pt(rng, 66.0 if c % 10 == 9 else 58.0), rng.randf_range(0.5, 4.2)])
		var start := _pt(rng, 50.0)
		if c % 7 != 6:  # most cases: a landing spot on free ground
			for _try: int in 50:
				var ix := int(round((start.x + SiteReach.HALF_M) / SiteReach.STEP))
				var iz := int(round((start.z + SiteReach.HALF_M) / SiteReach.STEP))
				if state[iz * N + ix] == 3:
					break
				start = _pt(rng, 50.0)
		if c % 11 == 10:
			discs.append([start, 2.0])  # a disc on the landing spot itself
		var t0 := Time.get_ticks_usec()
		var was: Array = SiteReach._reached(state, N, discs, start)
		var t1 := Time.get_ticks_usec()
		var now: Array = Pr147Reach._reached(state, N, discs, start)
		t_old += t1 - t0
		t_new += Time.get_ticks_usec() - t1
		answers += was.size()
		for b: bool in was:
			cut += 0 if b else 1
		if was != now:
			diff += 1
			if diff <= 3:
				gut.p("case %d differs: %s vs %s" % [c, was, now])
	assert_eq(diff, 0, "of %d sites" % _cases())
	assert_gt(cut, answers / 50, "the sample has cut-off machines as well as reachable ones")
	if OS.get_environment("F100_REPORT") != "":
		print("F100 | PR 147 site reach | %d sites, %d answers (%d cut off) | differing sites %d | current %.0f ms, with PR %.0f ms" % [_cases(), answers, cut, diff, t_old / 1000.0, t_new / 1000.0])


# --- PR 147: the garden level save ("ring_bufs") read by the game as it is now ------------------

class FakeView:
	extends RefCounted
	func set_life(_id: int, _life: float) -> void:
		pass


class FakeWorld:
	extends Node
	var field: HexField
	var view := FakeView.new()
	var planet: PlanetData
	var slice_cells := PackedInt32Array()
	var garden: Garden
	var hex_levels: HexLevels


func _garden_world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(2, 10.0, 5)
	w.field.generate(types, Vector2i(5, 8))
	w.planet = PlanetData.new(5, 3, 10.0)
	w.planet.generate()
	w.slice_cells.resize(w.field.hex_count())
	for i: int in w.field.hex_count():
		w.slice_cells[i] = i
	add_child_autofree(w)
	w.garden = Garden.new()
	w.garden.world = w
	w.add_child(w.garden)
	w.garden.setup()
	w.garden.set_process(false)
	w.hex_levels = _levels(w)
	return w


func _levels(w: FakeWorld) -> HexLevels:
	var hl := HexLevels.new()
	hl.world = w
	hl.celebrate = false
	w.add_child(hl)
	hl.setup()
	hl.set_process(false)
	return hl


func test_pr147_garden_save_read_by_the_current_game() -> void:
	var keep := [AutoGrow.force, GameState.currencies.duplicate(), GameState.stats.duplicate(true), GameState.world.duplicate(true)]
	AutoGrow.force = 0
	GameState.world = {}
	var w := _garden_world()
	var hid := 10
	for pid: int in w.field.hex_pieces[hid].duplicate():
		w.field.remove_piece(pid)
	_plant(w, hid)
	for i: int in 25:
		w.hex_levels.step(1.0)
	var before := w.hex_levels.sustain_progress(hid)
	var level := w.hex_levels.level_of(hid)
	assert_gt(before, 0.0, "the hex has a watering history to lose")
	# The same save as PR 147 would write it: the cell names its buffer by index in ring_bufs.
	var d: Dictionary = w.hex_levels.persist()
	var bufs: Array = []
	for k: String in d["rings"]:
		var e: Array = d["rings"][k]
		if not bufs.has(e[0]):
			bufs.append(e[0])
		d["rings"][k] = [bufs.find(e[0]), e[1], e[2]]
	d["ring_bufs"] = bufs
	GameState.world["hex_levels"] = JSON.parse_string(JSON.stringify(d))
	var now := _levels(w)
	var reader_knows := (now.get_script() as Script).source_code.contains("ring_bufs")
	if not reader_knows:
		assert_engine_error("b64_decode", "today's loader tries to decode the index as a buffer")
	assert_eq(now.level_of(hid), level, "the levels themselves survive")
	var after := now.sustain_progress(hid)
	AutoGrow.force = keep[0]
	GameState.currencies = keep[1]
	GameState.stats = keep[2]
	GameState.world = keep[3]
	if OS.get_environment("F100_REPORT") != "":
		print("F100 | PR 147 garden save opened by the current game | level %d kept | sustain progress %.2f before, %.2f after" % [level, before, after])
	if reader_knows:
		assert_almost_eq(after, before, 0.001, "a loader that knows ring_bufs keeps the history")
	elif after < before - 0.001:
		pending("a save written with PR 147 loses each hex's watering history when a build without it opens it (%.2f to %.2f)" % [before, after])


func _plant(w: FakeWorld, hid: int) -> void:
	var g: Garden = w.garden
	GameState.currencies["seeds"] = BigNum.from_float(1000)
	for s: int in g.hex_slots[hid]:
		if g.slot_species[s] < 0:
			g.plant(s)
		g.slot_stage[s] = 2
		g.slot_water[s] = 1000.0
	g._recount(hid)


# --- PR 143: story lines held until the planet's Signal Tower stands -----------------------------

class StubWren:
	extends Wren
	var spoken: Array[String] = []
	var said: Array[String] = []

	func speak(text: String, _stage: int = 1, _force: bool = false, _keep: Callable = Callable(), _cue: Callable = Callable()) -> void:
		spoken.append(text)

	func say(trigger: String, _chance: float = 1.0, _important: bool = false, _vars: Dictionary = {}, _stage_override: int = -1) -> void:
		said.append(trigger)


class StubWorld:
	extends Node
	var wren: Wren


func test_pr143_held_story_lines() -> void:
	var consts: Dictionary = (StoryArc as Script).get_script_constant_map()
	if not consts.has("HELD_KEY"):
		# The current game: story lines are spoken at once, tower or not. Recorded so the
		# difference is on file; the rest of this probe runs once PR 143's hold is applied.
		var flags0: Dictionary = GameState.flags
		GameState.flags = {}
		var w0 := StubWorld.new()
		w0.wren = StubWren.new()
		StoryArc.speak(w0, ["A beat before any tower."] as Array[String])
		assert_eq((w0.wren as StubWren).spoken.size(), 1, "today a story beat is spoken with no Signal Tower")
		w0.wren.free()
		w0.free()
		GameState.flags = flags0
		return
	var key: String = consts["HELD_KEY"]
	var flags: Dictionary = GameState.flags
	GameState.flags = {}
	var w := StubWorld.new()
	var wren := StubWren.new()
	w.wren = wren
	assert_eq(SignalTower.tier(), 0)
	StoryArc.speak(w, ["Arrival beat.", "Why we came."] as Array[String])
	StoryArc.speak(w, ["Arrival beat.", "Leaving beat."] as Array[String])
	assert_eq(wren.spoken.size(), 0, "no tower: nothing is said")
	assert_eq(GameState.flags.get(key, []), ["Arrival beat.", "Why we came.", "Leaving beat."], "held once each, in order, in the save")
	# The signal comes up straight at tier 2 (a relay carried from the profile): PR 143 as
	# written only releases at tier 1. The patch in tools/fable/f100/patches releases at any tier.
	GameState.flags["signal_tower"] = 2
	wren.on_signal_raised(2)
	var released := wren.spoken.size() == 3 and not GameState.flags.has(key)
	if OS.get_environment("F100_REPORT") != "":
		print("F100 | PR 143 held lines | held 3 | released when the signal first comes up at tier 2: %s" % released)
	assert_true(released, "the held beats are said and cleared whichever tier raises the signal")
	assert_eq(wren.spoken, ["Arrival beat.", "Why we came.", "Leaving beat."] as Array[String])
	# With the tower up, beats are spoken at once and nothing is held.
	StoryArc.speak(w, ["After the tower."] as Array[String])
	assert_eq(wren.spoken.size(), 4)
	assert_false(GameState.flags.has(key))
	wren.free()
	w.free()
	GameState.flags = flags
