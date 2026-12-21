extends GutTest
## [regions] The pace of the self-greening hex levels with the real data (data/plants.json
## auto_grow, data/hex_levels.json auto_*): a hex in a cleaned area reaches Grassy in a minute or
## two, Blooming in a few minutes, Lush after that (its own step, not Blooming's twin) and Thriving
## in about ten to fifteen; a lone hex is slower at every step. tools/green_pace.gd measures the
## same on the globe.

class FakeView:
	extends RefCounted
	func set_life(_id: int, _life: float) -> void:
		pass

class NbField:
	extends HexField
	var nb: Dictionary = {}
	func _init() -> void:
		super(2, 10.0, 5)
	func neighbors(i: int) -> PackedInt32Array:
		return nb.get(i, PackedInt32Array())

class FakeWorld:
	extends Node
	var field: HexField
	var view := FakeView.new()
	var planet: PlanetData
	var slice_cells := PackedInt32Array()
	var garden: Garden
	var hex_levels: HexLevels

var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	GameState.world = {}
	AutoGrow.force = 1


func after_each() -> void:
	GameState.from_dict(_before)
	AutoGrow.force = -1


func _make() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = NbField.new()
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
	w.hex_levels = HexLevels.new()
	w.hex_levels.world = w
	w.hex_levels.celebrate = false
	w.add_child(w.hex_levels)
	w.hex_levels.setup()
	w.hex_levels.set_process(false)
	return w


func _clean(w: FakeWorld, hid: int) -> void:
	for pid: int in w.field.hex_pieces[hid].duplicate():
		w.field.remove_piece(pid)


## Land hexes with the most soil first.
func _land(w: FakeWorld) -> Array[int]:
	var out: Array[int] = []
	for h: int in w.field.hex_count():
		if w.field.hex_hub[h] == 0 and not w.field.is_water(h) and w.garden.hex_slots.has(h) and w.garden.soil_count(h) >= 8:
			out.append(h)
	out.sort_custom(func(a: int, b: int) -> bool: return w.garden.soil_count(a) > w.garden.soil_count(b))
	return out


## Game seconds from clean to each level 2..5 for the hexes `watch` (-1 = not reached in `max_s`).
func _run(w: FakeWorld, watch: Array[int], max_s: float) -> Dictionary:
	var out: Dictionary = {}
	for h: int in watch:
		out[h] = {2: -1.0, 3: -1.0, 4: -1.0, 5: -1.0}
	var t: float = 0.0
	while t < max_s:
		t += 0.5
		w.garden._process(0.5)
		w.hex_levels.step(0.5)
		var all_in: bool = true
		for h: int in watch:
			for l: int in [2, 3, 4, 5]:
				if float(out[h][l]) < 0.0 and w.hex_levels.level_of(h) >= l:
					out[h][l] = t
			all_in = all_in and float(out[h][5]) >= 0.0
		if all_in:
			break
	return out


## Per level, the median over runs of the game seconds (-1 = not reached).
func _median(runs: Array) -> Dictionary:
	var out: Dictionary = {}
	for lv: int in [2, 3, 4, 5]:
		var v: Array[float] = []
		for r: Dictionary in runs:
			v.append(float(r[lv]) if float(r[lv]) >= 0.0 else INF)
		v.sort()
		var m: float = v[v.size() / 2]
		out[lv] = m if m < INF else -1.0
	return out


func test_a_hex_in_a_cleaned_area_greens_step_by_step_and_a_lone_one_slower() -> void:
	# sowing is a dice roll per tick: one hex's times swing by a minute from run to run (and with
	# anything else that draws from the global generator), so the pace is the median of five worlds
	var runs_a: Array = []
	var runs_l: Array = []
	for sd: int in [20261208, 7, 1234, 99, 4242]:
		seed(sd)
		var w := _make()
		var land: Array[int] = _land(w)
		assert_gt(land.size(), 8, "enough land with soil")
		var area: int = land[0]
		var lone: int = land[1]
		var f: NbField = w.field as NbField
		var around := PackedInt32Array(land.slice(2, 8))
		f.nb[area] = around  # six clean neighbours
		for h: int in around:
			_clean(w, h)
		_clean(w, area)
		_clean(w, lone)
		w.hex_levels.step(1.0)
		var r: Dictionary = _run(w, [area, lone], 3600.0)
		runs_a.append(r[area])
		runs_l.append(r[lone])
	var a: Dictionary = _median(runs_a)
	var l: Dictionary = _median(runs_l)
	gut.p("[greenpace] test area %s  lone %s (medians of %d)" % [str(a), str(l), runs_a.size()])
	assert_between(float(a[2]), 30.0, 150.0, "Grassy within a minute or two")
	assert_between(float(a[3]), 150.0, 390.0, "Blooming in a few minutes")
	assert_between(float(a[4]), 330.0, 780.0, "Lush some minutes later")  # [g1] main line: Lush comes sustain_window_s after Blooming (709 s measured 11 Dec)
	assert_gt(float(a[4]) - float(a[3]), 90.0, "Lush is its own step, not Blooming's twin")
	assert_between(float(a[5]), 480.0, 1080.0, "Thriving in about ten to fifteen minutes")
	for lv: int in [2, 3, 5]:
		assert_true(float(l[lv]) < 0.0 or float(l[lv]) > float(a[lv]), "a lone hex is slower (level %d)" % lv)


func test_lush_needs_its_own_life_while_the_ground_greens_by_itself() -> void:
	var w := _make()
	var h: int = _land(w)[0]
	_clean(w, h)
	var hl: HexLevels = w.hex_levels
	assert_gt(hl.th("lush_life", 0.0), hl.th("growing_life", 0.35), "Lush asks for more than Blooming")
	# Blooming life, and the sustain window long past: still Blooming
	for k: int in 200:
		AutoGrow.sow_step(w.garden, [h], 2.0, func() -> float: return 0.0)
	var soil: int = w.garden.soil_count(h)
	var want: float = (hl.th("growing_life", 0.35) + hl.th("lush_life", 0.0)) * 0.5 * soil * 5.0
	var sum: float = 0.0
	for sl: int in w.garden.hex_slots[h]:
		if w.garden.slot_species[sl] < 0:
			continue
		w.garden.slot_stage[sl] = 0
		sum += 1.0
	for sl: int in w.garden.hex_slots[h]:
		if w.garden.slot_species[sl] >= 0 and sum < want:
			var add: int = mini(4, int(ceil(want - sum)))
			w.garden.slot_stage[sl] = add
			sum += add
	w.garden._recount(h)
	for k: int in int(hl.th("sustain_window_s", 180.0)) + 5:
		hl.step(1.0)
	assert_eq(hl.level_of(h), 3, "Blooming until its plants make Lush's life")
	for sl: int in w.garden.hex_slots[h]:
		if w.garden.slot_species[sl] >= 0:
			w.garden.slot_stage[sl] = 3
	w.garden._recount(h)
	hl.step(1.0)
	assert_eq(hl.level_of(h), 4, "then Lush")
