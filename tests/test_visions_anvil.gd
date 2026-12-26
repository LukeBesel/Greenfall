extends GutTest
## Anvil's two newest visions: the first bridge (Twin Flues, long before there were people) and hands in
## the sand (Cinder Gate). Each has its TV, plays to its end, can be left early, never flickers, and
## counts once in the Codex and in the Museum. How a set is built is in test_vision_sets.gd.

const NEW: Array[String] = ["anvil_bridge", "anvil_hands"]
const SITES: Dictionary = {"anvil_bridge": 14, "anvil_hands": 0}
const LENGTH: float = 20.0

class Yard extends Node3D:
	var interactables: Interactables
	var patch: Node3D


var _was_enabled: bool
var _dev: Dictionary
var _kept: Array
var _profile: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false


func after_all() -> void:
	InputGuard.release_all()
	StorySfx.finish_pending()
	SaveManager.enabled = _was_enabled


func before_each() -> void:
	_dev = DevHooks.args.duplicate(true)
	_kept = [GameState.flags, GameState.stats, GameState.orbit]
	_profile = CradleMode.profile
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	Engine.time_scale = 1.0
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


func _yard() -> Yard:
	var y := Yard.new()
	add_child_autofree(y)
	y.interactables = Interactables.new()
	autofree(y.interactables)
	y.patch = Node3D.new()
	y.add_child(y.patch)
	return y


func _set_of(id: String) -> VisionScenes.Stage:
	var st: VisionScenes.Stage = VisionScenes.make(id)
	st.length_s = LENGTH
	add_child_autofree(st)
	for part: Callable in st.steps():
		part.call()
	return st


## What the Codex lists: its count, and the names on its buttons.
func _page() -> Array[String]:
	var cx := CodexScreen.new()
	add_child_autofree(cx)
	var list := VBoxContainer.new()
	add_child_autofree(list)
	cx._build_visions(list, "")
	var out: Array[String] = []
	for c: Node in list.find_children("*", "", true, false):
		if c is Label or c is Button:
			out.append(str(c.get("text")))
	return out


# --- Where they are found ------------------------------------------------------------------------------

func test_each_has_one_tv_at_its_own_base() -> void:
	var all_: Array = VisionTvs.visions("anvil")
	assert_eq(all_.size(), 5)
	assert_eq(VisionTvs.slots("anvil").size(), 5, "a TV for every vision")
	for i: int in all_.size():
		assert_eq(int(all_[i]["age"]), i + 1, "oldest first")
	assert_eq(str(all_[0]["id"]), "anvil_bridge", "nobody lived here yet")
	for id: String in NEW:
		var at: Array = VisionTvs.slots("anvil").filter(func(s: Dictionary) -> bool: return str(s["vision"]) == id)
		assert_eq(at.size(), 1, id)
		assert_eq(int(at[0]["site"]), int(SITES[id]), "%s shows the place its TV stands in" % id)
	var order: Array[String] = VisionTvs.order_for(4711, "anvil")
	assert_eq(order, VisionTvs.order_for(12, "anvil"), "the same in every game")
	for id: String in NEW:
		assert_eq(order.count(id), 1, id)


# --- Watching them ---------------------------------------------------------------------------------------

func test_both_play_to_their_end() -> void:
	var yard := _yard()
	for id: String in NEW:
		var p: VisionPlayer = VisionPlayer.open(yard, id)
		assert_not_null(p, id)
		var got: Array = []
		p.finished.connect(func() -> void: got.append_array([p.skipped, p.picture_t]))
		assert_true(await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY, 60.0), "%s: the picture comes" % id)
		assert_not_null(p._stage, "%s has its set" % id)
		Engine.time_scale = 4.0
		assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 60.0), "%s ends by itself" % id)
		Engine.time_scale = 1.0
		assert_eq(got.size(), 2, "%s says so once" % id)
		if got.size() == 2:
			assert_false(got[0], "%s was not cut short" % id)
			assert_gte(float(got[1]), float(VisionTvs.cfg().get("length_s", LENGTH)), "%s was shown whole" % id)
		await get_tree().process_frame
		assert_null(yard.get_node_or_null("VisionPlayer"), "%s leaves nothing behind" % id)


func test_both_can_be_left_early() -> void:
	var yard := _yard()
	for id: String in NEW:
		for key: String in ["interact", "ui_cancel"]:
			var p: VisionPlayer = VisionPlayer.open(yard, id)
			var got: Array = []
			p.finished.connect(func() -> void: got.append_array([p.skipped, p.picture_t]))
			assert_true(await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY and p.picture_t > 0.5, 60.0), "%s: the picture comes" % id)
			var ev := InputEventAction.new()
			ev.action = key
			ev.pressed = true
			p._input(ev)
			assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 3.0), "%s: %s ends it" % [id, key])
			assert_eq(got.size(), 2, id)
			if got.size() == 2:
				assert_true(got[0], "%s was left" % id)
				assert_lt(float(got[1]), LENGTH * 0.5, id)
			await get_tree().process_frame


## While the static is still up and the set half built.
func test_both_can_be_left_before_the_picture_comes() -> void:
	var yard := _yard()
	for id: String in NEW:
		var p: VisionPlayer = VisionPlayer.open(yard, id)
		await _wait(func() -> bool: return p._stage != null, 20.0)
		p.close()
		assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0), id)
		await get_tree().process_frame
		assert_false(get_viewport().disable_3d, "%s: the game's own picture is back" % id)


## Every light, every fifth of a tenth of a second: it may swell and fade, and no more than that.
func test_nothing_in_them_flickers() -> void:
	for id: String in NEW:
		var st := _set_of(id)
		var lamps: Array[Node] = st.find_children("*", "Light3D", true, false)
		assert_gt(lamps.size(), 1, id)
		var last: Array[float] = []
		var way: Array[float] = []
		var turns: Array[int] = []
		for l: Node in lamps:
			last.append(-1.0)
			way.append(0.0)
			turns.append(0)
		var most: float = 0.0
		for i: int in int(LENGTH * 50.0) + 1:
			st.tick(i / 50.0)
			for k: int in lamps.size():
				var e: float = (lamps[k] as Light3D).light_energy
				if last[k] >= 0.0:
					var d: float = e - last[k]
					most = maxf(most, absf(d))
					if absf(d) > 0.0001:
						if way[k] * d < 0.0:
							turns[k] += 1
						way[k] = d
				last[k] = e
		for k: int in lamps.size():
			assert_lte(turns[k], 4, "%s: %s swells and fades, it does not flicker" % [id, lamps[k].name])
		assert_lt(most, 0.25, "%s: no light jumps" % id)


## The eye glides; with reduced motion it all but stays.
func test_the_eye_never_jumps() -> void:
	for id: String in NEW:
		var st := _set_of(id)
		for calm_: bool in [false, true]:
			st.calm = calm_
			var been: Vector3 = Vector3.INF
			var most: float = 0.0
			var turned: float = 0.0
			var looked: Vector3 = Vector3.ZERO
			for i: int in int(LENGTH * 10.0) + 1:
				st.tick(i / 10.0)
				var look: Vector3 = -st.cam.basis.z
				if i > 0:
					most = maxf(most, been.distance_to(st.cam.position))
					turned = maxf(turned, looked.angle_to(look))
				been = st.cam.position
				looked = look
			gut.p("%s%s: at most %.2f m and %.1f degrees in a tenth of a second" % [id, " (calm)" if calm_ else "", most, rad_to_deg(turned)])
			assert_lt(most, 0.03 if calm_ else 0.4, id)
			assert_lt(rad_to_deg(turned), 0.3 if calm_ else 4.0, id)


# --- Counting them ---------------------------------------------------------------------------------------

func test_the_codex_counts_them() -> void:
	var there: int = VisionTvs.total("verdance") + VisionTvs.total("anvil")
	CradleMode.worlds().append({"index": CradleMode.worlds().size(), "planet": "anvil"})
	assert_eq(CodexScreen.vision_planets(), ["verdance", "anvil"] as Array[String])
	assert_eq(_page()[1], "0 / %d" % there)
	for i: int in NEW.size():
		assert_true(VisionTvs.keep(NEW[i]), "new to him")
		assert_false(VisionTvs.keep(NEW[i]), "a second time adds nothing")
		assert_eq(_page()[1], "%d / %d" % [i + 1, there])
	assert_eq(VisionTvs.found_ids("anvil").size(), 2)
	var page: Array[String] = _page()
	assert_eq(page.filter(func(t: String) -> bool: return t.ends_with("? ? ?")).size(), there - 2, "the rest are still to be found")
	for id: String in NEW:
		var nm: String = tr(str(VisionTvs.vision(id)["name"]))
		assert_eq(page.filter(func(t: String) -> bool: return t.ends_with(nm)).size(), 1, "%s is listed once" % id)
	assert_eq(Museum.progress(Museum.exhibit("visions")), Vector2i(2, VisionTvs.total()))
	# And after the game was saved and loaded.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(_page()[1], "2 / %d" % there)
	for id: String in NEW:
		assert_true(VisionTvs.is_found(id), id)
