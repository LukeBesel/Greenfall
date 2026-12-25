extends GutTest
## The old town clock of Bellford (story/town_clock.gd, data/town_clock.json): nothing of it before
## Verdance's ending, every figure can be reached and put back, it runs and pays once, a save keeps all
## of it, it finds a place in the real streets, and every text is there in every language.

class World extends Node3D:
	var patch: Node3D
	var field: SphereField
	var interactables: Interactables
	var orbit: SliceOrbit

class FakeGlobe extends Node3D:
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: SphereField
	var lumi: Node3D
	var ko: YardKeepOut
	func yard_keep_out() -> YardKeepOut:
		return ko

const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const WORDS: String = "res://tools/words/new/playtest-fun-verdance.json"

var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _radius: float
var _calm: bool
var _said: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_money = GameState.currencies.duplicate()
	_radius = JunkCube.planet_radius
	_calm = Settings.reduced_motion
	GameState.flags = {}
	_said.clear()
	EventBus.toast.connect(_heard)


func after_each() -> void:
	EventBus.toast.disconnect(_heard)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	JunkCube.planet_radius = _radius
	Settings.reduced_motion = _calm


func _heard(text: String, _kind: String) -> void:
	_said.append(text)


func _end_verdance() -> void:
	GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[-1]


## A small round world with a flat site at its first cell, Lumi on the pad.
func _world(clean: bool = true) -> World:
	var grid := SphereGrid.for_freq(64, GlobeSpec.HEX_M)
	var terrain := SphereTerrain.new(grid, 7)
	var pad: Dictionary = terrain.reserve_site(0, 120.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(0.0 if clean else 1.0)
	var w := World.new()
	add_child_autofree(w)
	w.field = SphereField.new(grid, terrain, cells)
	w.set_meta("pad", terrain.site_transform(pad))
	JunkCube.planet_radius = terrain.R
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.patch.global_position = terrain.ground(grid.centers[0])
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	return w


func _clock(w: World) -> TownClock:
	var c := TownClock.new()
	c.world = w
	add_child_autofree(c)
	c.global_transform = w.get_meta("pad")
	c.setup()
	c.set_process(false)  # the test says when it looks
	return c


func _node(e: Dictionary) -> Node3D:
	return e["node"]


func _go(w: World, to: Node3D) -> void:
	w.patch.global_position = to.global_position


## Presses E where Lumi stands. Returns the prompt it had.
func _press(w: World) -> String:
	var said: String = w.interactables.prompt(w.patch.global_position)
	w.interactables.try_use(w.patch.global_position)
	return said


func _reload() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


func test_nothing_of_it_before_the_ending() -> void:
	var w := _world()
	var c := _clock(w)
	c.tick()
	assert_null(c.stand, "no clock before the ending")
	GameState.flags[VerdanceEnding.STEP] = VerdanceEnding.STEPS[0]
	c.tick()
	assert_null(c.stand, "and none before the numbers and the credits")
	assert_false(GameState.flags.has(TownClock.FLAG), "nothing is written either")
	assert_eq(c.get_child_count(), 0)
	_end_verdance()
	c.tick()
	assert_not_null(c.stand, "after it the clock stands")
	assert_eq(c.placed.size(), 4)
	var m: float = c.stand.position.length()
	assert_between(m, float(TownClock.cfg()["clock"]["from_m"]) - 1.0, float(TownClock.cfg()["clock"]["to_m"]) + 1.0)


func test_a_save_from_the_one_planet_release_gets_it_too() -> void:
	GameState.flags[VerdanceEnding.FLAG] = true
	assert_true(TownClock.open())


func test_it_can_be_found_and_finished_and_pays_once() -> void:
	_end_verdance()
	var w := _world()
	var c := _clock(w)
	c.tick()
	var reach := TargetReach.for_field(w.field, w.get_world_3d().direct_space_state)
	assert_eq(reach.reach(c.stand.to_global(Vector3(0, 0, 2.2))), "", "Lumi gets to its front")
	var before: float = GameState.get_currency("cubes").to_float()
	var stats := GameState.stats.duplicate(true)
	_go(w, c.stand)
	assert_eq(_press(w), "E   Look at the old clock")
	assert_eq(_said.size(), 2, "Juno's word on it, and where the rooster points: %s" % str(_said))
	assert_true(_said[-1].contains(" m away"), _said[-1])
	var n: int = 0
	for e: Dictionary in c.placed.duplicate():
		var fig := _node(e)
		assert_eq(reach.reach(fig.global_position), "", "%s can be reached" % e["id"])
		assert_true(fig.visible, "%s lies in the open" % e["id"])
		assert_gt(fig.position.length(), 15.0, "%s is off the yard" % e["id"])
		assert_lt(fig.position.distance_to(c.stand.position), 135.0)
		_go(w, fig)
		assert_true(_press(w).begins_with("E   Pick up the "))
		n += 1
		assert_eq(TownClock.carried().size(), n)
		c.pick(e)
		assert_eq(TownClock.carried().size(), n, "%s is found once" % e["id"])
	assert_eq(TownClock.missing().size(), 0)
	_go(w, c.stand)
	for k: int in 4:
		assert_false(TownClock.done())
		assert_true(_press(w).begins_with("E   Put the "))
		assert_eq(TownClock.back().size(), k + 1)
	assert_true(TownClock.done())
	var pay: float = float(TownClock.cfg()["cubes"])
	assert_almost_eq(GameState.get_currency("cubes").to_float() - before, pay, 0.5)
	assert_eq(w.interactables.prompt(w.patch.global_position), "", "no key while it wakes")
	c._show.custom_step(2.0)
	assert_not_null(c.stand.get_node_or_null("Clock/Flowers"), "it runs, with flowers round its foot")
	assert_eq(c.stand.get_node("Clock/Turn").get_child_count(), 5, "the stage and its four figures")
	c._show.custom_step(20.0)
	assert_true("The town clock is running again. Its four figures take turns through the day." in _said)
	c._tune.kill()
	assert_eq(_press(w), "E   Listen to the clock")
	assert_false(TownClock.finish(), "once")
	assert_almost_eq(GameState.get_currency("cubes").to_float() - before, pay, 0.5, "and paid once")
	for s: String in ["eggs_found", "treasures_found"]:
		assert_eq(GameState.stats.get(s), stats.get(s), "it counts for no %s" % s)


func test_a_figure_under_the_trash_shows_when_its_hex_is_clean() -> void:
	_end_verdance()
	var w := _world(false)
	var c := _clock(w)
	c.tick()
	assert_not_null(c.stand)
	if c.stand == null:
		return
	var hidden: Array = c.placed.filter(func(e: Dictionary) -> bool: return not w.field.is_clean(int(e["hex"])))
	assert_gt(hidden.size(), 0, "on a dirty world some lie under the trash")
	for e: Dictionary in hidden:
		assert_false(_node(e).visible)
		_go(w, _node(e))
		assert_ne(w.interactables.nearest(w.patch.global_position).get("node"), _node(e), "no key for it yet")
		w.field.force_clean(int(e["hex"]))
		c.tick()
		assert_true(_node(e).visible, "%s is uncovered" % e["id"])
		assert_eq(w.interactables.nearest(w.patch.global_position).get("node"), _node(e))


func test_a_save_keeps_every_step() -> void:
	_end_verdance()
	var w := _world()
	var c := _clock(w)
	c.tick()
	var at: Vector3 = c.stand.position
	var lies: Dictionary = {}
	for e: Dictionary in c.placed:
		lies[e["id"]] = _node(e).position
	c.pick(c.placed[0])
	c.pick(c.placed[1])
	c.use()
	_reload()
	var again := _clock(w)
	again.tick()
	assert_almost_eq(again.stand.position.distance_to(at), 0.0, 0.01, "the clock stays where it is")
	assert_eq("%s / %s" % [",".join(TownClock.back()), ",".join(TownClock.carried())], "milk / sun")
	assert_eq(again.placed.size(), 2, "the two that are missing")
	for e: Dictionary in again.placed:
		assert_almost_eq(_node(e).position.distance_to(lies[e["id"]]), 0.0, 0.01, "%s lies where it lay" % e["id"])
	assert_eq(again.stand.get_node("Clock/Turn").get_child_count(), 2, "the milk bottle is on the stage")
	again.pick(again.placed[0])
	again.pick(again.placed[1])
	for k: int in 3:
		again.use()
	assert_true(TownClock.done())
	var paid: float = GameState.get_currency("cubes").to_float()
	_reload()  # the game was closed before it woke
	var last := _clock(w)
	last.tick()
	assert_not_null(last.stand.get_node_or_null("Clock/Flowers"), "it runs after Continue")
	assert_eq(last.placed.size(), 0, "nothing lies about any more")
	last.use()
	assert_almost_eq(GameState.get_currency("cubes").to_float(), paid, 0.01, "no second pay")
	assert_eq(TownClock.missing().size() + TownClock.carried().size(), 0)


func test_odd_saves_do_no_harm() -> void:
	_end_verdance()
	var w := _world()
	for bad: Variant in ["x", 3, [], {"at": "no", "got": 5, "in": ["ghost", "milk", "milk"], "spots": []}, {"at": [1.0], "got": ["sun", null]}]:
		GameState.flags[TownClock.FLAG] = (bad as Dictionary).duplicate(true) if bad is Dictionary else bad
		assert_lte(TownClock.back().size(), 1)
		assert_false(TownClock.done())
		var c := _clock(w)
		c.tick()
		assert_not_null(c.stand, "the clock stands with %s" % str(bad))
		assert_eq(c.placed.size(), TownClock.missing().size())


func test_no_room_never_locks_it() -> void:
	_end_verdance()
	var w := _world()
	var shut := func(_dir: Vector3) -> bool: return true
	w.field.keep_out = shut
	var none := _clock(w)
	none.tick()
	none.tick()
	assert_null(none.stand, "no room for the clock: nothing is there, and nothing is saved")
	assert_true(TownClock.peek().is_empty())
	w.field.keep_out = Callable()
	var c := _clock(w)
	c.tick()
	GameState.flags[TownClock.FLAG].erase("spots")
	w.field.keep_out = shut
	var tight := _clock(w)
	tight.tick()
	assert_eq(tight.placed.size(), 4)
	for e: Dictionary in tight.placed:
		assert_lt(_node(e).position.distance_to(tight.stand.position), 4.0, "%s lies in front of the clock then" % e["id"])
		_go(w, _node(e))
		assert_eq(w.interactables.nearest(w.patch.global_position).get("node"), _node(e))
		tight.pick(e)
	assert_eq(TownClock.carried().size(), 4)


## The hush of its whole tune stayed on for good when another figure's turn came in the middle of it.
func test_the_music_comes_back_when_the_day_moves_on_under_its_tune() -> void:
	_end_verdance()
	GameState.flags[TownClock.FLAG] = {"in": ["milk", "sun", "kettle", "moon"], "done": true}
	var w := _world()
	var c := _clock(w)
	c.tick()
	_go(w, c.stand)
	assert_eq(_press(w), "E   Listen to the clock")
	assert_true(Audio._hush_by.has(TownClock.FLAG), "the music makes room for it")
	assert_eq(w.interactables.prompt(w.patch.global_position), "", "no key while it plays")
	c._part = 3
	c.tick()
	c._tune.custom_step(60.0)
	assert_false(Audio._hush_by.has(TownClock.FLAG), "and comes back after it")


func test_trash_over_a_figure_does_not_move_it_but_a_building_does() -> void:
	_end_verdance()
	var w := _world(false)
	var c := _clock(w)
	c.tick()
	var hidden: Array = c.placed.filter(func(e: Dictionary) -> bool: return not w.field.is_clean(int(e["hex"])))
	assert_gt(hidden.size(), 0)
	if hidden.is_empty():
		return
	var id: String = hidden[0]["id"]
	var lies: Vector3 = _node(hidden[0]).position
	var heap := StaticBody3D.new()
	heap.collision_layer = PhysLayers.WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 6.0
	cs.shape = box
	heap.add_child(cs)
	w.add_child(heap)
	heap.global_position = _node(hidden[0]).global_position
	for k: int in 3:
		await get_tree().physics_frame
	for clean: bool in [false, true]:
		if clean:
			w.field.force_clean(int(hidden[0]["hex"]))
		_reload()
		var again := _clock(w)
		again.tick()
		var there: Array = again.placed.filter(func(e: Dictionary) -> bool: return e["id"] == id)
		assert_eq(there.size(), 1)
		var m: float = _node(there[0]).position.distance_to(lies)
		if clean:
			assert_gt(m, 3.0, "%s is laid down again where Lumi gets to it" % id)
		else:
			assert_almost_eq(m, 0.0, 0.01, "%s waits under the trash" % id)


func test_it_keeps_off_a_race_course_and_a_party() -> void:
	_end_verdance()
	var w := _world()
	var c := _clock(w)
	c.tick()
	var at: Vector3 = c.stand.position
	c.free()
	GameState.flags.erase(TownClock.FLAG)
	var was: Callable = TrashPileView.keep_free
	var pad: Transform3D = w.get_meta("pad")
	TrashPileView.keep_free = func(p: Vector3, room: float) -> bool: return p.distance_to(pad * at) < 8.0 + room
	c = _clock(w)
	c.tick()
	TrashPileView.keep_free = was
	assert_gt(c.stand.position.distance_to(at), 8.0, "not on a race course")
	c.free()
	GameState.flags.erase(TownClock.FLAG)
	GameState.flags[TownEvenings.FLAG] = {"0": {"spot": [at.x, at.y, at.z, 0.0]}}
	c = _clock(w)
	c.tick()
	assert_gt(c.stand.position.distance_to(at), 4.5, "nor where the town's party has its place")


func test_nothing_solid_is_put_down_on_lumi() -> void:
	_end_verdance()
	var w := _world()
	var c := _clock(w)
	c.tick()
	TownClock.state()["told"] = true
	w.patch.global_position = c.stand.global_position
	var again := _clock(w)
	again.tick()
	assert_null(again.stand, "a save that loads him on its spot waits")
	w.patch.global_position = c.stand.to_global(Vector3(0, 0, 3))
	again.tick()
	assert_not_null(again.stand)


## The real start town with its houses, lamps and wrecks: the clock on the pavement, Lumi can walk to
## all of it, and nothing stands inside anything.
func test_it_finds_its_place_in_the_real_streets() -> void:
	_end_verdance()
	var g := FakeGlobe.new()
	g.grid = SphereGrid.for_hex_size(6, GlobeSpec.HEX_M)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.cells = SphereCells.new(g.grid.cell_count())
	g.cells.junk.fill(0.0)
	var s: Dictionary = g.terrain.reserve_site(77, 100.0, 20.0)
	assert_false(s.is_empty())
	g.ko = YardKeepOut.for_site(s, g.terrain)
	g.field = SphereField.new(g.grid, g.terrain, g.cells)
	g.field.keep_out = g.ko.blocks
	JunkCube.planet_radius = g.terrain.R
	add_child_autofree(g)
	var sites: Array[Dictionary] = [s]
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", sites)
	sm.set_process(false)
	var p: SitePrefab = sm.build_hub(0, true)
	if not p.is_built:
		await p.rebuilt
	for k: int in 3:
		await get_tree().physics_frame
	var w := World.new()
	g.add_child(w)
	w.field = g.field
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.patch.global_position = p.global_position
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.sites = autofree(OrbitSites.new())
	w.orbit.sites.sm = sm
	w.set_meta("pad", s["transform"])
	var clock := _clock(w)
	var t0: int = Time.get_ticks_msec()
	clock.tick()
	gut.p("looked for %d ms" % (Time.get_ticks_msec() - t0))
	assert_not_null(clock.stand, "there is room in the streets")
	if clock.stand == null:
		return
	var town := clock._survey().town
	assert_not_null(town)
	var at: Vector3 = clock.stand.position
	gut.p("clock at %s, surface %d" % [str(at), town.layout.surface_at(at.x, at.z)])
	assert_eq(town.layout.surface_at(at.x, at.z), CityLayout.Surface.SIDEWALK, "it stands on a pavement")
	assert_between(Vector2(at.x, at.z).length(), 23.0, 63.0)
	var reach := TargetReach.for_field(g.field, g.get_world_3d().direct_space_state)
	assert_eq(reach.reach(clock.stand.to_global(Vector3(0, 0, 2.0))), "", "Lumi gets to its front")
	var spots: Array[Vector3] = [at]
	for e: Dictionary in clock.placed:
		spots.append(_node(e).position)
		gut.p("%s at %s, %.0f m from the clock" % [e["id"], str(_node(e).position), _node(e).position.distance_to(at)])
		assert_eq(reach.reach(_node(e).global_position), "", "%s can be reached" % e["id"])
		assert_gt(_node(e).position.distance_to(at), 5.0, "%s found a place of its own" % e["id"])
	for q: Vector3 in spots:
		for r: Rect2 in town.footprints():
			assert_false(r.has_point(Vector2(q.x, q.z)), "nothing stands in a house")


func test_the_day_has_four_parts() -> void:
	var last: float = 0.0
	for d: Dictionary in TownClock.figures():
		assert_gt(float(d["from"]), last, "the parts follow one another")
		last = float(d["from"])
	assert_lt(last, 1.0)
	for want: Array in [[0.0, "moon"], [0.1, "moon"], [0.3, "milk"], [0.5, "sun"], [0.7, "kettle"], [0.9, "moon"]]:
		assert_eq(str(TownClock.figures()[TownClock.part_at(want[0])]["id"]), want[1], "at %.1f" % want[0])


func test_models_build() -> void:
	for awake: bool in [false, true]:
		var n := TownClockProps.clock(awake)
		add_child_autofree(n)
		for path: String in ["Turn", "Bell", "Vane", "Front/Hour", "Front/Minute", "Back/Hour", "Back/Minute", "Solid"]:
			assert_not_null(n.get_node_or_null(path), path)
		assert_lt(n.find_children("*", "GeometryInstance3D", true, false).size(), 18, "a handful of draws")
		assert_eq(n.find_children("*", "Light3D", true, false).size(), 0)
		assert_eq(n.get_node_or_null("Flowers") != null, awake)
	for d: Dictionary in TownClock.figures():
		var f := TownClockProps.figure(str(d["id"]))
		add_child_autofree(f)
		var box: AABB = (f.get_child(0) as MeshInstance3D).mesh.get_aabb()
		assert_between(box.end.y, 0.3, TownClockProps.FIGURE_H, "%s fits under the stage's roof" % d["id"])
		assert_almost_eq(box.position.y, 0.0, 0.01, "%s stands on its foot" % d["id"])
		assert_lt(maxf(absf(box.position.x), box.end.x), 0.32, "%s has room beside the others" % d["id"])


func _texts() -> Array[String]:
	var out: Array[String] = []
	for say: Dictionary in (TownClock.cfg()["say"] as Dictionary).values():
		for t: String in say.values():
			out.append(t)
	for d: Dictionary in TownClock.figures():
		for k: String in ["prompt", "final_prompt", "hint", "text", "caption"]:
			out.append(str(d[k]))
	return out


func test_every_text_is_short_and_there_in_every_language() -> void:
	var words: Dictionary = {}
	if FileAccess.file_exists(WORDS):
		words = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
	var ready: Dictionary = {}
	for lang: String in LANGS:
		ready[lang] = load("res://locale/%s.po" % lang) as Translation
	var seen: Array[String] = []
	for t: String in _texts():
		assert_between(t.length(), 8, 90, t)
		assert_false(t in seen, "%s is said once" % t)
		seen.append(t)
		assert_false(t.contains("—") or t.contains(" - ") or t.contains("E  "), t)
		for lang: String in LANGS:
			var there: String = str((words.get(t, {}) as Dictionary).get(lang, ""))
			if there == "" and ready[lang]:  # handed over to locale/ already
				there = str((ready[lang] as Translation).get_message(t))
			assert_ne(there, "", "%s: %s" % [lang, t])
			assert_eq(there.count("%d"), t.count("%d"), "%s: %s" % [lang, t])
			assert_eq(there.count("%"), t.count("%"), "%s: %s" % [lang, t])


func test_the_planet_puts_it_at_the_home_base_only() -> void:
	assert_true(PlanetHooks.has("verdance", "hub"))
	var w := World.new()
	add_child_autofree(w)
	var frame := Node3D.new()
	add_child_autofree(frame)
	assert_null(PlanetHooks.run("verdance", "hub", frame, {"planet": "verdance", "hub": 3, "world": w}))
	assert_eq(frame.get_child_count(), 0)
	var n := PlanetHooks.run("verdance", "hub", frame, {"planet": "verdance", "hub": 0, "world": w})
	assert_true(n is TownClock)
	assert_eq(n.get_parent(), frame)
	assert_eq(frame.get_child_count(), 1)
