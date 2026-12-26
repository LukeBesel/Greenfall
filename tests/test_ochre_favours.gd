extends GutTest
## A tilted yard with real ground collision, a hub host and the usual
## Interactables registry. No player file or route change is needed.
const Favours := preload("res://planet/planets/ochre/favours/favours.gd")
const Rules := preload("res://planet/planets/ochre/favours/favour_rules.gd")
const Ground := preload("res://planet/planets/ochre/favours/favour_ground.gd")
const MOVES := {
	2: [0, 1, 1, 2, 0, 2, 2, 3, 0, 3, 3, 3],
	3: [0, 1, 0, 1, 0, 1, 2, 3, 2, 3],
	4: [0, 1, 0, 2, 1, 3, 2, 3],
	5: [0, 2, 1, 3, 0, 2, 1, 3],
	6: [0, 1, 2, 3, 0, 1, 1, 2, 3, 0, 1, 1, 1, 2, 3],
	7: [1, 2, 3, 4, 0, 2, 4, 1, 3, 0]
}
const STATES := {2: 79, 3: 455, 4: 22, 5: 23, 6: 16, 7: 2885}


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var field: SphereField
	var orbit: SliceOrbit
	var modal := false

	func any_modal_open() -> bool:
		return modal


var _before: Array
var _world: World
var _frame: HubFrame
var _host: Favours
var _messages: Array[String] = []


func before_each() -> void:
	_before = [GameState.flags, GameState.orbit, GameState.saved_unix, JunkCube.planet_radius, TrashPileView.keep_free, PlanetCfg.current]
	GameState.flags = {}
	GameState.orbit = {}
	TrashPileView.keep_free = Callable()
	PlanetCfg.current = "ochre"
	_messages.clear()
	EventBus.toast.connect(_heard)


func after_each() -> void:
	EventBus.toast.disconnect(_heard)
	if is_instance_valid(_world):
		if is_instance_valid(_world.orbit):
			_world.orbit.free()
		_world.free()
	GameState.flags = _before[0]
	GameState.orbit = _before[1]
	GameState.saved_unix = _before[2]
	JunkCube.planet_radius = _before[3]
	TrashPileView.keep_free = _before[4]
	PlanetCfg.current = _before[5]


func _heard(line: String, _kind: String) -> void:
	_messages.append(line)


func _yard() -> void:
	var grid := SphereGrid.new()
	grid.generate(4)
	grid.radius_m = 600.0
	var land := SphereTerrain.new(grid, 721)
	land.set_noise(0, 0.01, 0, 0.01)
	var pad := land.reserve_site(0, 70.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	JunkCube.planet_radius = land.R
	_world = World.new()
	add_child(_world)
	_world.field = SphereField.new(grid, land, cells)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	_frame = HubFrame.new()
	_world.add_child(_frame)
	_frame.set_process(false)
	_frame.global_transform = land.site_transform(pad)
	_world.patch.global_position = _frame.global_position
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(84, 0.16, 84)
	shape.shape = box
	floor_body.add_child(shape)
	_frame.add_child(floor_body)
	floor_body.position.y = -0.08
	await get_tree().physics_frame
	await get_tree().physics_frame


func _open(site: int) -> void:
	_frame.hub = site
	_host = Favours.hub(_frame, {"planet": "ochre", "hub": site, "world": _world}) as Favours
	assert_eq(_host.get_parent(), _frame)
	_host.name = "PlanetHub"
	_host.set_physics_process(false)
	assert_eq(_frame.node("PlanetHub"), _host)


func _place() -> bool:
	for i: int in 300:
		_host._tend()
		if _host._ready_to_use():
			break
	var n := Rules.stands(_host._site) + 1
	assert_eq(_world.interactables.count(), n, "all actions and the note")
	assert_true(_host._ready_to_use())
	return _host._ready_to_use()


func _press(k: int) -> void:
	var stand := _host._stands[k]
	var at := stand.global_position + stand.global_basis.z
	_world.patch.global_position = at
	assert_ne(_world.interactables.prompt(at), "")
	assert_true(_world.interactables.try_use(at))


func _reload() -> bool:
	var site := _host._site
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	_frame.remove_child(_host)
	assert_false(_host.is_in_group(Favours.BUSY))
	assert_false(_host.surprise_on())
	assert_eq(_world.interactables.count(), 0)
	_host.free()
	GameState.flags = saved["flags"]
	GameState.orbit = saved["orbit"]
	_open(site)
	return _place()


func test_six_local_wakes_reload_mid_move_and_finish_once() -> void:
	await _yard()
	assert_eq(Rules.JOBS, MOVES.keys())
	for site: int in MOVES:
		assert_false(HubPlan.entry("ochre", site).is_empty())
		_open(site)
		_host._tend()
		assert_eq(_world.interactables.count(), 0)
		assert_eq(_host.aside(), "")
		HubPlan.state(site)["woken"] = true
		if not _place():
			return
		var key := _host._flag
		assert_ne(_host.aside(), "")
		assert_false(GameState.flags.has(key), "the aside is read only")
		var path: Array = MOVES[site]
		var note := Rules.stands(site)
		_press(note)
		assert_true(_messages.has(_host._words.note(site)))
		assert_true(_host.surprise_on())
		assert_false(_host.is_in_group(Favours.BUSY))
		# Stop on a held bag, a selected lens, a half-tight pair or a rope in progress.
		var split := 3 if site == 4 or site == 5 else 5
		for i: int in split:
			_press(path[i])
		assert_true(_host.is_in_group(Favours.BUSY))
		assert_eq(_host.aside(), "")
		var halfway := _host._row.duplicate()
		assert_ne(halfway, Rules.start(site))
		assert_eq(GameState.flags[key], halfway)
		_world.patch.global_position = _frame.to_global(Vector3(80, 0, 0))
		_host._tend()
		assert_false(_host.is_in_group(Favours.BUSY))
		_world.patch.global_position = _frame.global_position
		if not _reload():
			return
		assert_eq(_host._row, halfway, str(site))
		var thanks := _host._words.thanks(site)
		for i: int in range(split, path.size()):
			assert_false(Rules.done(site, _host._row))
			assert_false(_messages.has(thanks))
			_press(path[i])
		assert_true(Rules.done(site, _host._row), str(site))
		assert_false(_host.is_in_group(Favours.BUSY))
		assert_eq(_messages.count(thanks), 1)
		if not _reload():
			return
		assert_eq(_host.aside(), "")
		assert_true(Rules.done(site, _host._row))
		_world.patch.global_position = _host._stands[path.back()].global_position
		assert_false(_world.interactables.try_use(_world.patch.global_position))
		assert_eq(_messages.count(thanks), 1)
		_host.free()
	assert_eq(GameState.flags.size(), 6, "six separate saves")


func test_replaced_floor_old_press_menu_and_another_world() -> void:
	await _yard()
	for site: int in [-1, 0, 1, 8]:
		assert_null(Favours.hub(_frame, {"planet": "ochre", "hub": site, "world": _world}))
	assert_null(Favours.hub(_frame, {"planet": "rime", "hub": 4, "world": _world}))
	assert_null(Favours.hub(_frame, {"planet": "ochre", "hub": 4}))
	_world.orbit = SliceOrbit.new()
	var sites := OrbitSites.new()
	_world.orbit.sites = sites
	_world.orbit.add_child(sites)
	sites.sm = SiteManager.new()
	sites.add_child(sites.sm)
	sites.sm.prefabs.resize(8)
	var yard := SitePrefab.new()
	_world.add_child(yard)
	sites.sm.prefabs[3] = yard
	HubPlan.state(3)["woken"] = true
	_open(3)
	_host._tend()
	assert_eq(_world.interactables.count(), 0)
	yard.content = Node3D.new()
	yard.add_child(yard.content)
	yard.is_built = true
	if not _place():
		return
	_press(4)
	_press(0)
	var at := _host._stands[1].global_position
	_world.patch.global_position = at
	var before := _host._row.duplicate()
	var stale: Callable = _world.interactables.nearest(at)["use"]
	_world.modal = true
	assert_false(_world.interactables.try_use(at))
	_host._tend()
	assert_false(_host.is_in_group(Favours.BUSY))
	_world.modal = false
	_world.patch.set_meta("aboard", true)
	assert_eq(_host.aside(), "")
	_world.patch.remove_meta("aboard")
	PlanetCfg.current = "rime"
	assert_false(_world.interactables.try_use(at))
	PlanetCfg.current = "ochre"
	var games := YardGames.new()
	games.name = "YardGames"
	games.world = _world
	games._result_t = 1.0
	_world.add_child(games)
	assert_false(_world.interactables.try_use(at))
	(games as Node).free()  # YardGames has a member called "free"
	yard.content.free()
	yard.content = Node3D.new()
	yard.add_child(yard.content)
	assert_false(_world.interactables.try_use(at))
	if not _place():
		return
	_world.patch.global_position = _host._stands[1].global_position
	stale.call()
	assert_eq(_host._row, before)
	_press(1)
	assert_ne(_host._row, before)
	GameState.flags = {}
	assert_eq(_host.aside(), "")
	_host._tend()
	assert_eq(_world.interactables.count(), 0)
	assert_true(GameState.flags.is_empty())


func test_bop_lane_board_and_approach_are_clear_even_before_the_board_registers() -> void:
	var line := Vector2(12, -16)
	var forward := Vector2(1, 1).normalized()
	var side := Vector2(-1, 1).normalized()
	for m: int in range(-3, 13):
		for across: int in range(-7, 8):
			assert_true(Ground.game_lane(3, line + m * forward + across * side))
	assert_true(Ground.game_lane(3, line + forward + 11 * side))
	assert_false(Ground.game_lane(3, -line))
	assert_false(Ground.game_lane(4, line))


func test_mistakes_can_be_undone_or_retried_and_bad_rows_cannot_index_props() -> void:
	for site: int in MOVES:
		for bad: Variant in [null, "?", {}, [], [-1], [0, 0, 0, 2.5], [3, 3, 3, 111], [0, 1, 1, 1, 4]]:
			assert_eq(Rules.read(site, bad), Rules.start(site))
	assert_eq(Rules.read(7, [0, 1, 0]), Rules.start(7))
	var glass := Rules.move(4, Rules.start(4), 0)
	assert_eq(Rules.move(4, glass, 2), glass)
	assert_eq(Rules.move(4, glass, 0), Rules.start(4))
	var turn := Rules.move(5, Rules.start(5), 0)
	assert_eq(Rules.move(5, turn, 1), turn)
	assert_eq(Rules.move(6, Rules.start(6), 3), Rules.start(6))
	var rope := Rules.move(7, Rules.start(7), 3)
	assert_eq(Rules.move(7, rope, 0), rope)
	assert_eq(Rules.move(7, rope, 3), Rules.start(7))


## Build the entire graph through the real save reader. Follow incoming
## edges back from all finishes, including all 528 complete lashings.
func test_every_saved_position_reaches_a_finish() -> void:
	for site: int in MOVES:
		var first := Rules.start(site)
		var queue: Array[Array] = [first]
		var seen := {}
		seen[str(first)] = true
		var parents := {}
		var finishes: Array[String] = []
		var failures: Array[String] = []
		var cursor := 0
		while cursor < queue.size() and queue.size() <= int(STATES[site]):
			var row := queue[cursor]
			cursor += 1
			var here := str(row)
			var from_save := Rules.read(site, JSON.parse_string(JSON.stringify(row)))
			if row != from_save:
				failures.append(here)
			var solved := Rules.done(site, row)
			if solved:
				finishes.append(here)
			for k: int in Rules.stands(site):
				var next := Rules.move(site, from_save, k)
				if from_save != row or (solved and next != row):
					failures.append(here)
				if next == row:
					continue
				var dest := str(next)
				(parents.get_or_add(dest, []) as Array).append(here)
				if not seen.has(dest):
					seen[dest] = true
					queue.append(next)
		assert_true(failures.is_empty(), "loads unchanged, no mutation or repeat finish")
		assert_eq(seen.size(), int(STATES[site]))
		assert_eq(finishes.size(), 528 if site == 7 else 1)
		var wins := {}
		while not finishes.is_empty():
			var win: String = finishes.pop_back()
			if wins.has(win):
				continue
			wins[win] = true
			for prev: String in parents.get(win, []):
				if not wins.has(prev):
					finishes.append(prev)
		assert_eq(wins.size(), seen.size(), "a way home from every row at %d" % site)


func test_background_setup_keeps_the_one_invitation_for_the_player() -> void:
	var away := InputGuard.away
	var note := Favours.new()
	InputGuard.away = true
	assert_false(note._can_welcome(12.0))
	InputGuard.away = false
	assert_true(note._can_welcome(12.0))
	assert_false(note._can_welcome(56.0))
	note._introduced = true
	assert_false(note._can_welcome(12.0))
	note._introduced = false
	note._started = true
	assert_false(note._can_welcome(12.0))
	note.free()
	InputGuard.away = away
