extends GutTest
## The curiosity itself stays local. An earned disc can wait for the first CD
## or for a missing audio file, then joins the collection exactly once.

class Yard extends Node:
	var patch: Node3D


var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _files: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	_files = Tunes.file_override
	GameState.flags = {"songs": {"found": [], "first_cd": false}}
	GameState.stats = {}
	GameState.world = {}
	Tunes.file_override = {"harbor_lights": true, "pocket_orbit": true}


func after_each() -> void:
	var d := Tunes.director()
	if d:
		d.set_radio("")
		d.moment = ""
		d._moment_id = ""
		d._first_waiting = ""
		d._fade_all(0.05)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	Tunes.file_override = _files


func _eggs() -> EasterEggs:
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	eggs.set_process(false)
	for d: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
		d["reward"] = {}
		eggs.defs[str(d["id"])] = d
	return eggs


func _prop(eggs: EasterEggs, id: String, kind: String) -> Dictionary:
	var n := Node3D.new()
	eggs.add_child(n)
	var e := {"id": id, "def": eggs.defs[id], "node": n, "kind": kind, "part": 0, "final": kind == "cat_shell"}
	eggs.placed.append(e)
	return e


func test_work_wakes_the_jukebox_but_only_a_thump_earns_the_disc() -> void:
	var eggs := _eggs()
	var box := _prop(eggs, "jukebox", "jukebox")
	eggs._jukebox_node = box["node"]
	eggs._on_scooped("metal", Vector3.ZERO)
	assert_true(EasterEggs.is_found("jukebox"))
	eggs._t += 21.0
	eggs._on_scooped("metal", Vector3.ZERO)
	assert_false(Tunes.secret_earned("harbor_lights"))
	eggs._use(box)
	assert_true(Tunes.secret_earned("harbor_lights"))
	assert_false(eggs._jukebox_on, "no music before the first CD")
	assert_false(Tunes.is_found("harbor_lights"), "the curiosity can be solved early")
	assert_eq(Tunes.st()["found"], [])
	assert_string_contains(Tunes.secret_hint("harbor_lights"), "Dune Caravan")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	Tunes.adopt_old_save()
	assert_false(Tunes.first_cd_found())
	assert_true(Tunes.find_first_cd())
	assert_eq(Tunes.st()["found"], ["dune_caravan", "morning_shift", "harbor_lights"], "first play stays with the first CD")
	assert_has(Tunes.shuffle_pool(), "harbor_lights")
	assert_eq(Tunes.secret_hint("harbor_lights"), "")
	Tunes.adopt_old_save()
	assert_eq(int(GameState.stats["cds_found"]), 2)


func test_biscuit_needs_three_distinct_posters_and_one_pet() -> void:
	var eggs := _eggs()
	var cat := _prop(eggs, "lost_cat", "cat_shell")
	GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
	GameState.flags["egg_lost_cat_parts"] = [0.0, 0.0, 1.0]
	assert_string_contains(Tunes.secret_hint("pocket_orbit"), "2/3")
	eggs._use(cat)
	assert_false(Tunes.secret_earned("pocket_orbit"))
	EggCollect.add("lost_cat", 2)
	assert_false(Tunes.is_found("pocket_orbit"))
	eggs._use(cat)
	eggs._use(cat)
	assert_true(EasterEggs.is_found("lost_cat"))
	assert_eq(int(GameState.stats["eggs_found"]), 1)
	assert_eq(int(GameState.stats["cds_found"]), 1)
	assert_eq(Tunes.st()["found"], ["sunbaked", "pocket_orbit"])


func test_legacy_and_shared_discoveries_wait_for_files_without_finishing_local_quests() -> void:
	GameState.flags = {"egg_lost_cat": true, "songs": {"found": ["sunbaked"], "secrets": ["jukebox_encore"]}}
	Tunes.file_override["harbor_lights"] = false
	Tunes.adopt_old_save()
	assert_true(Tunes.is_found("pocket_orbit"), "Biscuit found in an older save")
	assert_false(Tunes.is_found("harbor_lights"))
	assert_false(Tunes.grant("harbor_lights", true))
	Tunes.file_override["harbor_lights"] = true
	Tunes.adopt_old_save()
	Tunes.adopt_old_save()
	assert_true(Tunes.is_found("harbor_lights"))
	assert_eq(int(GameState.stats["cds_found"]), 2)
	assert_false(EasterEggs.is_found("jukebox"))
	Tunes.file_override["harbor_lights"] = false
	assert_false(Tunes.can_play("harbor_lights"))
	assert_does_not_have(Tunes.shuffle_pool(), "harbor_lights")


func test_secrets_never_leak_into_rubble_treasures_teasers_or_unowned_shuffle() -> void:
	GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	for id: String in ["harbor_lights", "pocket_orbit"]:
		assert_false(Tunes.secret_source(id).is_empty())
		assert_does_not_have(CdFinds.candidates("verdance", 0), id)
		assert_eq(Treasures.cd_site("verdance", id), -1)
		assert_does_not_have(Tunes.scratch_candidates("ochre"), id)
		assert_false(Tunes.hold(id))
		assert_false(CdFinds.take(id))
		assert_false(Tunes.grant(id, true))
		assert_false(Radio.play(id))
		assert_does_not_have(Tunes.shuffle_pool(), id)
	for i: int in 20:
		assert_has(Tunes.found(), Tunes.pick_any([], rng))
		assert_has(Tunes.found(), Tunes.pick_next("verdance", "explore", 0.0, [], rng))


func test_deck_reach_saved_selection_and_glim_music() -> void:
	var d := Tunes.director()
	assert_not_null(d)
	if not d:
		return
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	var deck := Radio.new()
	deck.world = yard
	yard.add_child(deck)
	deck._anchor = Node3D.new()
	yard.add_child(deck._anchor)
	deck._anchor.position = Vector3(0, 0, 10)
	yard.patch.position = deck._anchor.position
	var old_source: Node3D = d.radio_source
	var old_listener: Node3D = d.listener
	d.radio_source = deck
	d.listener = yard.patch
	GameState.flags["songs"] = {"found": ["sunbaked", "harbor_lights"], "first_cd": false}
	assert_false(Radio.play("sunbaked"))
	Tunes.st()["first_cd"] = true
	assert_true(Tunes.can_play_anywhere("sunbaked"))
	assert_false(Tunes.can_play("harbor_lights"), "the deck must be built")
	YardBuilds.mark_built("radio")
	assert_true(Tunes.can_play("harbor_lights"))
	assert_true(Tunes.can_play(Tunes.SHUFFLE))
	assert_false(Tunes.can_play_anywhere("harbor_lights"))
	assert_false(Radio.play("pocket_orbit"), "the player does not own this disc")
	yard.patch.position = Vector3(10, 0, 10)
	assert_false(Tunes.can_play("harbor_lights"))
	assert_false(Radio.play(Tunes.SHUFFLE))
	Radio.st()["song"] = "harbor_lights"
	deck._restore_selection()
	assert_eq(Tunes.radio_mode(), "harbor_lights", "the deck resumes its saved selection")
	assert_eq(int(GameState.stats.get("radio_plays", 0)), 0)
	Glim.st()["found"] = true
	assert_false(Tunes.can_play_anywhere("harbor_lights"), "repair alone does not add Music")
	Glim.st()["tiers"]["music"] = 1
	assert_true(Tunes.can_play_anywhere("harbor_lights"))
	assert_true(Radio.play("harbor_lights"))
	assert_false(Radio.play("pocket_orbit"))
	assert_eq(Radio.playing(), "harbor_lights", "a rejected pick cannot change the song")
	deck.free()
	assert_null(d.radio_source, "a later library lookup must not cast the departed yard's freed deck")
	assert_null(d.listener)
	d.radio_source = old_source
	d.listener = old_listener


func test_director_releases_a_departed_listener_without_a_radio() -> void:
	var d := Tunes.director()
	if not d:
		return
	var previous: Node3D = d.listener
	var walker := Node3D.new()
	d.listener = walker
	assert_same(d.listener, walker)
	walker.free()
	assert_null(d.listener)
	d.listener = previous
