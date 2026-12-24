extends GutTest
## What Lumi has seen on the old TVs can be watched again: in the Codex, listed by planet and played on
## any of them, and at the old TV of every planet's Museum, which plays them one after the other.

class Yard extends Node3D:
	var interactables: Interactables
	var patch: Node3D


var _world: Node3D
var _was_enabled: bool
var _dev: Dictionary
var _kept: Array
var _profile: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	StorySfx.finish_pending()
	get_tree().paused = false
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func before_each() -> void:
	_dev = DevHooks.args.duplicate(true)
	_kept = [GameState.flags, GameState.stats, GameState.orbit]
	_profile = CradleMode.profile
	if is_instance_valid(_world):
		GameState.flags = GameState.flags.duplicate(true)
	else:
		GameState.flags = {}
		GameState.stats = {}
		GameState.orbit = {"schema": 1}
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	if VisionPlayer.playing():
		VisionPlayer.current.close()
		await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0)
		await get_tree().process_frame
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	CradleMode.profile = _profile
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _been_to(planet: String) -> void:
	CradleMode.worlds().append({"index": CradleMode.worlds().size(), "planet": planet})


func _hall(planet: String) -> Museum:
	DevHooks.args["museum-planet"] = planet
	GameState.flags["museum_built"] = true
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	autofree(yard.interactables)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	var m := Museum.new()
	m.world = yard
	yard.add_child(m)
	m._build_hall(false)
	return m


## Puts Lumi before the old TV and gives back what E says there.
func _stand_at_tv(m: Museum) -> String:
	var yard: Yard = m.world
	yard.patch.global_position = m.to_global((m.plinths["visions"] as Node3D).position + Vector3(0, 0, 0.9))
	m._process(0.2)
	return yard.interactables.prompt(yard.patch.global_position)


func _texts(n: Node) -> Array[String]:
	var out: Array[String] = []
	for c: Node in n.find_children("*", "", true, false):
		if c is Label or c is Button:
			out.append(str(c.get("text")))
	return out


func _visions_page() -> Array[String]:
	var cx := CodexScreen.new()
	add_child_autofree(cx)
	var list := VBoxContainer.new()
	add_child_autofree(list)
	cx._build_visions(list, "")
	return _texts(list)


# --- The Codex's list ------------------------------------------------------------------------------

func test_one_planet_is_listed_without_its_name() -> void:
	GameState.flags["visions_found"] = ["sea"]
	assert_eq(CodexScreen.vision_planets(), ["verdance"] as Array[String])
	assert_eq(_visions_page(), ["VISIONS ON OLD TVS", "1 / 5", "1.  The warm sea", "2.  ? ? ?", "3.  ? ? ?", "4.  ? ? ?", "5.  ? ? ?"] as Array[String])


func test_a_later_planet_is_listed_once_lumi_knows_it() -> void:
	_been_to("ochre")
	var page: Array[String] = _visions_page()
	assert_eq(CodexScreen.vision_planets(), ["verdance", "ochre"] as Array[String])
	assert_eq(page[1], "0 / %d" % (VisionTvs.total("verdance") + VisionTvs.total("ochre")), "it counts what is listed")
	assert_true("VERDANCE" in page and "OCHRE" in page)
	assert_false("TIDEWELL" in page, "no word of a planet he has not seen")
	GameState.flags["visions_found"] = ["rime_lake"]
	assert_eq(CodexScreen.vision_planets(), ["verdance", "ochre", "rime"] as Array[String], "a vision of it is enough")
	page = _visions_page()
	assert_eq(page[1], "1 / %d" % (VisionTvs.total("verdance") + VisionTvs.total("ochre") + VisionTvs.total("rime")))
	assert_true(page.any(func(t: String) -> bool: return t.ends_with("The lake that never froze")))


func test_a_release_of_one_planet_says_nothing_of_the_others() -> void:
	DevHooks.args.erase("open-planets")
	DevHooks.args["close-planets"] = true
	GameState.flags["visions_found"] = ["sea", "rime_lake"]
	assert_eq(CodexScreen.vision_planets(), ["verdance"] as Array[String])
	assert_eq(_visions_page()[1], "1 / 5")
	assert_eq(Museum.progress(Museum.exhibit("visions")), Vector2i(1, 5))


# --- The Museums ---------------------------------------------------------------------------------------

func test_every_hall_has_the_old_tv_and_keeps_its_size() -> void:
	for pid: String in VisionTvs.planets():
		var mine: Array = Museum.shown(pid).filter(func(x: Dictionary) -> bool: return str(x["kind"]) == "visions")
		assert_eq(mine.size(), 1, pid)
		var all_: bool = Museum.whole(pid)
		assert_eq(Museum.progress(mine[0]), Vector2i(0, VisionTvs.total("" if all_ else pid)), pid)
		var where: int = 0
		var longest: int = 0
		for r: Array in Museum.rows(pid):
			where += r.count("visions")
			longest = maxi(longest, r.size())
		assert_eq(where, 1, "%s: it has a plinth" % pid)
		var wide: bool = pid in ["verdance", "anvil"]
		assert_lte(longest, 8 if wide else 4)
		assert_eq(Museum.size(pid), Vector2(MuseumHall.WIDTH if wide else MuseumHall.SMALL_WIDTH, MuseumHall.depth(5 if all_ else 2)), "%s: the last hall has a row for what people left behind, the others are as large as before" % pid)


func test_the_finds_of_a_planet_fill_its_own_hall() -> void:
	GameState.flags["visions_found"] = VisionTvs.visions("ochre").map(func(v: Dictionary) -> String: return str(v["id"]))
	for pid: String in ["verdance", "ochre", "anvil"]:
		var x: Dictionary = Museum.shown(pid).filter(func(e: Dictionary) -> bool: return str(e["kind"]) == "visions")[0]
		assert_eq(Museum.is_full(x), pid == "ochre", pid)


func test_a_finish_earned_before_stays() -> void:
	GameState.flags = {"museum_built": true, "museum_complete": true, "museum_ochre": true}
	for pid: String in ["ochre", "anvil"]:
		var m := _hall(pid)
		m._refresh_exhibits()
		assert_true(GameState.flags["museum_ochre"])
		assert_true(GameState.flags["museum_complete"])
		assert_false(Museum.check_planet(pid))
		assert_false(Museum.check_complete())


func test_the_set_is_lit_without_a_light_of_its_own() -> void:
	var m := _hall("ochre")
	m.fill_all()
	assert_eq(m.plinths["visions"].get_node("Top").get_child_count(), 0, "nothing stands there before the first find")
	assert_eq(_stand_at_tv(m), tr("E   read the plaque"))
	GameState.flags["visions_found"] = ["ochre_river"]
	m._refresh_exhibits()
	m.fill_all()
	var top: Node = m.plinths["visions"].get_node("Top")
	assert_eq(top.get_child_count(), 1)
	assert_eq(top.find_children("*", "Light3D", true, false).size(), 0)
	var mesh: Mesh = (top.get_child(0) as MeshInstance3D).mesh
	var lit: int = 0
	for s: int in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as StandardMaterial3D
		lit += 1 if mat and mat.emission_enabled and mat.emission_texture != null else 0
	assert_eq(lit, 1, "its glass, and nothing else")


func test_the_hall_plays_them_oldest_first_and_round_again() -> void:
	GameState.flags["visions_found"] = ["ochre_convoy", "town", "ochre_river", "sea"]
	var m := _hall("ochre")
	assert_eq(_stand_at_tv(m), tr("E   Watch a vision"))
	var got: Array[String] = []
	for i: int in 3:
		got.append(m._next_vision())
		m._use_focus()
		assert_true(VisionPlayer.playing())
		assert_eq((m.world as Yard).interactables.prompt((m.world as Yard).patch.global_position), "", "E belongs to the picture")
		VisionPlayer.current._end()
		await get_tree().process_frame
	assert_eq(got, ["ochre_river", "ochre_convoy", "ochre_river"] as Array[String], "only this planet's, by age")
	assert_eq(m._next_vision(), "ochre_convoy")
	(m.world as Yard).patch.global_position = m.to_global(Vector3(0, 0, 12))
	m._process(0.2)
	_stand_at_tv(m)
	assert_eq(m._next_vision(), "ochre_river", "a new visit starts from the oldest")
	var whole := _hall("anvil")
	_stand_at_tv(whole)
	assert_eq(whole._next_vision(), "sea", "the last hall has them all")


# --- In the game ---------------------------------------------------------------------------------------

func _start() -> void:
	if is_instance_valid(_world):
		return
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _wait(func() -> bool: return _world.get("orbit") != null and (_world.get("orbit") as SliceOrbit).layers != null and _world.get("codex") != null, 240.0)
	await _wait(func() -> bool: return not StoryScene.busy(_world), 20.0)
	_kept = [GameState.flags.duplicate(true), GameState.stats, GameState.orbit]
	_profile = CradleMode.profile


func test_a_vision_of_any_planet_plays_here_and_comes_back_to_its_page() -> void:
	await _start()
	var ids: Array[String] = []
	for pid: String in VisionTvs.planets():
		ids.append(str(VisionTvs.visions(pid)[0]["id"]))
	GameState.flags["visions_found"] = ids
	var cx: CodexScreen = _world.get("codex")
	(_world.get("orbit") as SliceOrbit).open_codex("codex")
	for id: String in ids:
		await get_tree().process_frame
		for b: Node in cx.find_children("*", "Button", true, false):
			if (b as Button).text.ends_with(".  " + tr(str(VisionTvs.vision(id)["name"]))):
				(b as Button).pressed.emit()
		assert_true(cx._d_watch.visible, id)
		cx._d_watch.pressed.emit()
		assert_true(await _wait(func() -> bool: return VisionPlayer.playing(), 5.0), "%s starts" % id)
		if not VisionPlayer.playing():
			continue
		assert_eq(VisionPlayer.current.id, id)
		assert_true(await _wait(func() -> bool: return not VisionPlayer.playing() or VisionPlayer.current.phase == VisionPlayer.Phase.PLAY, 60.0), "%s: the picture comes" % id)
		if VisionPlayer.playing():
			VisionPlayer.current.close()
		else:  # its set would not build: tests/test_visions.gd says so; the way back is the same
			gut.p("%s has no picture yet" % id)
		assert_true(await _wait(func() -> bool: return cx.is_open, 5.0), "back in the Codex")
		assert_eq(cx._tab, "codex")
		assert_eq(cx._last_entry, "vision:" + id)
		assert_eq(cx._d_name.text, tr(str(VisionTvs.vision(id)["name"])), "on the same page")
	cx.close_screen()


func test_e_in_the_real_hall() -> void:
	await _start()
	DevHooks.args["museum-here"] = true
	DevHooks.args["museum-planet"] = "anvil"
	GameState.flags["museum_built"] = true
	GameState.flags["visions_found"] = ["sea", "anvil_office"]
	var had: Node = _world.get_node_or_null("Museum")
	if had:
		had.free()
	var m: Museum = Museum.attach(_world)
	assert_not_null(m)
	var lumi: Patch = _world.get("patch")
	var at: Vector3 = m.to_global((m.plinths["visions"] as Node3D).position + Vector3(0, 0.1, 0.95))
	lumi.place_on_sphere(at, -m.global_basis.z)
	m._process(0.2)
	assert_eq(m._focus_id, "visions")
	var items: Interactables = _world.get("interactables")
	assert_eq(items.prompt(lumi.global_position), tr("E   Watch a vision"))
	m._use_focus()
	assert_true(VisionPlayer.playing())
	assert_eq(VisionPlayer.current.id, "sea")
	assert_true(await _wait(func() -> bool: return VisionPlayer.current.phase == VisionPlayer.Phase.PLAY, 60.0))
	VisionPlayer.current.close()
	assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0))
	await get_tree().process_frame
	assert_true((lumi.input as PlayerInput).enabled, "Lumi can go on")
	assert_false((_world.get("codex") as CodexScreen).is_open, "nothing opens after it")
	assert_eq(m._next_vision(), "anvil_office")
	m.queue_free()
