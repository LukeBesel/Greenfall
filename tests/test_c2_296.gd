extends GutTest
## [C296-C300] Claude 2 archive continuity. C296: every clue maps to a physical collectible and the
## archive key its pickup writes (tools/claude2/c296/archive_map.gd). Production helpers only, no
## world boot. Asserts marked COUNTEREXAMPLE pin base behaviour of a reported gap (flip with its fix).

const MAP := preload("res://tools/claude2/c296/archive_map.gd")
const FR := preload("res://systems/field_relics.gd")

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
	Tunes.file_override = {}


func _gaps(rs: Array[Dictionary]) -> Array[Dictionary]:
	return rs.filter(func(r: Dictionary) -> bool: return not r.ok)


func test_c296_print_map() -> void:
	var rs: Array[Dictionary] = MAP.rows()
	gut.p("[c296] rows %d gaps %d\n%s" % [rs.size(), _gaps(rs).size(), MAP.as_text(rs)])
	assert_gt(rs.size(), 100)


func test_c296_treasure_hints_name_their_base_and_keep_writes_the_key() -> void:
	var rs: Array[Dictionary] = MAP.treasure_rows()
	assert_eq(rs.size(), 18)
	for r: Dictionary in rs:
		assert_true(r.ok, "%s: %s" % [r.id, r.why])
		assert_true(Treasures.keep(r.id), "%s keep writes flags.treasures" % r.id)
		assert_false(Treasures.keep(r.id), "%s second keep is refused" % r.id)
		assert_eq(Museum.progress(Museum.exhibit(r.id)), Vector2i(1, 1), "%s fills its plinth" % r.id)
	for pid: String in Treasures.planets():
		assert_true(Treasures.set_done(pid), "%s set letter reachable" % pid)


func test_c296_every_cd_with_a_file_has_one_physical_source_on_its_named_planet() -> void:
	var rs: Array[Dictionary] = MAP.cd_rows()
	assert_eq(rs.size(), 18, "18 song files on base")
	var hidden := 0
	for r: Dictionary in rs:
		assert_true(r.ok, "%s: %s" % [r.id, r.why])
		assert_ne(str(r.source), "", r.id)
		if str(r.source).begins_with("story/treasures.gd"):
			hidden += 1
			assert_lt(int(r.site), SphereWork.hub_count(str(r.planet)), "%s site exists" % r.id)
			assert_true(HubPlan.entry(str(r.planet), int(r.site)).size() > 0, "%s site has a plan" % r.id)
	assert_eq(hidden, 12, "CDs hidden at bases (bonus track counted as bonus)")


func test_c296_cd_pickups_write_songs_found_through_production_paths() -> void:
	assert_true(Tunes.find_first_cd(), "first CD")
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	assert_true(Tunes.is_found(bonus), "bonus track owned with the first CD")
	# COUNTEREXAMPLE (low): the bonus track is also one of Verdance's hidden base CDs, so that base's
	# CD slot (and any USB clue for it) can never show: Treasures.cds keeps it in the list.
	assert_true(Treasures.cd_hidden("verdance", bonus), "COUNTEREXAMPLE bonus track holds a base CD slot")
	GameState.stats["hexes_cleaned"] = 100.0
	for r: Dictionary in MAP.cd_rows():
		var id := str(r.id)
		if Tunes.is_found(id) or Tunes.is_secret(id):
			continue
		if str(r.source).begins_with("planet/cd_finds.gd"):
			var got := ""
			for i: int in 40:
				got = CdFinds.roll(str(r.planet), 1, 0.0 if i == 39 else 0.99, 0.0)
				if got != "":
					break
			assert_ne(got, "", "%s drops from rubble on %s (pity)" % [id, r.planet])
			assert_true(CdFinds.take(got), "%s take grants" % got)
		else:
			assert_true(Tunes.grant(id, true), "%s treasure pickup grant" % id)
		assert_true(id in (Tunes.st()["found"] as Array) or Tunes.is_found(id), "%s archived" % id)
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_eq(Tunes.cds_left(pid), [] as Array[String], "%s has no CD left" % pid)


func test_c296_secret_cd_hints_reach_their_egg_flags() -> void:
	Tunes.find_first_cd()
	var secrets: Array[String] = []
	for s: Dictionary in Tunes.songs():
		if s.has("secret") and Tunes.has_file(str(s["id"])):
			secrets.append(str(s["id"]))
	assert_eq(secrets.size(), 2)
	for id: String in secrets:
		assert_ne(Tunes.secret_hint(id), "", "%s has a clue" % id)
		assert_false(Tunes.grant(id, true), "%s not before its flag" % id)
		GameState.flags[str(Tunes.song(id)["secret"])] = true
		Tunes.collect_secret_cds(true)
		assert_true(Tunes.is_found(id), "%s archived once earned" % id)
		assert_eq(Tunes.secret_hint(id), "", "%s clue retires" % id)
	# The clue names "Old Town": Verdance's hub plan calls the egg starter base "Landing Yard".
	var names: Array[String] = []
	for e: Dictionary in HubPlan.entries("verdance"):
		names.append(str(e["name"]))
	assert_false("Old Town" in names, "COUNTEREXAMPLE (wording) no Verdance base is named Old Town")


func test_c296_night_ferry_clue_chain_matches_the_placer() -> void:
	for r: Dictionary in MAP.relic_rows():
		assert_true(r.ok, "%s: %s" % [r.id, r.why])
	for d: Dictionary in FR.catalog():
		assert_true(FR.reward(str(d.id)), "%s writes relics key" % d.id)
		assert_true(Codex.is_unlocked("relics:" + str(d.id)))
		assert_false(FR.reward(str(d.id)), "%s once" % d.id)


func test_c296_codex_keys_without_any_writer() -> void:
	var gaps := _gaps(MAP.codex_rows())
	var by_cat := {}
	for r: Dictionary in gaps:
		var c := str(r.id).get_slice(":", 0)
		by_cat[c] = int(by_cat.get(c, 0)) + 1
	gut.p("[c296] codex gaps %s" % [by_cat])
	assert_true(MAP.literal_writers("\"frontiers:").is_empty(), "no production code names a frontiers: key")
	assert_true(MAP.literal_writers("FrontierDistrict.").is_empty(), "the frontier district node is absent")
	assert_eq(gaps.size(), 21, "9 frontier pages + 12 biome-only landmark pages have no writer")
	assert_eq(int(by_cat.get("frontiers", 0)), 9)
	assert_eq(int(by_cat.get("landmarks", 0)), 12)
	assert_false(OnePlanet.on(), "default campaign: every planet open, so these pages are listed")
	if _fixed():
		for r: Dictionary in gaps:
			assert_false(Codex.shown().any(func(e: Dictionary) -> bool: return e["key"] == r.id), "FIXED %s not listed" % r.id)
		assert_false(Codex.categories().any(func(c: Dictionary) -> bool: return c["id"] == "frontiers"), "FIXED no Frontiers tab")
		assert_eq(Codex.total("landmarks"), 9, "FIXED landmarks page can fill")
		assert_eq(Codex.total(), Codex.entries().size() - 21, "FIXED every listed page has a writer")
	else:
		assert_eq(Codex.total("frontiers"), 9, "COUNTEREXAMPLE 9 listed frontier pages can never fill")
		assert_eq(Codex.total("landmarks"), 21, "COUNTEREXAMPLE landmarks page lists 12 unreachable wrecks")


func _fixed() -> bool:
	for m: Dictionary in (Codex as Script).get_script_method_list():
		if str(m["name"]) == "retired":
			return true
	return false


func test_c296_museum_exhibits_each_have_a_hint_and_a_source() -> void:
	for r: Dictionary in MAP.museum_rows():
		assert_true(r.ok, "%s: %s" % [r.id, r.why])
