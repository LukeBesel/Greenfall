extends GutTest
## Every tick of progress is a legal save point. Take every branch in both
## orders with a fresh dictionary after each press, including the last one.

const Rules := preload("res://planet/planets/verdance/favours/rules.gd")
const Plot := preload("res://planet/planets/verdance/favours/plot.gd")
const Objects := preload("res://planet/planets/verdance/favours/keepsakes.gd")
const Tables := preload("res://planet/planets/verdance/favours/workplaces.gd")
const WORDS := "res://tools/words/new/astra-favours-verdance.json"
const LANGS := ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const HOMES := {2: "vf_piano", 4: "vf_clock", 5: "vf_bus", 1: "vf_kite", 3: "vf_tap", 6: "vf_nest"}


func test_hubs_stable_ids_and_all_dependencies() -> void:
	var ids := {}
	var entries: Dictionary = Economy.read_json(Rules.DATA)["favours"]
	assert_eq(entries.size(), 6)
	for site: int in [-1, 0, 7, 8, 9, 10, 99]:
		assert_true(Rules.for_site(site).is_empty())
	for site: int in HOMES:
		var job := Rules.for_site(site)
		assert_eq(job["id"], HOMES[site])
		assert_eq(job["stands"].size(), 4)
		var previous := {}
		var stations := {}
		for step: Dictionary in job["steps"]:
			var id := str(step["id"])
			assert_false(ids.has(id), id)
			assert_true(id.begins_with(str(job["id"]) + "_"))
			assert_between(int(step["at"]), 0, 3)
			stations[int(step["at"])] = true
			for need: String in step["needs"]:
				assert_true(previous.has(need), id)
			ids[id] = true
			previous[id] = true
		assert_eq(stations.size(), 4)
		var first := Rules.choices(job, {})
		assert_eq(first.size(), 1)
		assert_eq(int(first[0]["at"]), 0)
	assert_eq(ids.size(), 50)


func _walk(job: Dictionary, flags: Dictionary, depth: int, states: Dictionary) -> int:
	var saved := Rules.record(flags, job)
	var ids: Array = saved.get("steps", []).duplicate()
	ids.sort()
	var label := str(job["id"]) + " " + str(ids)
	states[label] = true
	assert_eq(ids.size(), depth, label)
	var before := flags.duplicate(true)
	var choices := Rules.choices(job, saved)
	assert_eq(flags, before, "a preview changed the save")
	if depth == job["steps"].size():
		assert_true(saved.get("done", false), label)
		assert_true(choices.is_empty(), label)
		var first: Dictionary = job["steps"][0]
		assert_false(Rules.take(flags, job, 0, str(first["id"])))
		assert_eq(flags, before, label)
		return 1
	assert_false(saved.get("done", false), label)
	assert_false(choices.is_empty(), label)
	var used := {}
	var routes := 0
	for step: Dictionary in choices:
		var at := int(step["at"])
		var shown := str(step["id"])
		assert_false(used.has(at), "two labels at the same flag: " + label)
		used[at] = true
		var copy := flags.duplicate(true)
		assert_false(Rules.take(copy, job, (at + 1) % 4, shown), shown)
		assert_false(Rules.take(copy, job, at, "old_prompt"), shown)
		assert_eq(copy, before)
		assert_true(Rules.take(copy, job, at, shown), label)
		assert_false(Rules.take(copy, job, at, shown), "double press: " + shown)
		var reloaded: Dictionary = JSON.parse_string(JSON.stringify(copy))
		assert_eq(reloaded["other"], "untouched")
		routes += _walk(job, reloaded, depth + 1, states)
	return routes


func test_all_routes_and_every_save_point_resume_through_to_the_last_press() -> void:
	var routes := 0
	var states := {}
	for site: int in HOMES:
		routes += _walk(Rules.for_site(site), {"other": "untouched"}, 0, states)
	assert_eq(routes, 25)
	assert_eq(states.size(), 72)


func test_travel_preserves_all_six_and_a_future_field_and_discards_stray_steps() -> void:
	var flags := {}
	var saved: Dictionary
	for site: int in HOMES:
		var job := Rules.for_site(site)
		var step := Rules.next_at(job, {}, 0)
		assert_true(Rules.take(flags, job, 0, step["id"]))
		saved = Rules.record(flags, job)
		saved["spots"] = [site, 1, 2, 3]
		saved["extra"] = "newer"
		saved["steps"].append("unknown")
		saved["steps"].append(job["steps"].back()["id"])
	var reloaded: Dictionary = JSON.parse_string(JSON.stringify(flags))
	for site: int in HOMES:
		var job := Rules.for_site(site)
		saved = Rules.record(reloaded, job)
		var next: Dictionary = Rules.choices(job, saved)[0]
		assert_true(Rules.take(reloaded, job, int(next["at"]), str(next["id"])))
		saved = Rules.record(reloaded, job)
		assert_eq(saved["steps"].size(), 2)
		assert_eq(saved["extra"], "newer")
		assert_eq(int(saved["spots"][0]), site)
		assert_false(saved["done"])
	assert_eq(reloaded[Rules.FLAG].size(), 6)


func test_no_work_at_home_or_on_another_planet_and_no_flags_on_a_visit() -> void:
	var original := GameState.flags.duplicate(true)
	var frame := Node3D.new()
	add_child(frame)
	var ctx := {"planet": "verdance", "hub": 0, "world": frame}
	assert_null(VerdanceFavours.hook(frame, ctx))
	ctx["hub"] = 2
	ctx["planet"] = "ochre"
	assert_null(VerdanceFavours.hook(frame, ctx))
	ctx["planet"] = "verdance"
	var host := VerdanceFavours.hook(frame, ctx) as VerdanceFavours
	assert_not_null(host)
	assert_eq(host.aside(), "")
	assert_false(host.surprise_on())
	assert_false(host._enabled(0, 0))
	frame.free()
	assert_eq(GameState.flags, original)


func test_stands_make_real_geometry_and_the_first_street_is_well_spaced() -> void:
	for site: int in HOMES:
		var job := Rules.for_site(site)
		var places: Array[Vector3] = []
		for k: int in 4:
			var p := Plot.candidate(site, k, 0)
			assert_almost_eq(p.length(), 22.0 if k == 0 else 75.0, 0.001)
			for other: Vector3 in places:
				assert_gt(p.distance_to(other), 36.0)
			places.append(p)
			for trial: int in Plot.TRIES:
				var q := Plot.candidate(site, k, trial)
				assert_true(q.is_finite() and q.length() >= 16.99 and q.length() <= 89.01)
			var kind := str(job["stands"][k])
			for complete: bool in [false, true]:
				var prop := Objects.build(kind, {"done": complete}) if k == 0 else Tables.build(kind)
				assert_true(prop is MeshInstance3D or not prop.find_children("*", "MeshInstance3D", true, false).is_empty(), kind)
				prop.free()


func test_all_words_including_map_and_reminder_in_all_six_languages() -> void:
	var keys := ["A note by the orange flag", "read the repair note", "read the thank-you note"]
	for site: int in HOMES:
		var job := Rules.for_site(site)
		for field: String in ["title", "text", "body"]:
			keys.append(job[field])
		for step: Dictionary in job["steps"]:
			keys.append(step["prompt"])
	assert_eq(keys.size(), 71)
	var bank: Dictionary = Economy.read_json(WORDS) if FileAccess.file_exists(WORDS) else {}
	for lang: String in LANGS:
		var po: Translation = load("res://locale/%s.po" % lang)
		for en: String in keys:
			var words := str(po.get_message(en))
			if words.is_empty():
				words = str((bank.get(en, {}) as Dictionary).get(lang, ""))
			assert_false(words.strip_edges().is_empty(), lang + " " + en)


func test_last_resort_spots_cannot_borrow_the_empty_can_alley() -> void:
	var found := false
	for game: Dictionary in YardGames.all():
		if game["id"] != "cans":
			continue
		found = true
		var lane := Plot.lane(game)
		for q: Vector3 in [Plot.candidate(1, 0, 160), Plot.candidate(1, 2, 184)]:
			assert_true(lane.has_point(Vector2(q.x, q.z)), str(q))
		var plot := Plot.new()
		plot.kept.append(lane)
		var placed: Array[Transform3D] = []
		assert_null(plot.try_at(Plot.candidate(1, 2, 184), placed, true))
	assert_true(found)


class AtTable extends VerdanceFavours:
	func _enabled(_k: int, _token: int) -> bool:
		return true


func test_an_old_callback_on_the_same_table_cannot_fit_the_new_lining() -> void:
	var host := AtTable.new()
	var job := Rules.for_site(2)
	host._job = job
	host._owner = {}
	for station: int in [0, 1, 0, 3]:
		var step := Rules.next_at(job, host._saved(), station)
		assert_true(Rules.take(host._owner, job, station, step["id"]))
	host._refresh()
	var old := host._press.bind(2, host._visit, host._shown(2))
	assert_eq(host._shown(2), "vf_piano_file")
	assert_true(Rules.take(host._owner, job, 2, host._shown(2)))
	host._refresh()
	assert_eq(host._shown(2), "vf_piano_fit")
	old.call()
	assert_eq(host._shown(2), "vf_piano_fit")
	assert_eq(host._saved()["steps"].size(), 5)
	host.free()


func test_hud_can_show_both_a_repair_and_its_reminder_after_a_rebind() -> void:
	var bindings := InputMap.action_get_events("interact")
	var previous := [Settings.last_input_pad, Settings.mouse_only, Settings.glyph_style]
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F8
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	InputMap.action_erase_events("interact")
	InputMap.action_add_event("interact", key)
	InputMap.action_add_event("interact", pad)
	Settings.glyph_style = PadGlyphs.Style.XBOX
	Settings.mouse_only = false
	var host := VerdanceFavours.new()
	host._job = Rules.for_site(2)
	host._owner = {}
	host._refresh()
	var hud := HUD.new()
	# The HUD is off tree. Adopt the control that _ready would normally add.
	hud.add_child(hud.now_playing)
	for gamepad: bool in [false, true]:
		Settings.last_input_pad = gamepad
		var glyph := Settings.glyph("interact")
		assert_ne(glyph, "E")
		assert_ne(glyph, "")
		host._owner = {}
		host._refresh()
		var step := Rules.next_at(host._job, {}, 0)
		assert_eq(hud._prompt_text(host._prompt(0)), glyph + "   " + tr(str(step["prompt"])))
		assert_true(Rules.take(host._owner, host._job, 0, str(step["id"])))
		host._refresh()
		assert_eq(hud._prompt_text(host._prompt(0)), glyph + "   " + tr("read the repair note"))
		host._saved()["done"] = true
		host._refresh()
		assert_eq(hud._prompt_text(host._prompt(0)), glyph + "   " + tr("read the thank-you note"))
	hud.free()
	host.free()
	InputMap.action_erase_events("interact")
	for event: InputEvent in bindings:
		InputMap.action_add_event("interact", event)
	Settings.last_input_pad = previous[0]
	Settings.mouse_only = previous[1]
	Settings.glyph_style = previous[2]


func test_one_invitation_is_still_available_after_focus_returns() -> void:
	var was_away := InputGuard.away
	var host := VerdanceFavours.new()
	InputGuard.away = true
	assert_false(host._near_note(12.0))
	InputGuard.away = false
	assert_true(host._near_note(12.0))
	assert_false(host._near_note(55.0))
	host._introduced = true
	assert_false(host._near_note(12.0))
	host.free()
	InputGuard.away = was_away


## The yard and floor are stand-ins. The layout, models, prompts, callbacks
## and story notices all use the live registration path.
class Walker extends Patch:
	func _ready() -> void:
		pass


class Street extends Plot:
	var blocked := false

	func try_at(q: Vector3, _placed: Array[Transform3D], _last_pass: bool) -> Variant:
		return null if blocked else Transform3D(Basis.IDENTITY, q)


class Visit extends VerdanceFavours:
	var patch: Patch
	var orbit: SliceOrbit
	var quiet := true
	var heard: Array[String] = []

	func _available() -> bool:
		return quiet

	func listen(line: String, kind: String) -> void:
		if kind == "story":
			heard.append(line)


func _visit(site: int, flags: Dictionary) -> Visit:
	var host := Visit.new()
	host.process_mode = Node.PROCESS_MODE_DISABLED
	host.position.y = 300.0
	host._owner = flags
	host._site = site
	host._job = Rules.for_site(site)
	host._world = host
	host.patch = Walker.new()
	host.add_child(host.patch)
	host._plot = Street.new()
	host._use = Interactables.new()
	host.add_child(host._use)
	add_child(host)
	EventBus.toast.connect(host.listen)
	return host


func _before_last(site: int) -> Visit:
	var host := _visit(site, {})
	var steps: Array = host._job["steps"]
	for i: int in steps.size() - 1:
		var step: Dictionary = steps[i]
		assert_true(Rules.take(host._owner, host._job, int(step["at"]), str(step["id"])))
	host._saved()["spots"] = [5, 9, 13, 17]
	for i: int in 8:
		host._assembling()
	assert_eq(host._anchors.size(), 4)
	host.add_to_group(VerdanceFavours.BUSY)
	return host


func _round_trip(flags: Dictionary) -> Dictionary:
	var slot := preload("res://autoload/GameState.gd").new()
	slot.new_game()
	slot.flags = flags
	var data: Dictionary = JSON.parse_string(JSON.stringify(slot.to_dict()))
	slot.from_dict(data)
	var loaded: Dictionary = slot.flags
	slot.free()
	return loaded


func _check_note(host: Visit) -> void:
	var note := host._anchors[0].global_position
	var snapshot := host._owner.duplicate(true)
	var thanks := tr(str(host._job["body"]))
	host.heard.clear()
	assert_eq(host.aside(), "")
	assert_false(host.is_in_group(VerdanceFavours.BUSY))
	for k: int in host._anchors.size():
		assert_false((host._anchors[k].get_node("Flag") as MeshInstance3D).visible)
		if k != 0:
			assert_false(host._use.try_use(host._anchors[k].global_position))
	host.quiet = false
	assert_eq(host._use.prompt(note), "")
	assert_false(host._use.try_use(note))
	host.quiet = true
	assert_eq(host._use.prompt(note), "E   " + tr("read the thank-you note"))
	assert_true(host._use.try_use(note))
	assert_true(host._use.try_use(note))
	assert_eq(host.heard, [thanks, thanks])
	assert_eq(host._owner, snapshot)
	assert_false(host.is_in_group(VerdanceFavours.BUSY))
	var old: Callable = host._links[0]["use"]
	host._clear()
	assert_eq(host._use.count(), 0)
	old.call()
	assert_eq(host.heard.size(), 2)


func test_all_six_finished_notes_answer_now_and_after_reloading() -> void:
	for site: int in HOMES:
		var host := _before_last(site)
		var last: Dictionary = host._job["steps"].back()
		var at := host._anchors[int(last["at"])].global_position
		var pending: Callable = host._links[0]["use"]
		assert_eq(host._use.prompt(at), "E   " + tr(str(last["prompt"])))
		assert_true(host._use.try_use(at))
		assert_true(host._saved()["done"])
		pending.call()
		assert_eq(host.heard, [tr(str(host._job["body"]))])
		var loaded := _round_trip(host._owner)
		_check_note(host)
		host.free()
		host = _visit(site, loaded)
		for i: int in 4:
			host._assembling()
		assert_eq(host._anchors.size(), 2 if site == 3 else 1)
		assert_true(host.heard.is_empty())
		_check_note(host)
		host.free()


func _top(anchor: Node3D) -> float:
	var model := anchor.get_node("Object")
	var part := model as MeshInstance3D
	if part == null:
		part = model.get_child(0) as MeshInstance3D
	return part.mesh.get_aabb().end.y


func test_the_blooms_lift_and_a_feather_catches_only_on_the_last_press() -> void:
	for site: int in [3, 6]:
		var host := _before_last(site)
		var anchor := host._anchors[3 if site == 3 else 0]
		var before := _top(anchor)
		var spot := anchor.global_position
		assert_true(host._use.try_use(spot))
		var after := _top(anchor)
		assert_gt(after - before, 0.10 if site == 3 else 0.25)
		var loaded := _round_trip(host._owner)
		host.free()
		host = _visit(site, loaded)
		for i: int in 4:
			host._assembling()
		anchor = host._anchors[1 if site == 3 else 0]
		assert_true(anchor.global_position.is_equal_approx(spot))
		assert_almost_eq(_top(anchor), after, 0.001)
		host.free()


func test_no_space_for_the_window_box_still_leaves_the_note_at_tank_hill() -> void:
	var flags := {Rules.FLAG: {"vf_tap": {"done": true, "spots": [5, 9, 13, 17]}}}
	var host := _visit(3, flags)
	host._assembling()
	host._assembling()
	(host._plot as Street).blocked = true
	for i: int in Plot.TRIES + 3:
		host._assembling()
	assert_eq(host._anchors.size(), 1)
	assert_eq(host._trial, Plot.TRIES)
	assert_eq(host._saved()["spots"], [5, 9, 13, 17])
	_check_note(host)
	host.free()


func test_the_kite_tree_wears_leaves_and_not_bare_cards() -> void:
	var tree: Node3D = autofree(preload("res://planet/planets/verdance/favours/keepsakes.gd").build("tree", {}))
	var leaves := 0
	for mi: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh as ArrayMesh
		for i: int in (mesh.get_surface_count() if mesh else 0):
			if mesh.surface_get_name(i) == "hedge_leaf":
				leaves += 1
				assert_eq(mi.get_active_material(i), FloraKit.material())
	assert_gt(leaves, 0, "the tree has crowns")


## Third MacBook, 26 Dec: steps pressed every two seconds left their directions waiting on the message
## line, and one from Bus Depot came three minutes later at Tank Hill.
func test_quick_presses_leave_one_direction_waiting_and_none_after_leaving() -> void:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	EventBus.toast.connect(bar.queue_toast)
	var before := Subtitles.current
	Subtitles.current = bar
	for leave: bool in [true, false]:
		bar.clear()
		bar.queue_toast("Somebody else is on the bar.", "story")  # so each direction has to wait
		var host := _visit(5, {})
		var steps: Array = host._job["steps"]
		var stop := steps.size() - (2 if leave else 0)
		for i: int in stop:
			var step: Dictionary = steps[i]
			for n: int in 8:
				host._assembling()
			host._press(int(step["at"]), host._visit, host._shown(int(step["at"])))
			assert_eq(_waiting(bar).size(), 1, "one line waits after step %d" % i)
		if leave:
			host._clear()
			assert_eq(_waiting(bar), [], "nothing about this base waits once Lumi has left it")
		else:
			host._clear()
			assert_eq(_waiting(bar), [tr(str(host._job["body"]))], "the note at the end still comes")
		host.free()
	Subtitles.current = before
	EventBus.toast.disconnect(bar.queue_toast)


func _waiting(bar: Subtitles) -> Array:
	return bar._queue.map(func(q: Dictionary) -> String: return q["text"])
