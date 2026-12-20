extends GutTest
## O029 (docs/opus/O029.md): one-time grants over repeated interplanet loops.
## A seeded explorer drives the real production calls (SaveManager.save_game,
## Homeward.travel_to_planet, CradleMode.read_continue_save / select_world /
## reset_all, SaveManager.load_game) through random loops over all five
## campaign planets, with pad saves, arrival saves, torn saves (slot written,
## profile not), crashes before the first checkpoint, title picks and New Game.
## An independent model predicts every ledger value after every step:
##   * Parts (the one profile-wide balance) = last durable balance, plus the
##     planet's arrival kit exactly when a planet is entered with no checkpoint;
##   * the planet's own money and a marker = its last checkpoint, or the kit;
##   * kit robots, robot tiers, research tier, the per-slot receipt flag;
##   * at most one world record per planet.
## Fixture: real compressed files in a private dev save folder (as
## tests/test_campaign_parts.gd). No scene is built, so no crew consumes the kit
## robots (that part is covered by the real-game probe, tools/opus/o029).
## F1 and F2 below fail on base 6762a034 by design (see docs/opus/O029.md for the fix).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const MARK := "o029_marker"

var _state: Dictionary
var _previous: Array
var _log: Array[String] = []

# --- model ---
var m_cur: int = 0
var m_marker: int = 0
var m_cubes: float = 0.0
var m_parts: float = 0.0
var m_disk_parts: float = 0.0
var m_saved: Dictionary = {}  # planet -> {marker, cubes}
var m_fresh: Dictionary = {}  # planet -> true when the live state is a just-prepared arrival (kit flags expected)
var m_kits: Dictionary = {}   # planet -> times the kit was applied (counted by the model)
var m_next_marker: int = 1


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_029_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []


func after_each() -> void:
	SaveManager.finish_write()
	_wipe()
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _wipe() -> void:
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)


func _relaunch() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _kit(k: int) -> Dictionary:
	return Homeward.arrival_kit(k)


# --- model steps ---

func _m_reset() -> void:
	m_cur = 0
	m_marker = 0
	m_cubes = 0.0
	m_parts = 0.0
	m_disk_parts = 0.0
	m_saved = {}
	m_fresh = {}
	m_kits = {}


func _m_enter(k: int) -> void:
	m_cur = k
	if m_saved.has(k):
		m_marker = int(m_saved[k]["marker"])
		m_cubes = float(m_saved[k]["cubes"])
		m_parts = m_disk_parts
		m_fresh.erase(k)
	else:
		m_marker = 0
		m_cubes = float(_kit(k).get("cubes", 0.0))
		m_parts = m_disk_parts + float(_kit(k).get("parts", 0.0))
		m_fresh[k] = true
		m_kits[k] = int(m_kits.get(k, 0)) + 1


func _m_save() -> void:
	m_disk_parts = m_parts
	m_saved[m_cur] = {"marker": m_marker, "cubes": m_cubes}


# --- production steps ---

func _save() -> bool:
	if not SaveManager.save_game(false):
		return false
	_m_save()
	return true


func _earn(rng: RandomNumberGenerator) -> void:
	var p := float(rng.randi_range(0, 40))
	var c := float(rng.randi_range(0, 900))
	GameState.add_currency("parts", BigNum.from_float(p))
	GameState.add_currency("cubes", BigNum.from_float(c))
	m_parts += p
	m_cubes += c
	m_marker = m_next_marker
	m_next_marker += 1
	GameState.orbit[MARK] = m_marker


func _spend(rng: RandomNumberGenerator) -> void:
	var p := floorf(m_parts * rng.randf())
	if p > 0.0:
		assert_true(GameState.spend("parts", BigNum.from_float(p)))
		m_parts -= p


func _fly(k: int) -> bool:
	# OrbitSites._begin_launch: the pad save comes first, then the hop.
	if not _save():
		return false
	if not Homeward.travel_to_planet(k, null):
		return false
	_m_enter(k)
	return true


func _continue() -> bool:
	_relaunch()
	var saved := CradleMode.read_continue_save()
	if saved.is_empty() or not SaveManager.load_game():
		return false
	# Production chooses the world (the current one, else the newest checkpoint).
	var k := Homeward.current_planet()
	if not m_saved.has(k):
		_log.append("continue landed on %d with no model checkpoint" % k)
		return false
	m_cur = k
	m_marker = int(m_saved[k]["marker"])
	m_cubes = float(m_saved[k]["cubes"])
	m_parts = m_disk_parts
	m_fresh.erase(k)
	return true


func _pick(k: int) -> bool:
	var wi := Homeward.world_of(k)
	if wi < 0:
		return false
	_relaunch()
	if not CradleMode.select_world(wi):
		return false
	if SaveManager.has_save():
		if not SaveManager.load_game():
			return false
	_m_enter(k)
	return true


## The world file is published, the profile write that follows is lost.
func _torn_save() -> bool:
	var before := SaveManager.read_dict(CradleMode.profile_path())
	if not _save():
		return false
	return SaveManager.write_dict(CradleMode.profile_path(), before)


func _new_game() -> bool:
	if not CradleMode.reset_all():
		return false
	_relaunch()
	_m_reset()
	m_marker = m_next_marker
	m_next_marker += 1
	GameState.orbit[MARK] = m_marker
	return _save()


# --- oracle ---

func _check(step: String) -> Array[String]:
	var bad: Array[String] = []
	var k := Homeward.current_planet()
	if k != m_cur:
		bad.append("%s: planet %d, model %d" % [step, k, m_cur])
	if absf(_parts() - m_parts) > 0.001:
		bad.append("%s: Parts %.2f, model %.2f (kits applied by model %s)" % [step, _parts(), m_parts, str(m_kits)])
	if absf(_cubes() - m_cubes) > 0.001:
		bad.append("%s: local money %.2f, model %.2f" % [step, _cubes(), m_cubes])
	if int(GameState.orbit.get(MARK, 0)) != m_marker:
		bad.append("%s: marker %s, model %d" % [step, str(GameState.orbit.get(MARK)), m_marker])
	var per: Dictionary = {}
	for w: Dictionary in CradleMode.worlds():
		var p := Homeward._planet_of(w) if w.has("planet") else (0 if int(w.get("index", -1)) == 0 else -1)
		per[p] = int(per.get(p, 0)) + 1
	for p: Variant in per:
		if int(per[p]) > 1:
			bad.append("%s: %d world records for planet %s" % [step, int(per[p]), str(p)])
	if m_fresh.has(k) and k > 0:
		var kit := _kit(k)
		var bots: Array = GameState.flags.get("late_start_robots", [])
		if bots != kit.get("robots", []):
			bad.append("%s: kit robots %s, want %s" % [step, str(bots), str(kit.get("robots", []))])
		if not GameState.flags.has("arrival_crew_levels"):
			bad.append("%s: no kit receipt on a fresh arrival" % step)
		for rid: String in Research.ids():
			if int(Research.def(rid).get("tier", 0)) < int(kit.get("research_tier", 0)) and not Research.has(rid):
				bad.append("%s: research %s missing from the kit" % [step, rid])
				break
		var rt: Dictionary = kit.get("robot_tier", {})
		for t: String in rt:
			if int(GameState.flags.get("tier_" + t, 0)) < int(rt[t]):
				bad.append("%s: robot tier %s below the kit" % [step, t])
	return bad


## One seeded walk. Returns the violations (empty = clean) and fills `stats`.
func _walk(seed_: int, steps: int, stats: Dictionary) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	_m_reset()
	m_next_marker = 1
	m_marker = m_next_marker
	m_next_marker += 1
	GameState.orbit[MARK] = m_marker
	assert_true(_save())
	var trace: Array[String] = []
	for i: int in steps:
		var r := rng.randf()
		var act := ""
		var ok := true
		if r < 0.22:
			_earn(rng)
			act = "earn"
		elif r < 0.30:
			_spend(rng)
			act = "spend"
		elif r < 0.40:
			ok = _save()
			act = "save"
		elif r < 0.65:
			var k := rng.randi_range(0, 4)
			if k == Homeward.current_planet():
				k = (k + 1) % 5
			ok = _fly(k)
			act = "fly %d" % k
			if ok and rng.randf() < 0.5:
				ok = _save()  # the arrival save (OrbitSites.prepare_arrival)
				act += "+arrive"
		elif r < 0.77:
			ok = _continue()
			act = "crash+continue"
		elif r < 0.85:
			var k2 := rng.randi_range(0, 4)
			act = "pick %d" % k2
			if Homeward.world_of(k2) < 0:
				act += " (none)"
			else:
				ok = _pick(k2)
		elif r < 0.95:
			ok = _torn_save()
			act = "torn save"
		elif r < 0.975:
			ok = _new_game()
			act = "new game"
		else:
			act = "noop"
		stats[act.get_slice(" ", 0).get_slice("+", 0)] = int(stats.get(act.get_slice(" ", 0).get_slice("+", 0), 0)) + 1
		trace.append(act)
		if not ok:
			return ["seed %d step %d: action failed: %s | %s" % [seed_, i, act, " > ".join(trace)]] as Array[String]
		var bad := _check("seed %d step %d %s" % [seed_, i, act])
		if not bad.is_empty():
			bad.append("trace: " + " > ".join(trace))
			return bad
	for k: int in m_kits:
		stats["kits"] = int(stats.get("kits", 0)) + int(m_kits[k])
	return [] as Array[String]


func test_random_interplanet_loops_apply_each_kit_once_and_keep_every_ledger() -> void:
	var seeds := int(OS.get_environment("O029_SEEDS")) if OS.get_environment("O029_SEEDS") != "" else 60
	var steps := int(OS.get_environment("O029_STEPS")) if OS.get_environment("O029_STEPS") != "" else 40
	var stats: Dictionary = {}
	var failures: Array[String] = []
	var first := int(OS.get_environment("O029_FIRST")) if OS.get_environment("O029_FIRST") != "" else 29000
	for s: int in seeds:
		var bad := _walk(first + s, steps, stats)
		if not bad.is_empty():
			failures.append("\n".join(bad))
			if failures.size() >= (int(OS.get_environment("O029_MAXFAIL")) if OS.get_environment("O029_MAXFAIL") != "" else 3):
				break
	gut.p("[o029] seeds %d x %d steps, actions %s" % [seeds, steps, str(stats)])
	for f: String in failures:
		gut.p("[o029] FAIL " + f)
	assert_eq(failures.size(), 0, "every ledger matches the model")


## Teeth: the oracle must see the duplication O012 found (both profile copies lost:
## the next flight makes a second Ochre with a second kit). Known open defect (O012
## cause 3); this test passes when the oracle reports it.
func test_oracle_reports_the_known_lost_profile_second_kit() -> void:
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	_m_reset()
	GameState.add_currency("parts", BigNum.from_float(37.0))
	m_parts = 37.0
	assert_true(_save())
	assert_true(_fly(1))
	assert_true(_save())
	assert_true(_fly(0))
	assert_true(_save())
	assert_eq(_check("before").size(), 0)
	var path := CradleMode.profile_path()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)
	assert_true(_continue())
	assert_true(Homeward.travel_to_planet(1, null))
	m_cur = 1
	m_marker = int(m_saved[1]["marker"])
	m_cubes = float(m_saved[1]["cubes"])
	m_parts = m_disk_parts
	var bad := _check("after profile loss")
	gut.p("[o029] teeth: " + "; ".join(bad))
	assert_gt(bad.size(), 0, "the second Ochre kit is reported")
	assert_almost_eq(_parts(), 37.0 + 2.0 * float(_kit(1)["parts"]), 0.001, "O012: 837 instead of 437")


## O029 F1. A first landing cut before its checkpoint, then a start that skips the
## title's Continue (CradleMode.boot under --orbit or any dev argument without --menu).
## Base 6762a034: the profile stays on the unsaved planet, the slice builds it blank
## (no kit, Parts 0) and its first save publishes a Parts wallet of 0. FAILS on base;
## passes with the boot repoint in docs/opus/O029.md.
func test_boot_never_builds_an_unsaved_first_landing_blank() -> void:
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))  # the kit is in memory only: the app stops here
	assert_false(SaveManager.has_save(1))
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	GameState.new_game()
	CradleMode.boot()  # the dev start: no title, no read_continue_save
	assert_eq(Homeward.current_planet(), 0, "start on the newest checkpoint, as the title does")
	# What the slice then does: load the slot, else a fresh landing from the blank state.
	if not SaveManager.load_game():
		gut.p("[o029] F1: fresh landing on %s with Parts %.2f" % [Homeward.planet_name(Homeward.current_planet()), _parts()])
	assert_true(SaveManager.save_game(false))
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_almost_eq(_parts(), 37.0, 0.001, "the Parts wallet survives")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_almost_eq(_parts(), 37.0 + float(_kit(1)["parts"]), 0.001, "the Ochre kit arrives once")


## Inventory (prints a table, asserts only that it read real data): one-time Parts grants
## whose receipt is a world slot, so every campaign planet pays them again. Lumi's level
## (flags.lumi) and the goal chain (Goals._done) are per world; Parts are per profile.
func test_report_parts_grants_that_repeat_on_every_planet() -> void:
	var cfg := Economy.read_json("res://data/goals.json")
	var total := 0.0
	for k: int in Homeward.planets().size():
		var pid := str(Homeward.planet_def(k)["id"])
		var chain := PlanetSteps.goals(cfg.get("goals", []), pid)
		var paid: Array[String] = []
		var sum := 0.0
		for g: Variant in chain:
			if g is Dictionary and float((g as Dictionary).get("reward", {}).get("parts", 0.0)) > 0.0 \
					and not Homeward.goal_hidden(str(g.get("id", ""))):
				paid.append("%s %d" % [g["id"], int(g["reward"]["parts"])])
				sum += float(g["reward"]["parts"])
		gut.p("[o029] goals paying Parts on %s: %s (total %d)" % [pid, ", ".join(paid), int(sum)])
		if k > 0:
			total += sum
	var lumi := 0.0
	var rarity_parts := 0.0
	for lv: int in range(2, 31):
		var plan := LumiLevel.reward_plan(lv, 0.0, 0.0, true)
		lumi += float(plan["bonus_parts"])
		if int(plan["parts"]) > 0:
			rarity_parts += RobotParts.value(int(plan["part_rarity"]))
		if bool(plan["trinket"]):
			lumi += float(LumiLevel.cfg()["reward"]["trinket_parts"])  # the keepsake is already found (the Locker carries trinkets)
	gut.p("[o029] Lumi levels 2-30 on a later planet: %d bonus Parts + %d from salvaged parts" % [int(lumi), int(rarity_parts)])
	gut.p("[o029] repeated goal Parts across the four later planets: %d" % int(total))
	assert_gt(Homeward.planets().size(), 1)
	# Lumi's level does not travel: a level-20 Lumi lands on Ochre at level 1.
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	GameState.flags["lumi"] = {"level": 20, "xp": 0, "total": LumiLevel.total_to(20)}
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	gut.p("[o029] Lumi level on Ochre after leaving Verdance at 20: %d" % LumiLevel.level())
	assert_eq(LumiLevel.level(), 1, "observed on base: the level and its rewards restart per planet")


## O029 F2 (found by the explorer, seed 29708, minimised). A first landing cut before its
## checkpoint, Continue to the departure world, a purchase there whose save loses its profile
## write (the app stops between the two files), then the title's world picker on the
## interrupted planet. Base 6762a034: select_world reads no receipt (the profile still points
## at the unsaved planet), so the stale wallet is used and the purchase is refunded while it
## stays bought. FAILS on base; passes with the select_world change in docs/opus/O029.md.
func test_world_picker_after_a_cut_landing_uses_the_newest_receipt() -> void:
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))  # the app stops before Ochre's checkpoint
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_eq(Homeward.current_planet(), 0)
	assert_true(GameState.spend("parts", BigNum.from_float(30.0)))
	GameState.upgrades["o029_bought"] = 1  # what the 30 Parts paid for, kept in Verdance's slot
	var before := SaveManager.read_dict(CradleMode.profile_path())
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), before))  # the profile write is lost
	_relaunch()
	assert_true(CradleMode.select_world(Homeward.world_of(1)))  # the title's world picker
	assert_false(SaveManager.has_save())
	var kit := float(_kit(1)["parts"])
	gut.p("[o029] F2: Ochre lands with %.2f Parts (want %.2f)" % [_parts(), 7.0 + kit])
	assert_almost_eq(_parts(), 7.0 + kit, 0.001, "the newest receipt, not the stale wallet")
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_eq(int(GameState.upgrades.get("o029_bought", 0)), 1, "the purchase is still owned")
	assert_almost_eq(_parts(), 7.0 + kit, 0.001, "and paid for once")


## O029 F2 x O011 (added 2026-12-20, interaction with Codex's accepted O011/O012 part 1).
## The same sequence as F2, but the first landing's checkpoint was cut mid-write, so Ochre's
## slot holds only an unreadable .tmp (O011's torn first arrival). has_save() counts that .tmp,
## so a guard that only asks "no save?" does not run Continue's choice. The picker must still
## prepare Ochre from the newest receipt: 7 Parts + kit, the purchase paid for once.
## FAILS on base, on base + O011 + O012 part 1, and with O029's first diff (the picker refuses
## Ochre); passes with the combined diff in docs/opus/O029.md (needs O011's set_aside_cut_landing).
func test_world_picker_after_a_torn_landing_uses_the_newest_receipt() -> void:
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	var tmp := SaveManager.slot_path(1) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer("torn arrival checkpoint".to_utf8_buffer())  # the app stops mid-write
	f.close()
	assert_true(SaveManager.has_save(1), "the cut .tmp counts as a save (O011)")
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_eq(Homeward.current_planet(), 0)
	assert_true(GameState.spend("parts", BigNum.from_float(30.0)))
	GameState.upgrades["o029_bought"] = 1
	var before := SaveManager.read_dict(CradleMode.profile_path())
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), before))  # the profile write is lost
	_relaunch()
	var picked := CradleMode.select_world(Homeward.world_of(1))
	gut.p("[o029] F2/O011: picker on the torn Ochre returned %s, now on %s with %.2f Parts" % [picked, Homeward.planet_name(Homeward.current_planet()), _parts()])
	assert_true(picked, "the title can still open Ochre")
	var kit := float(_kit(1)["parts"])
	assert_eq(Homeward.current_planet(), 1)
	assert_almost_eq(_parts(), 7.0 + kit, 0.001, "the newest receipt, not the stale wallet")
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_eq(int(GameState.upgrades.get("o029_bought", 0)), 1, "the purchase is still owned")
	assert_almost_eq(_parts(), 7.0 + kit, 0.001, "and paid for once")


## Exposure check (added 2026-12-20). The boot profile on the real title: main_menu._ready calls
## read_continue_save before the world picker, so the picker starts on the newest checkpoint and
## F2 does not happen there, even on base. F2 needs the picker on a profile opened from the
## title's profile list (ProfileSlots/_use -> reload_for_profile, as _relaunch() models) or
## --menu-nosave. This test passes on base and with the fix.
func test_world_picker_on_the_boot_profile_after_title_continue_is_clean() -> void:
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_true(GameState.spend("parts", BigNum.from_float(30.0)))
	GameState.upgrades["o029_bought"] = 1
	var before := SaveManager.read_dict(CradleMode.profile_path())
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), before))
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())  # main_menu._ready
	assert_true(CradleMode.select_world(Homeward.world_of(1)))
	assert_almost_eq(_parts(), 7.0 + float(_kit(1)["parts"]), 0.001, "the title's own Continue already picks the newest receipt")
