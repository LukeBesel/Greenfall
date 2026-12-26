extends GutTest
## The telescope's fade to a picked world went on after the telescope was closed: it built the world's
## picture in a view that was already gone. Two picks in a row ran two fades and built it twice.

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, CradleMode.profile, CradleMode.persist, GameState.saved_unix, get_tree().root.disable_3d]
	CradleMode.persist = false
	RemoteProgress._acc = 0.0
	SaveManager._timer = 0.0  # a dev folder turns the autosave on: not in the middle of this test
	SaveManager.dev_dir = "w_camp_fade_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": 1, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 2, "slot": 12, "name": "Ochre", "planet": "ochre"}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	for w: Dictionary in CradleMode.worlds():
		assert_true(SaveManager.write_dict(SaveManager.slot_path(int(w["slot"])), _save(str(w["planet"]))))


func after_each() -> void:
	var dir := SaveManager.slot_path(0).get_base_dir()
	for w: Dictionary in CradleMode.worlds():
		DirAccess.remove_absolute(SaveManager.slot_path(int(w["slot"])))
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(dir.get_base_dir())
	SaveManager.dev_dir = _keep[0]
	CradleMode.profile = _keep[1]
	CradleMode.persist = _keep[2]
	GameState.saved_unix = _keep[3]
	get_tree().root.disable_3d = _keep[4]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


## A round planet's save with a small crew.
func _save(planet: String) -> Dictionary:
	return {"saved_unix": 1000.0, "current_hub": 0, "world": {},
		"orbit": {"schema": 1, "planet_id": planet,
			"robots": {"v": 1, "robots": [{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]}]},
			"crew_regions": {"pct": [1200, 10000], "hubs": {"500": [80000.0, 0.0, 3000, 76000.0]}},
			"hub_worlds": {"0": {"hub_level": 3}}}}


## The telescope on its system view, and the entry of the world that can be picked.
func _scope() -> Array:
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	add_child_autofree(screen)
	var view := TelescopeView.new()
	screen.add_child(view)
	view._build()
	view._root.show()
	view._show_system()
	await wait_process_frames(4)
	for i: int in view.entries.size():
		if bool(view.entries[i]["visited"]):
			return [view, i]
	return [view, -1]


func test_a_fade_ends_with_the_telescope() -> void:
	var scope: Array = await _scope()
	var view: TelescopeView = scope[0]
	view._on_pick(scope[1])
	view.is_open = true
	view.close_view()
	await wait_seconds(0.8)
	assert_eq(view.mode, "system", "nothing opens in a telescope that is closed")
	assert_null(view.district)


func test_two_picks_in_a_row_build_one_picture() -> void:
	var scope: Array = await _scope()
	var view: TelescopeView = scope[0]
	var built: Array[Node] = []
	view._vp.child_entered_tree.connect(func(n: Node) -> void:
		if n is RemoteDistrict:
			built.append(n))
	view._on_pick(scope[1])
	await wait_process_frames(2)
	view._on_pick(scope[1])
	await wait_until(func() -> bool: return view.mode == "remote", 3.0)
	await wait_seconds(0.8)
	assert_eq(view.mode, "remote")
	assert_eq(built.size(), 1)
	assert_almost_eq(float(view._lens.get_shader_parameter("fade")), 0.0, 0.001, "and the picture is clear at the end")
