extends GutTest
## Tidewell's two later visions, "The small turtles" and "The bell in the fog": each plays to its end, can be
## left at once, is counted once in the Codex and stays so after a save, and what it tells really happens.
## What holds for every vision is in test_visions.gd and test_vision_sets.gd.

const NEW: Array[String] = ["tidewell_turtles", "tidewell_bell"]
const BY_AGE: Array[String] = ["The reef awake", "The small turtles", "The bell in the fog", "The evening ferry", "The gardeners"]
const Turtles := preload("res://story/visions/tidewell_turtles.gd")
const Bell := preload("res://story/visions/tidewell_bell.gd")


## As much of a world as a vision needs: somebody who has to keep still meanwhile.
class Place extends Node3D:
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
	GameState.new_game()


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


func _place() -> Place:
	var w := Place.new()
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	return w


func _count() -> Array[String]:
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


# --- Playing them ----------------------------------------------------------------------------------

func test_both_play_to_the_end_by_themselves() -> void:
	for id: String in NEW:
		var w: Place = _place()
		var ended: Array[int] = [0]
		var p: VisionPlayer = VisionPlayer.open(w, id)
		assert_not_null(p, id)
		if p == null:
			continue
		p.finished.connect(func() -> void: ended[0] += 1)
		assert_true(await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY, 90.0), "%s: the picture comes" % id)
		var last: float = 0.0
		Engine.time_scale = 5.0
		var t0: int = Time.get_ticks_msec()
		while is_instance_valid(p) and not p._done and Time.get_ticks_msec() - t0 < 90000:
			last = maxf(last, p.picture_t)
			await get_tree().process_frame
		Engine.time_scale = 1.0
		assert_eq(ended[0], 1, "%s ends once, by itself" % id)
		assert_gt(last, 19.0, "%s is shown whole" % id)
		assert_false(VisionPlayer.playing())
		await get_tree().process_frame
		await get_tree().process_frame
		assert_null(w.get_node_or_null("VisionPlayer"), "%s leaves nothing behind" % id)
		assert_false(get_viewport().disable_3d, "%s gives the game back" % id)


func test_both_can_be_left_early() -> void:
	for id: String in NEW:
		var w: Place = _place()
		var p: VisionPlayer = VisionPlayer.open(w, id)
		assert_not_null(p, id)
		if p == null:
			continue
		assert_true(await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY and p.picture_t > 0.3, 90.0), "%s: the picture comes" % id)
		p.close()
		assert_true(p.skipped, "%s was left" % id)
		var took: float = 0.0  # in game time, so a busy computer changes nothing
		while VisionPlayer.playing() and took < 2.0:
			await get_tree().process_frame
			took += minf(get_process_delta_time(), 0.1)
		assert_lt(took, 0.6, "%s ends at once" % id)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_null(w.get_node_or_null("VisionPlayer"), "%s leaves nothing behind" % id)
		assert_false(get_viewport().disable_3d, "%s gives the game back" % id)


## Sounds that are ready only after the picture has begun join it where it is: the bell is heard when it swings.
func test_a_late_sound_keeps_time_with_the_picture() -> void:
	for id: String in NEW:
		var p: VisionPlayer = VisionPlayer.open(_place(), id)
		assert_not_null(p, id)
		if p == null:
			continue
		assert_true(await _wait(func() -> bool: return p.phase == VisionPlayer.Phase.PLAY and not p._beds.is_empty(), 90.0), "%s: picture and sound are there" % id)
		for bed: AudioStreamPlayer in p._beds:
			bed.free()
		p._beds.clear()
		p.picture_t = 6.0
		p._start_beds()
		assert_eq(p._beds.size(), StorySfx.vision_beds(id).size(), id)
		for i: int in p._beds.size():
			if not bool(StorySfx.vision_beds(id)[i][2]):  # the background has no time to keep
				assert_between(p._beds[i].get_playback_position(), 5.9, 8.0, "%s: %s" % [id, StorySfx.vision_beds(id)[i][0]])
		p.close()
		assert_true(await _wait(func() -> bool: return not VisionPlayer.playing(), 5.0), "%s is over" % id)
		await get_tree().process_frame


# --- The Codex -------------------------------------------------------------------------------------

func test_the_codex_counts_them_once() -> void:
	CradleMode.worlds().append({"index": CradleMode.worlds().size(), "planet": "tidewell"})
	var all_: int = VisionTvs.total("verdance") + VisionTvs.total("tidewell")
	assert_eq(VisionTvs.total("tidewell"), BY_AGE.size())
	assert_eq(_count()[1], "0 / %d" % all_)
	for i: int in NEW.size():
		assert_true(VisionTvs.keep(NEW[i]), "%s is new" % NEW[i])
		assert_false(VisionTvs.keep(NEW[i]), "%s only once" % NEW[i])
		assert_eq(_count()[1], "%d / %d" % [i + 1, all_])
	var page: Array[String] = _count()
	assert_true("2.  " + BY_AGE[1] in page, str(page))
	assert_true("3.  " + BY_AGE[2] in page, str(page))
	assert_false("4.  " + BY_AGE[3] in page, "the others stay a secret")
	# Through a save, as it is written and read again.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(VisionTvs.found_ids("tidewell"), NEW)
	assert_eq(_count()[1], "2 / %d" % all_, "still counted after a save")
	assert_false(VisionTvs.keep(NEW[0]), "and not found a second time")


func test_five_places_five_moments() -> void:
	var names: Array[String] = []
	for v: Dictionary in VisionTvs.visions("tidewell"):
		names.append(str(v["name"]))
	assert_eq(names, BY_AGE, "listed oldest first")
	var sites: Dictionary = {}
	var minute: float = 0.0
	for s: Dictionary in VisionTvs.slots("tidewell"):
		assert_false(sites.has(int(s["site"])), "one TV at a base")
		sites[int(s["site"])] = str(s["vision"])
		assert_gt(float(s["minute"]), minute, "in the order Lumi reaches them")
		minute = float(s["minute"])
	assert_eq(str(sites.get(3, "")), "tidewell_turtles", "on the sandbar of the Ore Barge")
	assert_eq(str(sites.get(5, "")), "tidewell_bell", "at the Bell Moorings")


# --- What they tell --------------------------------------------------------------------------------

func test_every_small_turtle_reaches_the_sea() -> void:
	var brood: Array[Dictionary] = Turtles.Set.brood()
	assert_eq(brood.size(), Turtles.Set.SMALL)
	for d: Dictionary in brood:
		assert_lt(float(d["wet"]), 19.0, "the water has it before the picture ends")
	var last: Dictionary = brood[-1]
	assert_true(bool(last["last"]))
	assert_gt(Turtles.Set.at(last, 8.0).y, Turtles.Set.at(last, 3.0).y + 0.4, "it goes up the beach first")
	assert_lt(Turtles.Set.moonlight(4.5), 0.3, "while the cloud covers the moon")
	assert_gt(Turtles.Set.moonlight(12.0), 0.95, "then the moon is out")
	assert_lt(Turtles.Set.at(last, 19.0).y, 0.0, "and it finds the way")
	for d: Dictionary in brood.slice(0, -1):
		assert_lt(float(d["wet"]), float(last["wet"]), "it is the last")


func test_the_boat_stops_to_listen_and_then_follows_the_bell() -> void:
	var way: PackedVector4Array = Bell.Set.way()
	var each: float = Bell.Set.WAY_DT
	var bell := Vector2(Bell.Set.BUOY.x, Bell.Set.BUOY.z)
	var went := func(a: float, b: float) -> float: return Vector2(way[int(a / each)].x, way[int(a / each)].y).distance_to(Vector2(way[int(b / each)].x, way[int(b / each)].y))
	assert_lt(float(went.call(4.0, 5.0)), 0.4, "the oar rests")
	assert_gt(float(went.call(11.0, 12.0)), 0.9, "and pulls again")
	var end := Vector2(way[-1].x, way[-1].y)
	assert_gt(end.distance_to(bell), 4.0, "they do not run into it")
	assert_lt(end.distance_to(bell), Vector2(way[0].x, way[0].y).distance_to(bell) - 8.0, "they come nearer")
	var off: float = absf(angle_difference(way[-1].z, atan2(bell.x - end.x, end.y - bell.y)))
	assert_lt(off, 0.35, "and head for it")


## Nothing in either picture may flicker: no light turns from brighter to darker more than three times a second.
func test_no_light_flickers() -> void:
	for id: String in NEW:
		var st: VisionScenes.Stage = VisionScenes.make(id)
		st.length_s = 20.0
		add_child(st)
		for part: Callable in st.steps():
			part.call()
		var seen: Array[float] = []
		for i: int in 401:
			st.tick(i * 0.05)
			seen.append(st.sun.light_energy + st.env.ambient_light_energy)
		var turns: int = 0
		var most: float = 0.0
		for i: int in range(2, seen.size()):
			most = maxf(most, absf(seen[i] - seen[i - 1]))
			if (seen[i] - seen[i - 1]) * (seen[i - 1] - seen[i - 2]) < -0.000001:
				turns += 1
		assert_lt(turns, 6, "%s: its light comes and goes calmly" % id)
		assert_lt(most, 0.15, "%s: and never jumps" % id)
		st.free()
