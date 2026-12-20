extends GutTest
## O099 · Achievement predicates against historical save state and replay.
## Real Achievements / SaveManager / GameState / Research / SteamService calls. Steam is a local
## fake object handed to SteamService.attach(fake, false): no client, no network, no platform.
## Saves live under SaveManager.dev_dir "o099_test" inside the isolated XDG_DATA_HOME.
## Tests named *_base pin the CURRENT base behaviour of a finding (they pass on base and flip
## when the proposed fix in docs/opus/O099.md is applied).

const DEV: String = "o099_test"


## Local fake GodotSteam: records every setAchievement per api name.
class FakeSteam:
	extends Object
	var with_get: bool = true
	var achieved: Dictionary = {}
	var sets: Dictionary = {}  # api name -> setAchievement calls
	var stats: Dictionary = {}
	var stored: int = 0

	func setAchievement(n: String) -> bool:
		sets[n] = int(sets.get(n, 0)) + 1
		achieved[n] = true
		return true
	func setStatInt(n: String, v: int) -> bool:
		stats[n] = v
		return true
	func setStatFloat(n: String, v: float) -> bool:
		stats[n] = v
		return true
	func storeStats() -> bool:
		stored += 1
		return true
	func total_sets() -> int:
		var t: int = 0
		for k: String in sets:
			t += int(sets[k])
		return t


## Same, plus getAchievement (the real GodotSteam has it; an older build may not).
class FakeSteamGet:
	extends FakeSteam
	func getAchievement(n: String) -> Dictionary:
		return {"ret": true, "achieved": achieved.has(n)}


var _keep: Array
var _before: Dictionary
var _objs: Array[Object] = []
var _profile: Dictionary
var _persist: bool


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled]
	SaveManager.dev_dir = DEV
	_wipe(SaveManager.old_flat_root())
	_wipe(SaveManager.root_dir())
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SteamService.detach()
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()  # Verdance, next planet closed (this release)
	_fresh()


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	SteamService.detach()
	_wipe(SaveManager.old_flat_root())
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	GameState.from_dict(_before)
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	for o: Object in _objs:
		if is_instance_valid(o):
			o.free()
	_objs.clear()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## A blank current-version game (GameState.reset through from_dict of an empty save shape).
func _fresh() -> void:
	GameState.new_game()


## Save through the real writer, forget everything, Continue through the real loader (migrate,
## from_dict, game_loaded).
func _relaunch() -> bool:
	if not SaveManager.save_game(false):
		return false
	_fresh()
	return SaveManager.load_game()


## Write a historical save of `version` (real GameState.to_dict + SaveManager.write_dict), then
## Continue through the real loader, which migrates it.
func _load_legacy(version: int) -> bool:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	d["version"] = version
	if not SaveManager.write_dict(SaveManager.slot_path(), d):
		return false
	_fresh()
	return SaveManager.load_game()


## The state that satisfies one achievement, set through the game's own writers where they exist.
## Returns "" or why this predicate cannot be satisfied from saved state.
func _satisfy(a: Dictionary) -> String:
	var c: Dictionary = a.get("cond", {})
	var key: String = str(c.get("key", ""))
	var target: float = float(c.get("target", 1.0))
	match str(c.get("type", "")):
		"stat":
			GameState.inc_stat(key, target)
		"flag":
			GameState.flags[key] = true
		"list":
			var l: Array = []
			for i: int in int(ceil(target)):
				l.append("o099_%d" % i)
			GameState.flags[key] = l
		"junk_kg":
			var t: String = key if key != "" and key != "*" else str(Economy.junk_ids[0])
			GameState.add_junk_removed(t, target / Codex.kg_per_unit(t) + 0.01)
		"cubes_earned":
			GameState.stats["cubes_earned_total"] = BigNum.from_float(target).serialize()
		"research":
			GameState.inc_stat("research_done", target)
		"research_id":
			Research.grant(key)
		"codex":
			var n: int = 0
			for e: Dictionary in Codex.shown():
				if n >= int(target):
					break
				if key == "*" or key == "" or e["cat"] == key:
					Codex.unlock(str(e["key"]))
					n += 1
			if n < int(target):
				return "only %d shown codex entries in '%s' (target %d)" % [n, key, int(target)]
		"hub_level":
			GameState.world["hub_level"] = int(target)
		"achievements":
			var n: int = 0
			for o: Dictionary in Achievements.defs():
				if n >= int(target):
					break
				if str(o["id"]) != str(a["id"]):
					Achievements.unlocked_map()[str(o["id"])] = 1.0
					n += 1
		_:
			return "unknown cond type %s" % str(c.get("type"))
	return ""


# --- (a) catalogue -----------------------------------------------------------------------

func test_catalogue_shape() -> void:
	var defs: Array = Achievements.defs()
	gut.p("[o099] achievements=%d shown=%d" % [defs.size(), Achievements.shown_defs().size()])
	var known: Array[String] = ["stat", "junk_kg", "cubes_earned", "flag", "research", "research_id", "codex", "hub_level", "currency", "achievements", "list"]
	var ids: Dictionary = {}
	var apis: Dictionary = {}
	for a: Dictionary in defs:
		var id: String = str(a["id"])
		assert_false(ids.has(id), "unique id " + id)
		ids[id] = true
		var api: String = SteamService.api_name(id)
		assert_false(apis.has(api), "unique Steam api name " + api)
		apis[api] = true
		assert_has(known, str(a.get("cond", {}).get("type", "")), id + ": a cond type value_of handles")
	var hide: Array = Homeward.closed_cfg().get("hide_achievements", [])
	for h: Variant in hide:
		assert_true(ids.has(str(h)), "hide_achievements names a real id: %s" % h)


# --- (b) retro-unlock: each predicate alone, through a real save ---------------------------

func test_every_predicate_retro_unlocks_after_real_save_roundtrip() -> void:
	var failed: Array[String] = []
	for a: Dictionary in Achievements.defs():
		_fresh()
		var why: String = _satisfy(a)
		if why != "":
			failed.append("%s: %s" % [a["id"], why])
			continue
		assert_false(Achievements.is_unlocked(str(a["id"])), "%s not unlocked before load" % a["id"])
		if not _relaunch():
			failed.append("%s: save/Continue failed" % a["id"])
			continue
		var got: Array[String] = Achievements.check_all(1000.0)
		if not (str(a["id"]) in got):
			failed.append("%s: value %.2f / %.2f after Continue" % [a["id"], Achievements.value_of(a["cond"]), float(a["cond"].get("target", 1))])
		assert_eq(Achievements.check_all(2000.0).size(), 0, "%s: a second check unlocks nothing" % a["id"])
	gut.p("[o099] retro-unlock failures: %s" % str(failed))
	assert_eq(failed, [] as Array[String], "every predicate met by saved state unlocks on the first check after Continue")


## The same through a historical (version 0) save that the loader migrates up to the current version.
func test_every_predicate_survives_legacy_migration() -> void:
	var failed: Array[String] = []
	for a: Dictionary in Achievements.defs():
		_fresh()
		if _satisfy(a) != "":
			continue
		if not _load_legacy(0):
			failed.append("%s: legacy Continue failed" % a["id"])
			continue
		if not (str(a["id"]) in Achievements.check_all(1000.0)):
			failed.append("%s: value %.2f after migrate" % [a["id"], Achievements.value_of(a["cond"])])
	gut.p("[o099] legacy-migration failures: %s" % str(failed))
	assert_eq(failed, [] as Array[String])


## An unlock already in a historical save keeps its timestamp and is not re-announced.
func test_saved_unlock_keeps_stamp_and_never_reannounces() -> void:
	GameState.stats["hexes_cleaned"] = 12.0
	Achievements.check_all(111.0)
	assert_true(_relaunch())
	watch_signals(EventBus)
	assert_eq(Achievements.check_all(999.0), [] as Array[String])
	assert_signal_not_emitted(EventBus, "achievement_unlocked")
	assert_eq(float(Achievements.unlocked_map()["hex_10"]), 111.0)


# --- (c) replay: the live node and the platform adapter ------------------------------------

func _node() -> Achievements:
	var n := Achievements.new()
	add_child_autofree(n)
	return n


## A historical save that already meets many predicates: the first tick after Continue unlocks them
## all, sends each to Steam once, and a relaunch sends nothing again (getAchievement present).
func test_platform_gets_each_unlock_once_across_relaunches() -> void:
	var f := FakeSteamGet.new()
	_objs.append(f)
	assert_true(SteamService.attach(f, false))
	for a: Dictionary in Achievements.defs():
		if str(a["cond"].get("type")) in ["stat", "flag", "list"]:
			_satisfy(a)
	assert_true(_load_legacy(0))
	var n := _node()
	watch_signals(EventBus)
	n._process(1.5)
	var unlocked: int = Achievements.unlocked_map().size()
	gut.p("[o099] first tick after legacy Continue: %d unlocked, %d Steam sets" % [unlocked, f.total_sets()])
	assert_gt(unlocked, 50)
	for api: String in f.sets:
		assert_eq(int(f.sets[api]), 1, "one setAchievement for " + api)
	assert_eq(f.total_sets(), unlocked)
	var before: int = f.total_sets()
	for i: int in 3:
		assert_true(_relaunch())
		n._process(1.5)
	assert_eq(f.total_sets(), before, "three relaunches re-send nothing")
	assert_eq(Achievements.unlocked_map().size(), unlocked, "and unlock nothing new")


## Without getAchievement (older GodotSteam), every Continue re-sends every unlock. Steam's
## setAchievement is idempotent, so this is traffic, not a double unlock. Pinned as base behaviour.
func test_platform_without_get_resends_on_every_continue_base() -> void:
	var f := FakeSteam.new()
	_objs.append(f)
	assert_true(SteamService.attach(f, false))
	GameState.stats["hexes_cleaned"] = 60.0
	Achievements.check_all(5.0)
	var n0: int = Achievements.unlocked_map().size()
	f.sets.clear()
	assert_true(_relaunch())
	assert_true(_relaunch())
	assert_eq(f.total_sets(), 2 * n0, "re-sent once per Continue")
	assert_eq(f.achieved.size(), n0, "no new achievement on the platform")


## (c) Replay inside the save: a historical research state whose queue or active slot names a
## project that is already done completes it again and counts research_done again.
func test_counterexample_research_replay_counts_twice_base() -> void:
	var first: String = ""
	for id: String in Research.shown_ids():
		if Research.prereqs_met(id) and Research.def(id).get("requires", []).is_empty():
			first = id
			break
	assert_ne(first, "", "a root research project")
	# Played honestly: the project is finished once.
	Research._complete(first)
	assert_eq(Research.finished_count(), 1)
	# The historical save also names it in the active slot (a build that granted without cancelling).
	(GameState.flags["research"] as Dictionary)["active"] = {"id": first, "start": 0.0, "dur": 1.0}
	assert_true(_load_legacy(0))
	Research.update(10.0)
	gut.p("[o099] research_done after replay of a done project: %d" % Research.finished_count())
	assert_eq(Research.finished_count(), 2, "BASE: the done project is counted again")
	assert_eq((GameState.flags["research"]["done"] as Array).count(first), 1, "listed once")


func test_counterexample_research_queue_duplicate_counts_twice_base() -> void:
	var first: String = ""
	for id: String in Research.shown_ids():
		if Research.def(id).get("requires", []).is_empty():
			first = id
			break
	Research.state()["queue"] = [first, first]
	assert_true(_load_legacy(0))
	for i: int in 6:
		Research.update(1.0e6 * (i + 1))
	gut.p("[o099] research_done after a doubled queue entry: %d" % Research.finished_count())
	assert_eq(Research.finished_count(), 2, "BASE: one project, two research_done")


## eggs_found: achievements read the stat, the Curiosities page reads the list. A save whose stat
## lags its list (no reconciliation exists for eggs, unlike cds/shards/trinkets in LockerItems)
## can never reach curio_* because found() refuses an egg already found.
func test_counterexample_eggs_stat_lags_list_base() -> void:
	var ids: Array = []
	for e: Dictionary in Codex.egg_defs():
		ids.append(str(e["id"]))
		if ids.size() >= 29:
			break
	for id: String in ids:
		GameState.flags["egg_" + id] = true
	GameState.flags["eggs_found"] = ids.duplicate()
	GameState.stats["eggs_found"] = 5.0
	assert_true(_load_legacy(0))
	assert_eq(EasterEggs.found_count(), 29, "the page says 29")
	var got: Array[String] = Achievements.check_all(5.0)
	assert_has(got, "curio_5")
	assert_false("curio_15" in got, "BASE: the stat says 5")
	assert_false("curio_all" in got, "BASE: 29 found, curio_all never unlocks")


# --- (d) reachability on this base --------------------------------------------------------

## Counted targets against what this base can supply (one planet open). Each line names the pool.
func test_counted_targets_fit_their_pools() -> void:
	_pools("all planets open (base data)")


## The same under the one-planet release gate (DevHooks close-planets: every planet after Verdance shut).
func test_counted_targets_fit_their_pools_one_planet() -> void:
	DevHooks.args["close-planets"] = true
	assert_true(Homeward.next_closed())
	_pools("one-planet release")
	DevHooks.args.erase("close-planets")


func _pools(mode: String) -> void:
	gut.p("[o099] pools: " + mode)
	GameState.orbit = {"o099": true}  # a round-world save (egg_hidden looks at frontier eggs then)
	var shown_research: int = Research.shown_ids().size()
	var counted_research: int = 0
	var story: Array = []
	for s: Dictionary in Economy.read_json("res://data/research.json").get("story_unlocks", []):
		story.append(str(s["id"]))
	for id: String in Research.shown_ids():
		if not (id in story):
			counted_research += 1
	# Shown projects Verdance hands out as grants (no research_done): the Bot Bay tier and hub gifts.
	var forced: Array = []
	for t: Variant in Economy.read_json("res://data/workbench.json").get("tiers", []):
		if t is Dictionary:
			for rid: Variant in (t as Dictionary).get("grants_research", []):
				forced.append(str(rid))
	for h: Variant in Economy.read_json("res://data/planets.json").get("verdance", {}).get("hubs", []):
		if h is Dictionary and (h as Dictionary).get("gift") is Dictionary and str(h["gift"].get("research", "")) != "":
			forced.append(str(h["gift"]["research"]))
	var granted_shown: int = 0
	for rid: String in forced:
		if rid in Research.shown_ids():
			granted_shown += 1
	gut.p("[o099] forced grants on Verdance %s (%d shown)" % [str(forced), granted_shown])
	counted_research -= granted_shown
	var wild: int = 0
	for e: Dictionary in Codex.egg_defs():
		if not Codex.egg_hidden(e) and str(e.get("where", "")) == "wild":
			wild += 1
	var rows: Array = [
		["research_all", 30, counted_research, "shown research minus forced grants (%d shown)" % shown_research],
		["curio_all", 29, Codex.curiosities_total(), "curiosities not hidden"],
		["wild_curio_all", 6, wild, "wild curiosities not hidden"],
		["robot_types", 5, Codex.total("robots"), "robots listed"],
		["shard_all", 8, Codex.total("shards"), "shards listed"],
		["landmarks_all", 9, Codex.total("landmarks"), "landmarks listed"],
		["codex_20", 20, Codex.total("*"), "entries listed"],
	]
	for r: Array in rows:
		gut.p("[o099] %-15s target %3d  pool %3d  (%s)" % r)
		if str(r[0]) in Achievements.shown_defs().map(func(a: Dictionary) -> String: return str(a["id"])):
			assert_true(int(r[2]) >= int(r[1]), "%s %s reachable: pool %d >= target %d" % [mode, r[0], r[2], r[1]])
	GameState.orbit = {}


## Hidden achievements (closed planets) still unlock from a historical save and reach the platform.
func test_hidden_achievement_unlocks_from_legacy_save_base() -> void:
	DevHooks.args["close-planets"] = true
	var f := FakeSteamGet.new()
	_objs.append(f)
	assert_true(SteamService.attach(f, false))
	GameState.flags["museum_complete"] = true
	GameState.stats["ark_waves"] = 1.0
	assert_true(_load_legacy(0))
	var got: Array[String] = Achievements.check_all(5.0)
	assert_true(Homeward.next_closed(), "this release: the next planet is closed")
	var hidden: Array = Homeward.closed_cfg().get("hide_achievements", [])
	gut.p("[o099] closed=%s unlocked=%s steam=%s" % [Homeward.next_closed(), got, f.sets.keys()])
	assert_has(got, "museum_complete")
	assert_has(got, "ark_1")
	if not hidden.is_empty():
		assert_has(hidden, "museum_complete")
		assert_true(f.achieved.has("MUSEUM_COMPLETE"), "BASE: a hidden achievement reaches Steam")
		assert_eq(Achievements.shown_unlocked_count(), Achievements.unlocked_count() - 2, "but the Codex count leaves it out")
	DevHooks.args.erase("close-planets")
