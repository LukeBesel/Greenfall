extends GutTest
## [C300] Final archive gaps after the ending, in the one-planet release, offline.
## State: DevHooks close-planets (every planet after Verdance shut, as test_bloom_closed_release.gd),
## a fresh Verdance save with the ending behind it (verdance_ending_seen, credits_seen, the end card
## closed: what HomewardDirector "seen" writes, so a replayed/skipped ending lands here too), no Steam
## singleton (headless container, no network). Question: of everything the archive LISTS now, what can
## the player still physically reach on Verdance? Reuses tools/claude2/c296/archive_map.gd.
## Evidence class: forced state over production listing/reachability helpers. Not a playthrough.

const MAP := preload("res://tools/claude2/c296/archive_map.gd")

var _flags: Dictionary
var _had_close: bool


func before_each() -> void:
	_flags = GameState.flags
	_had_close = DevHooks.args.has("close-planets")
	DevHooks.args["close-planets"] = true
	GameState.flags = {VerdanceEnding.FLAG: true, "credits_seen": true, "bloom_finale_seen": true,
		ToBeContinued.seen_flag(): true}


func after_each() -> void:
	if not _had_close:
		DevHooks.args.erase("close-planets")
	GameState.flags = _flags


## Codex pages listed after the ending with no writer reachable on Verdance.
func codex_gaps() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Codex.shown():
		var key := str(e["key"])
		var src := MAP.codex_writer_kind(key)
		if src == "":
			out.append(key)
		elif key.begins_with("landmarks:") and not "verdance" in MAP.globe_landmark_planets(key.get_slice(":", 1)):
			out.append(key)
	return out


## CDs listed that only lie on a closed planet (start, first, bonus, secret and Verdance CDs are reachable).
func cd_gaps() -> Array[String]:
	var out: Array[String] = []
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	for id: String in Tunes.listed():
		if Tunes.is_start(id) or Tunes.is_secret(id) or id == Tunes.first_cd_id() or id == bonus or Tunes.is_found(id):
			continue
		if Tunes.where_found(id) != "verdance":
			out.append(id)
	return out


## Museum exhibits listed whose ref comes only from a closed planet.
func museum_gaps() -> Array[String]:
	var out: Array[String] = []
	for x: Dictionary in Museum.exhibits():
		var p := str(x.get("planet", ""))
		if p != "" and p != "verdance" and p != "all":  # "all" = an aggregate shelf (eggs, trinkets)
			out.append(str(x["id"]))
	return out


func test_c300_one_planet_release_after_the_ending_is_offline_and_closed() -> void:
	assert_true(OnePlanet.on(), "close-planets: the one-planet release")
	assert_true(VerdanceEnding.seen(), "the ending is behind us")
	assert_false(Engine.has_singleton("Steam"), "offline: no Steam singleton in this container")
	var got: Array = Achievements.check_all()
	assert_true(got is Array, "achievements evaluate offline without error")


func test_c300_codex_lists_only_reachable_pages_after_the_ending() -> void:
	var gaps := codex_gaps()
	gut.p("[c300] codex listed %d, unreachable on Verdance %d: %s" % [Codex.shown().size(), gaps.size(), gaps])
	for k: String in gaps:
		assert_false(k.begins_with("frontiers:"), "frontier pages are hidden in the one-planet release (%s)" % k)
	if _fixed():
		assert_eq(gaps, [] as Array[String], "FIXED every page the Codex lists after the ending can still be filled on Verdance")
		assert_eq(Codex.total("landmarks"), Codex.shown().filter(func(e: Dictionary) -> bool: return str(e["key"]).begins_with("landmarks:")).size())
		GameState.flags["codex"] = ["landmarks:ocean_buoy", "landmarks:utility_box_01"]
		assert_eq(Codex.count("landmarks"), 0, "FIXED an owned closed-planet wreck page does not count while unlisted")
	else:
		# 4 wrecks no globe rolls (C296) + 8 only the closed planets' junk sets roll.
		var want: Array[String] = []
		for id: String in ["old_drill_press", "old_military_compressor", "tree_stump_01", "barrel_03", "ocean_buoy", "wooden_crate_02",
				"dead_quiver_trunk", "namaqualand_rocks_01", "small_lpg_tank", "portable_generator", "utility_box_01", "concrete_road_barrier_02"]:
			want.append("landmarks:" + id)
		want.sort()
		gaps.sort()
		assert_eq(gaps, want, "COUNTEREXAMPLE 12 listed landmark pages cannot be filled in the one-planet release")


func test_c300_cds_listed_after_the_ending_lie_on_verdance() -> void:
	var gaps := cd_gaps()
	gut.p("[c300] CDs listed %d, on closed planets %d: %s" % [Tunes.listed().size(), gaps.size(), gaps])
	assert_eq(gaps, [] as Array[String], "no listed CD lies on a closed planet")
	assert_eq(Tunes.cds_left("verdance").filter(func(id: String) -> bool: return Tunes.cd_hidden(id)), [],
		"no Verdance CD is hidden")


func test_c300_museum_and_treasures_after_the_ending() -> void:
	var gaps := museum_gaps()
	gut.p("[c300] museum exhibits %d, from closed planets %d: %s" % [Museum.exhibits().size(), gaps.size(), gaps])
	assert_eq(gaps, [] as Array[String], "no exhibit listed from a closed planet")
	var ts: Array = Treasures.list("verdance")
	gut.p("[c300] Verdance treasures %d; treasure planets %s" % [ts.size(), Treasures.planets()])
	assert_gt(ts.size(), 0, "Verdance keeps its treasures after the ending")
	var shown_eggs := Codex.egg_defs().filter(func(e: Dictionary) -> bool: return not Codex.egg_hidden(e))
	gut.p("[c300] curiosities %d, listed %d, Museum shelf needs %d; trinkets %d" % [Codex.egg_defs().size(), shown_eggs.size(), Codex.curiosities_total(), Collection.total()])
	assert_eq(Codex.curiosities_total(), shown_eggs.size(), "the curiosities shelf counts only listed curiosities")


func _fixed() -> bool:
	for m: Dictionary in (Codex as Script).get_script_method_list():
		if str(m["name"]) == "retired":
			return true
	return false
