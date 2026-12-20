extends GutTest
## O107 (Opus queue): legacy profiles that still carry retired detector / dig / buried-part state,
## run against the real event scheduler (systems/events.gd WorldEvents), the real goal chain values
## (story/goals.gd via data), the real achievement predicates (systems/achievements.gd) and the real
## upgrade gates (autoload/Economy.gd, core/pace.gd). Fixtures only: a flat HexField world built the
## same way as tests/test_event_save.gd. No real profile, no live scene. Report: docs/opus/O107.md.
##
## Base 6762a034 state of the retired content (read from code, checked below):
##   * rare_part_signal: data/events.json enabled:false, start() refuses it unforced, resume_saved
##     drops it ("Retired"). The detector itself, buried parts and the dig prompt are STILL LIVE.
##   * detector_range / signal_finder upgrades: "retired": true (not sold, levels still apply).
##   * supply_drop: enabled:false (owner: supplies are found, never dropped), but resume_saved still
##     puts a saved crate back and pays it: see test_counterexample_legacy_supply_crate_resumes_and_pays.

const RETIRED_EVENTS: Array[String] = ["rare_part_signal", "supply_drop"]
## Keys that only the retired detector loop or its upgrades ever wrote.
const DETECTOR_KEYS: Array[String] = ["detector_range", "signal_finder", "has_signal_finder",
	"signal_explained", "rare_part_signal", "signal_wait"]


class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false
	var garden: Garden


var _saved: Dictionary
var _toasts: Array = []


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()
	_toasts = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.from_dict(_saved)


func _on_toast(text: String, _kind: String = "") -> void:
	_toasts.append(text)


## A legacy profile from the detector era: both detector upgrades bought, the unlock flag set, the
## event ledger naming the retired events, a signal cooldown still running.
func _legacy_profile() -> void:
	GameState.upgrades["detector_range"] = 6
	GameState.upgrades["signal_finder"] = 1
	GameState.flags["has_baler"] = true
	GameState.flags["has_signal_finder"] = true
	GameState.flags["signal_explained"] = true
	GameState.flags["events"] = {"next_in": 0.05, "recent": ["rare_part_signal", "supply_drop"],
		"done": {"rare_part_signal": 3, "supply_drop": 2, "rain_shower": 1}, "signal_wait": 0.0}
	GameState.stats["hexes_cleaned"] = 40
	GameState.stats["parts_found"] = 9


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(3, 10.0, 5)
	w.field.generate(types, Vector2i(40, 50))
	w.field.bury_parts(Economy.read_json("res://data/parts.json"))
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	return w


func _events(w: FakeWorld, seed_value: int = 107) -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	ev.rng.seed = seed_value
	return ev


## Quit and Continue: through the save's JSON and the real migration, a new director.
func _reload(w: FakeWorld, old: WorldEvents, seed_value: int = 107) -> WorldEvents:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	old.active = {}
	old.queue_free()
	GameState.from_dict(SaveManager.migrate(d))
	return _events(w, seed_value)


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


# --- Scheduler ----------------------------------------------------------------------------------

func test_legacy_flags_never_make_a_retired_event_eligible() -> void:
	_legacy_profile()
	Pace.sync_flags()
	assert_true(bool(GameState.flags.get("has_signal_finder", false)), "legacy Signal Finder level still sets the flag")
	# Every context the scheduler can see, with buried parts left and junk around.
	for planted: int in [0, 4, 40]:
		for robots: int in [0, 1, 9]:
			for lvl: int in [0, 4, 5]:
				var ctx := {"junk_hexes": 30, "planted": planted, "robots": robots, "max_hex_level": lvl,
					"parts_left": 12, "flags": GameState.flags}
				var elig: Dictionary = WorldEvents.eligible_ids(ctx)
				for id: String in RETIRED_EVENTS:
					assert_false(bool(elig.get(id, true)), "%s ineligible at %s" % [id, str(ctx)])
				# Weighted pick over the whole roll range, with the legacy recent list.
				for k: int in 201:
					var pick: String = WorldEvents.pick_event(WorldEvents.defs(), elig, ["rare_part_signal", "supply_drop"], k / 200.0)
					assert_false(pick in RETIRED_EVENTS, "pick %s at r=%.3f" % [pick, k / 200.0])


func test_legacy_profile_scheduler_runs_300_slots_without_a_retired_event() -> void:
	_legacy_profile()
	var w := _world()
	var ev := _events(w)
	var found0: PackedByteArray = w.field.part_found.duplicate()
	assert_gt(found0.count(0), 0, "the fixture has buried parts left (parts_left > 0)")
	ev._process(0.1)  # first tick: resume pass
	var started: Dictionary = {}
	var none: int = 0
	# Half the slots with nothing eligible (empty garden): the fallback loop must not reach a retired id.
	for slot: int in 300:
		if slot == 150:
			w.garden = autofree(Garden.new())
			w.garden.slot_species = PackedInt32Array([0, 0, 0, 0])
		WorldEvents.persist_state()["next_in"] = 0.01
		ev._process(0.1)
		var id: String = str(ev.active.get("id", ""))
		if id == "":
			none += 1
		else:
			started[id] = int(started.get(id, 0)) + 1
			ev.cancel()
	for id: String in RETIRED_EVENTS:
		assert_false(started.has(id), "%s never scheduled: %s" % [id, str(started)])
	assert_eq(none, 150, "no eligible event while the garden is empty")
	assert_eq(int(started.get("rain_shower", 0)), 150, "rain fills every slot once the garden is planted")
	assert_eq(w.field.part_found, found0, "no buried part consumed by scheduling")
	var done: Dictionary = WorldEvents.persist_state()["done"]
	assert_eq(int(done.get("rare_part_signal", 0)), 3, "the legacy count is kept (nothing reads it)")


func test_legacy_saved_signal_with_any_part_index_is_dropped_quietly() -> void:
	# The Fable note's "saved-index bug": `part` in SAVED_KEYS is an index into part_pos, which on
	# the globe (SphereField._roll_parts) is the order cells materialised in, not a stable id. With
	# the signal's resume retired the index is never used again: prove that for every shape of it.
	_legacy_profile()
	var w := _world()
	var shapes: Array = [{"part": 0}, {"part": -1}, {"part": 999999}, {}, {"part": "x"},
		{"part": w.field.part_pos.size() - 1, "pos": [1.0, 0.0, 1.0]}]
	for rec: Dictionary in shapes:
		var ev := _events(w)
		var saved: Dictionary = {"id": "rare_part_signal", "left": 400.0}
		saved.merge(rec)
		WorldEvents.persist_state()["active"] = saved
		var ev2 := _reload(w, ev)
		var parts0 := _parts()
		var found0: PackedByteArray = w.field.part_found.duplicate()
		var st0 := float(GameState.stats.get("ev_events_started", 0))
		_toasts = []
		for i: int in 20:
			ev2._process(0.1)
		assert_true(ev2.active.is_empty(), "no signal after load: %s" % str(rec))
		assert_false(WorldEvents.persist_state().has("active"), "dropped from the save: %s" % str(rec))
		assert_gte(float(WorldEvents.persist_state()["next_in"]), 200.0, "usual gap: %s" % str(rec))
		assert_eq(w.field.part_found, found0, "no part consumed: %s" % str(rec))
		assert_eq(_parts(), parts0, "nothing paid: %s" % str(rec))
		assert_eq(float(GameState.stats.get("ev_events_started", 0)), st0, "not counted: %s" % str(rec))
		assert_eq(_toasts.size(), 0, "silent: %s %s" % [str(rec), str(_toasts)])
		ev2.queue_free()


func _crate_spot(w: FakeWorld) -> Vector3:
	var f: HexField = w.field
	var best: Vector3 = Vector3.ZERO
	var most: int = 0
	for h: int in f.hex_pieces.size():
		if f.hex_hub[h] != 0 or f.is_water(h):
			continue
		var n: int = f.pieces_within(f.hex_center(h), 4.0).size()
		if n > most:
			most = n
			best = f.hex_center(h)
	return best


## COUNTEREXAMPLE (minimised): a legacy save made while a Supply Drop ran. supply_drop is
## enabled:false on this base ("no spontaneous reward crates ... supplies are found, never
## dropped"), and the scheduler can never start one, but resume_saved() still rebuilds the crate and
## _update_supply pays its reward (Parts + a robot part + cubes). The timeout line also promises
## "Another will come.", which never happens. Expected: dropped quietly like rare_part_signal.
## This test pins the ACTUAL base behaviour; the proposed diff in docs/opus/O107.md flips it.
func test_counterexample_legacy_supply_crate_resumes_and_pays() -> void:
	_legacy_profile()
	var w := _world()
	var at := _crate_spot(w)
	var zone: PackedInt32Array = w.field.pieces_within(at, 4.0)
	assert_gt(zone.size(), 0, "fixture: junk round the crate")
	var ev := _events(w)
	WorldEvents.persist_state()["active"] = {"id": "supply_drop", "left": 300.0, "pos": [at.x, at.y, at.z],
		"n0": zone.size(), "landed": true}
	var ev2 := _reload(w, ev)
	ev2._process(0.1)
	var resumed: bool = str(ev2.active.get("id", "")) == "supply_drop"
	gut.p("O107 supply_drop resumed=%s" % str(resumed))
	assert_true(resumed, "ACTUAL base: the retired crate comes back after Continue")
	# Clear the ring as the player would; the crate opens and pays.
	var parts0 := _parts()
	var found0 := float(GameState.stats.get("parts_found", 0))
	for pid: int in zone:
		w.field.piece_alive[pid] = 0
	ev2._process(0.1)
	assert_true(ev2.active.is_empty(), "the crate opened")
	var paid := _parts() - parts0
	gut.p("O107 supply_drop paid parts=%.0f" % paid)
	assert_gt(paid, 0.0, "ACTUAL base: a retired reward crate pays Parts (%.0f)" % paid)
	assert_eq(float(GameState.stats.get("parts_found", 0)), found0, "event part items do not count as finds")
	assert_eq(int(WorldEvents.persist_state()["done"].get("supply_drop", 0)), 3, "and counts as a handled supply drop")


func test_legacy_supply_crate_timeout_promises_another() -> void:
	_legacy_profile()
	var w := _world()
	var at := _crate_spot(w)
	var ev := _events(w)
	WorldEvents.persist_state()["active"] = {"id": "supply_drop", "left": 2.5, "pos": [at.x, at.y, at.z],
		"n0": 50, "landed": true}
	var ev2 := _reload(w, ev)
	_toasts = []
	for i: int in 40:
		ev2._process(0.1)
	assert_true(ev2.active.is_empty())
	var promised: bool = _toasts.any(func(t: Variant) -> bool: return "Another will come" in str(t))
	assert_true(promised, "ACTUAL base: the timeout toast promises a crate the scheduler can never send: %s" % str(_toasts))


# --- Upgrades ------------------------------------------------------------------------------------

func test_legacy_detector_upgrades_are_hidden_but_still_apply() -> void:
	_legacy_profile()
	for id: String in ["detector_range", "signal_finder"]:
		assert_true(bool(Economy.upgrade_defs[id].get("retired", false)), "%s retired on this base" % id)
		assert_false(Economy.is_unlocked(id), "%s not sold" % id)
		assert_false(id in BenchLists.bench_order(), "%s not on the bench" % id)
	assert_almost_eq(Economy.stat("detector_range"), Economy.base_stat("detector_range") * (1.0 + 0.25 * 6), 0.001,
		"legacy Detector Coil levels still widen the live detector (no refund on this base)")


func test_upgrade_50_stays_reachable_without_retired_upgrades() -> void:
	var live: int = 0
	for id: String in Economy.upgrade_defs:
		var u: Dictionary = Economy.upgrade_defs[id]
		if not bool(u.get("retired", false)):
			live += Economy.upgrade_max(id)
	var a: Dictionary = Achievements.def("upgrade_50")
	assert_false(a.is_empty())
	assert_gte(float(live), float(a["cond"]["target"]), "live upgrade levels %d cover upgrade_50" % live)


# --- Goals, requests, achievements ------------------------------------------------------------

func _conditions() -> Array:
	var out: Array = []
	for a: Dictionary in Achievements.defs():
		out.append(["achievement", str(a["id"]), str(a.get("cond", {}).get("type", "")), str(a.get("cond", {}).get("key", ""))])
	for g: Dictionary in Economy.read_json("res://data/goals.json").get("goals", []):
		out.append(["goal", str(g.get("id", "")), str(g.get("type", "")), str(g.get("key", ""))])
	for t: Dictionary in WorldEvents.cfg().get("contracts", {}).get("templates", []):
		out.append(["request", str(t["id"]), "stat", str(t.get("stat", ""))])
		out.append(["request", str(t["id"]), "requires", str(t.get("requires", ""))])
	for e: Dictionary in WorldEvents.defs():
		if bool(e.get("enabled", true)):
			out.append(["event", str(e["id"]), "flag", str(e.get("requires", {}).get("flag", ""))])
	return out


func test_no_goal_request_achievement_or_live_event_reads_detector_only_state() -> void:
	var n: int = 0
	for c: Array in _conditions():
		n += 1
		assert_false(str(c[3]) in DETECTOR_KEYS, "%s %s reads retired detector state %s" % [c[0], c[1], c[3]])
		if str(c[2]) == "upgrade":
			assert_false(bool(Economy.upgrade_defs.get(str(c[3]), {}).get("retired", false)), "%s %s needs a retired upgrade" % [c[0], c[1]])
	assert_gt(n, 150, "all conditions scanned (%d)" % n)


func test_parts_found_predicates_on_a_fully_dug_legacy_profile() -> void:
	# Every buried part already dug: the detector has nothing left, the goal/achievement/request
	# still need parts_found. Real predicates, legacy stats.
	_legacy_profile()
	var w := _world()
	for i: int in w.field.part_found.size():
		w.field.part_found[i] = 1
	var a: Dictionary = Achievements.def("parts_10")
	GameState.stats["parts_found"] = 9
	assert_false(Achievements.met(a))
	assert_almost_eq(Achievements.progress("parts_10"), 0.9, 0.0001)
	# What can still raise it with no buried part left: Lumi's scoop drop (electronics, metal).
	assert_gt(Patch.scoop_part_chance("electronics"), 0.0, "a live producer remains on this base")
	GameState.inc_stat("parts_found")
	assert_true(Achievements.met(a), "one more scoop find completes Magpie")
	# A Part paid by any other channel (events, requests, Lumi level, robots) is NOT a find.
	var before := float(GameState.stats.get("parts_found", 0))
	RobotParts.salvage(0, 2)
	assert_eq(float(GameState.stats.get("parts_found", 0)), before, "RobotParts.salvage pays Parts but never counts a find")


func _production_gd(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub: String in d.get_directories():
		if sub.begins_with(".") or (dir == "res://" and sub in ["addons", "tests", "tools", "docs", "website", "studio"]):
			continue
		_production_gd(dir.path_join(sub), out)
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))


## Tripwire for the planned removal (docs/fable/PARTS_IN_JUNK.md items 2 and 4): parts_found has
## exactly two writers on this base, Patch._pay_scoop_part (scoop drops, slated for removal) and
## Patch._on_part_found (dig, slated for removal). If both go and the new Lumi / finder roll does
## not count a find, parts_10 (Magpie), goal parts_2 and request dig_parts can never complete.
func test_parts_found_has_a_producer_outside_the_dig_loop() -> void:
	var files: Array[String] = []
	_production_gd("res://", files)
	var writers: Array[String] = []
	for path: String in files:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		var fn: String = ""
		for i: int in lines.size():
			var ln: String = lines[i]
			var s := ln.strip_edges()
			if s.begins_with("func ") or s.begins_with("static func "):
				fn = s.get_slice("func ", 1).get_slice("(", 0)
			if "inc_stat(\"parts_found\"" in ln and not s.begins_with("#"):
				writers.append("%s:%d %s" % [path.trim_prefix("res://"), i + 1, fn])
	gut.p("O107 parts_found writers: %s" % str(writers))
	var live: Array[String] = writers.filter(func(x: String) -> bool: return not x.ends_with(" _on_part_found"))
	assert_gt(live.size(), 0, "a non-dig writer of parts_found exists: %s" % str(writers))
	assert_eq(writers.size(), 2, "base 6762a034 writers: scoop drop + dig (%s)" % str(writers))
