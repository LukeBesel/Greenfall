extends GutTest
## F108: painted groups that split or join mid-job announce "Area clean!"
## exactly once each, also across Continue. The base loses announcements
## after a load; systems/fable/f108/completion_ledger.gd (not wired) keeps them.

const Model := preload("res://tools/fable/f108/split_model.gd")
const Ledger := preload("res://systems/fable/f108/completion_ledger.gd")

var _g: SphereGrid
var _dirty := {}


func before_all() -> void:
	_g = Model.new_grid()
	for c: int in _g.cells_around(Model.HUB, 2):
		_dirty[c] = true


func _model(ledger: bool) -> Model:
	var m := Model.new()
	add_child_autofree(m.build(_g, ledger))
	return m


func _mismatches(ledger: bool, reloads: bool, n: int) -> int:
	var bad := 0
	for s: int in range(1, n + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var trace := Model.random_trace(_g, rng, 30, reloads)
		var m := Model.new()
		var crew := m.build(_g, ledger)
		add_child(crew)
		if m.run(trace) != Model.expected(_g, _dirty, trace):
			bad += 1
		crew.free()
	return bad


## Two rows of three tiles joined by one connector: [row_a, connector, row_b].
func _two_islands() -> Array:
	var x := Model.HUB
	var nb := _g.neighbors(x)
	var a0: int = nb[0]
	var b0 := -1
	for c: int in nb:
		if c != a0 and not _g.neighbors(a0).has(c):
			b0 = c  # not touching the first row's head
	var a: Array[int] = [a0]
	var b: Array[int] = [b0]
	for row: Array[int] in [a, b]:
		while row.size() < 3:
			for c: int in _g.neighbors(row[-1]):
				var touches := c == x or _g.neighbors(x).has(c) or a.has(c) or b.has(c)
				for other: int in (b if row == a else a):
					if _g.neighbors(other).has(c):
						touches = true
				if not touches:
					row.append(c)
					break
	return [a, x, b]


func test_without_a_reload_the_base_matches_the_model() -> void:
	assert_eq(_mismatches(false, false, 150), 0, "150 random traces of paint, erase and cleaning")


func test_the_base_loses_an_announcement_when_saved_inside_the_second() -> void:
	var c: int = _g.neighbors(Model.HUB)[0]
	var trace := [["paint", c], ["lumi", c], ["reload", 1]]
	assert_eq(Model.expected(_g, _dirty, trace), [1] as Array[int])
	assert_eq(_model(false).run(trace), [] as Array[int], "Lumi's last tile, a save before the prune: nothing is said")
	assert_eq(_model(true).run(trace), [1] as Array[int], "with the ledger it is said once")
	assert_eq(_model(false).run([["paint", c], ["lumi", c], ["reload", 0]]), [1] as Array[int], "a second later the base is right")


func test_the_base_loses_the_finished_half_when_a_connector_is_erased_after_a_load() -> void:
	var a: int = _g.neighbors(Model.HUB)[0]
	var trace := [["paint", a], ["paint", Model.HUB], ["robot", a], ["reload", 0], ["erase", Model.HUB]]
	assert_eq(Model.expected(_g, _dirty, trace), [1] as Array[int])
	assert_eq(_model(false).run(trace), [] as Array[int], "after a load the split-off finished half is dropped in silence")
	assert_eq(_model(true).run(trace), [1] as Array[int])
	var no_reload := [["paint", a], ["paint", Model.HUB], ["robot", a], ["erase", Model.HUB]]
	assert_eq(_model(false).run(no_reload), [1] as Array[int], "without the load the base announces it")


func test_with_the_ledger_every_trace_matches_across_reloads() -> void:
	assert_eq(_mismatches(true, true, 300), 0, "300 random traces with saves before and after the prune")


func test_a_save_without_the_key_loads_as_today() -> void:
	var m := _model(true)
	var c: int = _g.neighbors(Model.HUB)[0]
	m.apply(["paint", c])
	m.apply(["paint", Model.HUB])
	m.apply(["lumi", c])
	var old: Dictionary = JSON.parse_string(JSON.stringify(m.crew.to_dict()))
	assert_false(old.has(Ledger.KEY))
	Ledger.load(m.crew, old)
	assert_eq(m.crew._pending_area.keys(), [Model.HUB], "only tiles still dirty are marked, as the base does")
	var new: Dictionary = JSON.parse_string(JSON.stringify(Ledger.save(m.crew)))
	assert_eq(new[Ledger.KEY].size(), 1)
	assert_eq(new.keys().size(), old.keys().size() + 1, "one added key, nothing else changed")


func test_two_cleaners_mid_job_a_connector_erased_one_announcement_per_group() -> void:
	var shape := _two_islands()
	var a: Array[int] = shape[0]
	var x: int = shape[1]
	var b: Array[int] = shape[2]
	for plan: Array in [["kept", false, [7]], ["erased", false, [3, 3]], ["erased", true, [3, 3]], ["lumi", true, [7]]]:
		for reload_every: int in [0, 37, 211]:
			var m := _model(bool(plan[1]) or reload_every > 0)
			m.crew.spawn("scoopie", 0, a[0], Model.HUB, "", "clean")
			for c: int in a + [x] + b:
				m.crew.set_zone_cell("clean", c, true)
			var acted := false
			var t := 0
			while t < 12000 and (m.crew.zones.get("clean", {}) as Dictionary).size() > 0:
				m.crew.tick(0.25)
				t += 1
				var a_started := false
				for c: int in a:
					if not m.crew.cells.is_dirty(c):
						a_started = true
				if not acted and a_started:
					acted = true  # mid-job: one tile of the first row is done, cleaners are on others
					if plan[0] == "erased":
						m.crew.set_zone_cell("clean", x, false)
					elif plan[0] == "lumi":
						m.crew.cells.set_junk(x, 0.0)
					if plan[1]:
						Ledger.load(m.crew, JSON.parse_string(JSON.stringify(Ledger.save(m.crew))))
				if reload_every > 0 and t % reload_every == 0:
					Ledger.load(m.crew, JSON.parse_string(JSON.stringify(Ledger.save(m.crew))))
			var got := m.announced.duplicate()
			got.sort()
			assert_eq(got, plan[2] as Array[int], "connector %s, reload every %d ticks" % [plan[0], reload_every])
			for c: int in a + b:
				assert_false(m.crew.cells.is_dirty(c))
