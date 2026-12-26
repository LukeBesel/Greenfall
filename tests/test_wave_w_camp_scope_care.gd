extends GutTest
## The telescope fades from the system to the picked world in about a third of a second. The focus can
## still move on to another world in that time: the first world's picture came, but its readings and the
## paid care package went to the other one, even to the planet Lumi stands on, where it does nothing.

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, CradleMode.profile, CradleMode.persist, GameState.get_currency("cubes"), GameState.stats, GameState.saved_unix]
	CradleMode.persist = false
	GameState.stats = GameState.stats.duplicate(true)
	RemoteProgress._acc = 0.0
	SaveManager._timer = 0.0  # a dev folder turns the autosave on: not in the middle of this test
	SaveManager.dev_dir = "w_camp_care_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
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
	GameState.currencies["cubes"] = _keep[3]
	GameState.stats = _keep[4]
	GameState.saved_unix = _keep[5]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


## A round planet's save with a small crew and plenty of land left for it.
func _save(planet: String) -> Dictionary:
	return {"saved_unix": 1000.0, "current_hub": 0, "world": {},
		"orbit": {"schema": 1, "planet_id": planet,
			"robots": {"v": 1, "robots": [
				{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]},
				{"name": "B", "type": "haulbug", "tier": 0, "hub": 500, "dir": [0, 1, 0]}]},
			"crew_regions": {"pct": [1200, 10000], "hubs": {"500": [80000.0, 0.0, 3000, 76000.0]}},
			"hub_worlds": {"0": {"hub_level": 3}}}}


func _entry(view: TelescopeView, planet: String) -> int:
	for i: int in view.entries.size():
		if str((view.entries[i]["world"] as Dictionary).get("planet", "")) == planet:
			return i
	return -1


func test_the_care_package_goes_to_the_world_in_the_picture() -> void:
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	add_child_autofree(screen)
	var view := TelescopeView.new()
	screen.add_child(view)
	view._build()
	view._root.show()
	view._show_system()
	await wait_process_frames(4)
	var away := _entry(view, "verdance")
	var here := _entry(view, "ochre")
	assert_true(bool(view.entries[away]["visited"]), "a crew works on the first planet")
	assert_true(bool(view.entries[here]["here"]), "Lumi stands on the second")
	view._on_pick(away)
	(view._bar.get_child(here) as Button).grab_focus()
	assert_eq(view.picked, here, "the focus has moved on while the picture fades")
	await wait_until(func() -> bool: return view.mode == "remote", 3.0)
	assert_eq(view.mode, "remote")
	assert_eq(view.picked, away, "the world in the picture is the picked one")
	assert_string_contains(view._left.text, tr("Verdance"))
	GameState.currencies["cubes"] = BigNum.from_float(RemoteProgress.care_cost() * 3.0)
	view._on_care()
	assert_almost_eq(GameState.get_currency("cubes").to_float(), RemoteProgress.care_cost() * 2.0, 0.001, "one package is paid")
	assert_gt(RemoteProgress.boost_left(view.entries[away]["world"]), 0.0, "the crew in the picture gets it")
	assert_eq(RemoteProgress.boost_left(view.entries[here]["world"]), 0.0, "not the planet Lumi stands on")
