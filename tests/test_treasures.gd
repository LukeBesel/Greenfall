extends GutTest
## [treasures] Hidden treasures and CDs (story/treasures.gd, data/treasures.json): the data is
## whole, keeping is once only, a full set opens its letter, every Verdance CD with a file lies at
## a base and rubble drops leave those CDs alone, and every model and shelf card builds.

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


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


func test_every_verdance_cd_with_a_file_is_hidden_at_a_base() -> void:
	var first: String = str(Tunes.cfg().get("first_cd", {}).get("song", ""))
	var hidden: Array = []
	for d: Dictionary in Treasures.cds("verdance"):
		hidden.append(str(d["cd"]))
		assert_true(HubPlan.is_main("verdance", int(d["site"])) or int(d["site"]) < 10, "%s at a base" % d["cd"])
		assert_eq(str(d["id"]), "cd:" + str(d["cd"]))
		assert_true(Tunes.has_file(str(d["cd"])))
	assert_false(first in hidden, "the first CD stays by the start pad")
	for sid: String in Tunes.cds_left("verdance"):
		if sid != first:
			assert_true(sid in hidden, "%s is hidden somewhere" % sid)
	assert_gt(hidden.size(), 0)


func test_rubble_drops_skip_hidden_cds() -> void:
	var cand: Array[String] = CdFinds.candidates("verdance", 0)
	for sid: String in Tunes.cds_left("verdance"):
		assert_eq(sid in cand, not Treasures.cd_hidden("verdance", sid), "%s: in the rubble only when not hidden at a base" % sid)


func test_a_cd_is_kept_through_the_song_list() -> void:
	var cds: Array[Dictionary] = Treasures.cds("verdance")
	if cds.is_empty():
		pass_test("no CD files")
		return
	var id: String = str(cds[0]["id"])
	assert_false(Treasures.is_kept(id))
	Tunes.grant(str(cds[0]["cd"]), true)
	assert_true(Treasures.is_kept(id))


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
