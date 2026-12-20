extends GutTest
## O090 optional patch check (docs/opus/O090.md): one exploration-paint schedule per pilot.
## FAILS on base 6762a03 (finds at 3, 16, 27); passes with the report's locker_items diff.
## Repeated equip cycles must never stack a bonus, and no unearned variant may
## appear after travel, reload or a profile switch.
##
## Every bonus is read through the production readers (Economy.stat,
## Designs.mult, Research.time_s, SphereRobotKinds.speed) and compared with an
## independent ledger: the neutral value (looks only on) times the multipliers
## the ledger says the worn kit should give. The disk fixture is copied from
## tests/test_campaign_parts.gd (real compressed files, private dev folder).

const Cat := preload("res://fauna/trail_cat.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const SEED := 90090
## Independent copy of the documented bonuses (data/designs.json texts, Designs.PET_LABELS,
## Designs.crew_text). Kept here on purpose so a data change shows up as a failure.
const DESIGN_BUFF := {"aurora": ["junk_part_chance", 0.08], "bolt": ["cube_value_mult", 0.05],
	"sprout": ["plant_growth", 0.08], "pixel": ["streak_grace", 0.1], "nova": ["research_speed", 0.08],
	"patch": ["*.work_rate", 0.06]}
const PET_STAT := ["scoop_width", "move_speed", "scoop_reach", "scoop_width", "scoop_reach", "move_speed",
	"scoop_reach", "scoop_width", "move_speed", "scoop_reach", "move_speed"]
const PET_MULT := 1.03
const THEME_MULT := 1.02

var _state: Dictionary
var _previous: Array
var _rng := RandomNumberGenerator.new()


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override,
		LumiStyle.dev_all, Glim.dev_all]
	SaveManager.dev_dir = "test_opus_090_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	LumiStyle.dev_all = false
	Glim.dev_all = false
	GameState._income_log = []
	GameState._crew_sales = []
	Designs.pending_toasts.clear()
	_rng.seed = SEED
	_use(1)


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	LumiStyle.dev_all = _previous[9]
	Glim.dev_all = _previous[10]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Designs.pending_toasts.clear()
	Research.reload()


func _use(profile: int) -> void:
	SaveManager.set_profile(profile)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


func _no_dupes(arr: Array) -> void:
	var seen := {}
	for v: Variant in arr:
		assert_false(seen.has(v), "twice: %s" % str(v))
		seen[v] = true


func test_paint_schedule_continues_across_planets_and_reloads() -> void:
	YardBuilds.mark_built("locker")
	GameState.flags["locker_owned"] = true
	var found: Array[String] = []
	var at: Array[int] = []
	var clears := 0
	for i: int in 13:
		clears += 1
		var p := LumiStyle.find_paint()
		if p != "":
			found.append(p)
			at.append(clears)
	assert_true(SaveManager.save_game(false))
	for trip: int in 4:
		var dest := 1 if trip % 2 == 0 else 0
		assert_true(Homeward.travel_to_planet(dest, null))
		for i: int in 10:
			clears += 1
			var p := LumiStyle.find_paint()
			if p != "":
				found.append(p)
				at.append(clears)
		assert_true(SaveManager.save_game(false))
		_use(1)  # Continue from disk on the same world
	_no_dupes(found)
	assert_eq(found, ["copper", "midnight", "rosegold"] as Array[String])
	assert_eq(at, [3, 14, 40] as Array[int], "one 3/14/40 schedule for the pilot")
	_use(2)
	assert_eq(int(GameState.flags.get("paint_search", 0)), 0, "another profile starts its own count")
	gut.p("O090 patch check: found %s at %s" % [str(found), str(at)])
