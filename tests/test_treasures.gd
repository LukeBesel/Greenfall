extends GutTest
## [treasures] Hidden treasures and CDs (story/treasures.gd, data/treasures.json): the data is
## whole, keeping is once only, a full set opens its letter, every Verdance CD with a file lies at
## a base and rubble drops leave those CDs alone, and every model and shelf card builds.

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = {}


func test_data_is_whole() -> void:
	assert_true("verdance" in Treasures.planets())
	var ids: Array = []
	var sites: Array = []
	for d: Dictionary in Treasures.list("verdance"):
		for k: String in ["id", "site", "kind", "reveal", "name", "note", "hint"]:
			assert_true(d.has(k), "%s has %s" % [d.get("id", "?"), k])
		assert_false(str(d["id"]) in ids, "ids are unique")
		ids.append(str(d["id"]))
		assert_true(str(d["reveal"]) in ["open", "clean"], "reveal of %s" % d["id"])
		assert_true(HubPlan.is_main("verdance", int(d["site"])), "%s lies at a base on the main path" % d["id"])
		assert_false(int(d["site"]) in sites, "one treasure per base")
		sites.append(int(d["site"]))
		assert_true(str(d["note"]).length() < 120, "%s's note stays short" % d["id"])
	assert_eq(ids.size(), 6)
	var s: Dictionary = Treasures.planet_cfg("verdance").get("set", {})
	assert_true(str(s.get("body", "")) != "" and str(s.get("title", "")) != "")


func test_every_world_has_one_persons_set() -> void:
	var all_ids: Array = []
	for pid: String in Treasures.planets():
		var pc: Dictionary = Treasures.planet_cfg(pid)
		assert_ne(str(pc.get("owner", "")), "", "%s has an owner" % pid)
		var s: Dictionary = pc.get("set", {})
		assert_true(str(s.get("title", "")) != "" and str(s.get("body", "")) != "" and str(s.get("done", "")) != "", "%s has its letter" % pid)
		assert_gt(Treasures.total_on(pid), 0)
		for d: Dictionary in Treasures.list(pid):
			assert_false(str(d["id"]) in all_ids, "%s is used once in the whole game" % d["id"])
			all_ids.append(str(d["id"]))
			assert_eq(Treasures.planet_of(str(d["id"])), pid)
			var n: Node3D = TreasureProps.build(str(d["kind"]))
			assert_gt(n.find_children("*", "MeshInstance3D", true, false).size(), 2, "%s has a model of its own" % d["kind"])
			n.free()
			for k: String in ["note", "hint", "name"]:
				assert_false(str(d[k]).contains(" - ") or str(d[k]).contains("—"), "%s %s: no dashes as punctuation" % [d["id"], k])
				assert_false(str(d[k]).to_lower().contains("junk"), "%s %s: trash, never junk" % [d["id"], k])
		assert_false(str(s.get("body", "")).contains("—"), "%s letter: no dashes" % pid)
	for pid2: String in ["ochre", "tidewell", "rime", "anvil"]:
		assert_true(pid2 in Treasures.planets(), "%s has treasures" % pid2)


func test_shelf_lists_every_world_with_a_find() -> void:
	assert_eq(TreasureShelf.shelf_planets("verdance"), ["verdance"] as Array[String])
	Treasures.keep("lunch_tin")
	assert_eq(TreasureShelf.shelf_planets("verdance"), ["verdance", "ochre"] as Array[String])
	assert_ne(TreasureShelf.base_label("ochre", 1), "", "a world without named bases still says where")


func test_keep_once_and_set_letter() -> void:
	assert_eq(Treasures.found_on("verdance"), 0)
	assert_eq(Treasures.set_doc("verdance"), {}, "no letter before the set is done")
	assert_true(Treasures.keep("tin_rocket"))
	assert_false(Treasures.keep("tin_rocket"), "kept once")
	assert_false(Treasures.keep("no_such_thing"))
	assert_eq(Treasures.found_on("verdance"), 1)
	assert_eq(int(GameState.stats.get("treasures_found", 0)), 1)
	for d: Dictionary in Treasures.list("verdance"):
		Treasures.keep(str(d["id"]))
	assert_true(Treasures.set_done("verdance"))
	var doc: Dictionary = Treasures.set_doc("verdance")
	assert_eq(str(doc.get("kind", "")), "letter")
	assert_true(str(doc.get("body", "")).contains("Nell"))


func test_found_list_survives_a_save_round_trip() -> void:
	Treasures.keep("seed_tin")
	var back: Variant = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.flags = back
	assert_true(Treasures.is_found("seed_tin"))
	assert_false(Treasures.is_found("tin_rocket"))


func test_what_others_left_survives_a_save_and_counts_in_the_museum() -> void:
	for pid: String in Treasures.planets():
		for d: Dictionary in Treasures.others(pid):
			assert_true(Treasures.keep(str(d["id"])), str(d["id"]))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	for pid: String in Treasures.planets():
		var tally: Vector2i = Treasures.others_tally(pid)
		assert_eq(tally.x, tally.y, "%s: all kept" % pid)
		assert_false(Treasures.set_done(pid), "%s: the letter waits for its own set" % pid)
		if tally.y > 0:
			assert_eq(Museum.progress(Museum.exhibit("things_" + pid)), tally)


func test_the_first_verdance_cds_with_a_file_are_hidden_at_bases() -> void:
	# One per base in cd_sites; any more songs with a file stay rubble finds (next test).
	var first: String = str(Tunes.cfg().get("first_cd", {}).get("song", ""))
	var room: int = (Treasures.planet_cfg("verdance").get("cd_sites", []) as Array).size()
	var hidden: Array = []
	for d: Dictionary in Treasures.cds("verdance"):
		hidden.append(str(d["cd"]))
		assert_true(HubPlan.is_main("verdance", int(d["site"])) or int(d["site"]) < 10, "%s at a base" % d["cd"])
		assert_eq(str(d["id"]), "cd:" + str(d["cd"]))
		assert_true(Tunes.has_file(str(d["cd"])))
	assert_false(first in hidden, "the first CD stays by the start pad")
	var others: int = 0
	for sid: String in Tunes.cds_left("verdance"):
		if sid != first and sid != str(Tunes.cfg().get("first_cd", {}).get("bonus_track", "")) and not sid in hidden:
			others += 1
	assert_true(others == 0 or hidden.size() == room, "a base waits empty while %d CDs lie in the rubble" % others)
	assert_gt(hidden.size(), 0)


func test_rubble_drops_skip_hidden_cds() -> void:
	var cand: Array[String] = CdFinds.candidates("verdance", 0)
	for sid: String in Tunes.cds_left("verdance"):
		assert_eq(sid in cand, not Treasures.cd_hidden("verdance", sid), "%s: in the rubble only when not hidden at a base" % sid)


func test_one_cd_per_base_and_the_rubble_gives_the_rest() -> void:
	# Every song with a file: most CDs stay rubble finds, a base hides one at most, and the rubble
	# and the bases between them hold every CD of a world once.
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = true
	for pid: String in Treasures.planets():
		var hidden: Array[String] = []
		var sites: Array = []
		for d: Dictionary in Treasures.cds(pid):
			hidden.append(str(d["cd"]))
			assert_false(int(d["site"]) in sites, "%s: one CD per base (%s)" % [pid, d["cd"]])
			sites.append(int(d["site"]))
		assert_lte(hidden.size(), (Treasures.planet_cfg(pid).get("cd_sites", []) as Array).size())
		var left: Array[String] = Tunes.cds_left(pid)
		assert_gt(left.size(), hidden.size(), "%s keeps rubble CDs" % pid)
		for sid: String in CdFinds.candidates(pid, 0):
			assert_false(sid in hidden, "%s: %s waits at its base" % [pid, sid])
		for sid: String in left:
			if not sid in hidden:
				Tunes.grant(sid, true)
		assert_eq(CdFinds.candidates(pid, 0), [] as Array[String], "%s: the rubble never gives a CD that waits at a base" % pid)
		left = Tunes.cds_left(pid)
		left.sort()
		hidden.sort()
		assert_eq(left, hidden, "%s: what the rubble leaves is exactly what the bases hide" % pid)


func test_the_shelf_names_a_base_by_the_town_lumi_saw() -> void:
	assert_eq(TreasureShelf.base_label("verdance", 0, "tin_rocket"), HubPlan.hub_name("verdance", 0), "Verdance's bases have names")
	# [planet-ochre] Ochre's bases have their own names now (data/planets.json), so the shelf uses them too.
	assert_eq(TreasureShelf.base_label("ochre", 0, "lunch_tin"), HubPlan.hub_name("ochre", 0), "Ochre's bases have names")
	GameState.flags["treasure_spots"] = {"lunch_tin": {"hub": 0, "hex": 3, "pos": [0, 1, 0], "yaw": 0.0, "place": "Rustmouth"}}
	assert_eq(Treasures.place("lunch_tin"), "Rustmouth")
	assert_eq(TreasureShelf.base_label("ochre", 0, "lunch_tin"), HubPlan.hub_name("ochre", 0), "a named base keeps its name")
	assert_eq(TreasureShelf.base_label("verdance", 99), "%s, base 100" % Tunes.planet_name("verdance"), "an unnamed base: the world and base number")


func test_a_cd_is_kept_through_the_song_list() -> void:
	var cds: Array[Dictionary] = Treasures.cds("verdance")
	if cds.is_empty():
		pass_test("no CD files")
		return
	var id: String = str(cds[0]["id"])
	assert_false(Treasures.is_kept(id))
	Tunes.grant(str(cds[0]["cd"]), true)
	assert_true(Treasures.is_kept(id))


func test_a_hidden_cd_found_first_opens_the_radio() -> void:
	var cds: Array[Dictionary] = Treasures.cds("verdance")
	if cds.is_empty() or Tunes.first_cd_id() == "":
		pass_test("no CD files")
		return
	assert_false(Tunes.first_cd_found())
	assert_false(Tunes.radio_open(), "a new game: the radio is closed")
	Tunes.grant(str(cds[0]["cd"]), true)
	assert_true(Tunes.radio_open(), "a CD found at a base before the first one: its line names the radio key, so the radio opens")


func test_models_and_cards_build() -> void:
	for d: Dictionary in Treasures.list("verdance"):
		var n: Node3D = TreasureProps.build(str(d["kind"]))
		assert_gt(n.find_children("*", "MeshInstance3D", true, false).size(), 2, "%s has a model" % d["kind"])
		n.free()
	var body := HBoxContainer.new()
	add_child_autofree(body)
	var panel := Node.new()
	add_child_autofree(panel)
	Treasures.keep("tin_rocket")
	TreasureShelf.selected = ""
	TreasureShelf.build(panel, body, func(_b: Control) -> void: pass, func() -> void: pass)
	assert_eq(body.get_child_count(), 2, "shelf and detail")
	assert_eq(TreasureShelf.selected, "tin_rocket", "opens on the newest find")


## A card step may wait for a keepsake or a CD, so on planets 2 to 5 each lies close to its pad, and a
## step never asks for more than the planet hides (only songs that have a file are hidden).
func test_every_find_a_step_can_wait_for_exists_and_lies_near_its_pad() -> void:
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		var finds: Dictionary = {"treasures_found": Treasures.list(pid), "cds_found": Treasures.cds(pid)}
		for key: String in finds:
			assert_gt((finds[key] as Array).size(), 0, "%s hides something for %s" % [pid, key])
			for d: Dictionary in finds[key]:
				assert_between(float(d.get("max_m", 0.0)), 40.0, 120.0, "%s: %s lies near its pad" % [pid, d["id"]])
		var path := "res://data/planets/%s/route.json" % pid
		if FileAccess.file_exists(path):
			_check_find_steps(pid, JSON.parse_string(FileAccess.get_file_as_string(path)), finds)


func _check_find_steps(pid: String, node: Variant, finds: Dictionary) -> void:
	if node is Array:
		for v: Variant in node as Array:
			_check_find_steps(pid, v, finds)
	elif node is Dictionary:
		var step := node as Dictionary
		if finds.has(step.get("key", "")):
			assert_lte(int(step.get("target", 0)), (finds[step["key"]] as Array).size(), "%s: %s can be done" % [pid, step.get("id", "")])
		for v: Variant in step.values():
			_check_find_steps(pid, v, finds)
