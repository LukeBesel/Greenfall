extends GutTest
## O090 (docs/opus/O090.md): equipment and paint entitlement across worlds.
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


# --- Measurement -----------------------------------------------------------------------------

## Every reader a worn item can change. Robot stats for every type.
func _stat_ids() -> Array[String]:
	var ids: Array[String] = ["junk_part_chance", "cube_value_mult", "plant_growth", "streak_grace",
		"research_speed", "move_speed", "scoop_width", "scoop_reach"]
	for t: String in Economy.robot_order:
		ids.append(t + ".work_rate")
		ids.append(t + ".speed")
	return ids


func _measure() -> Dictionary:
	var out := {}
	for id: String in _stat_ids():
		out[id] = Economy.stat(id)
		out["mult:" + id] = Designs.mult(id)
	for t: String in Economy.robot_order:
		out["kind_speed:" + t] = SphereRobotKinds.stat_speed(t, 0)
	for rid: String in Research.ids().slice(0, 1):
		out["research_s:" + rid] = Research.duration(rid)
	return out


## The same readers with every cosmetic bonus off (the "looks only" switch).
func _neutral() -> Dictionary:
	var was: Variant = GameState.flags.get("designs_looks_only")
	GameState.flags["designs_looks_only"] = true
	var n := _measure()
	if was == null:
		GameState.flags.erase("designs_looks_only")
	else:
		GameState.flags["designs_looks_only"] = was
	return n


## Independent ledger: what the worn kit should multiply each stat by.
func _factor(stat_id: String, kit: Dictionary) -> float:
	if kit.looks_only:
		return 1.0
	var f := 1.0
	var buff: Array = DESIGN_BUFF[kit.design]
	var s: String = buff[0]
	if s == stat_id or (s.begins_with("*.") and stat_id.ends_with(s.substr(1))):
		f *= 1.0 + float(buff[1])
	if kit.pet >= 0 and PET_STAT[kit.pet] == stat_id:
		f *= PET_MULT
	if stat_id.ends_with(".speed") and str(kit.themes.get(stat_id.get_slice(".", 0), "")) != "":
		f *= THEME_MULT
	return f


func _expect(neutral: Dictionary, kit: Dictionary) -> Dictionary:
	var out := {}
	for id: String in _stat_ids():
		out[id] = neutral[id] * _factor(id, kit)
		var d := 1.0
		if not kit.looks_only:
			var buff: Array = DESIGN_BUFF[kit.design]
			var s: String = buff[0]
			if s == id or (s.begins_with("*.") and id.ends_with(s.substr(1))):
				d = 1.0 + float(buff[1])
		out["mult:" + id] = d
	for t: String in Economy.robot_order:
		out["kind_speed:" + t] = neutral["kind_speed:" + t] * _factor(t + ".speed", kit)
	for k: String in neutral:
		if k.begins_with("research_s:"):
			out[k] = neutral[k] / _factor("research_speed", kit)
	return out


## The kit as the save says it is worn (only entitled items count).
func _kit() -> Dictionary:
	var themes := {}
	for t: String in Economy.robot_order:
		themes[t] = RobotDesign.theme_for(t)
	return {"design": Designs.current(), "looks_only": Designs.looks_only(), "pet": Cat.chosen(), "themes": themes}


func _diff(label: String, got: Dictionary, want: Dictionary) -> int:
	var bad := 0
	for k: String in want:
		var g: float = float(got[k])
		var w: float = float(want[k])
		if absf(g - w) > maxf(1e-9, absf(w) * 1e-12):
			bad += 1
			if bad <= 3:
				fail_test("%s: %s = %.12f, ledger %.12f" % [label, k, g, w])
	return bad


## Ownership snapshot for "no unearned variant" checks.
func _owned() -> Dictionary:
	var pets := []
	for i: int in Cat.NAMES.size():
		if Cat.owned(i):
			pets.append(i)
	var designs := []
	for id: String in Designs.ids():
		if Designs.is_unlocked(id):
			designs.append(id)
	var swatches := []
	for s: Dictionary in LumiStyle.swatches():
		if LumiStyle.swatch_unlocked(str(s["id"])):
			swatches.append(str(s["id"]))
	var ship := []
	for slot: String in ShipStyle.SLOTS:
		for it: Dictionary in ShipStyle.items(slot):
			if ShipStyle.unlocked(slot, str(it["id"])):
				ship.append(slot + ":" + str(it["id"]))
	var glim := []
	for slot: String in Glim.SLOTS:
		for it: Dictionary in Glim.looks(slot):
			if Glim.look_unlocked(slot, str(it["id"])):
				glim.append(slot + ":" + str(it["id"]))
	return {"pets": pets, "designs": designs, "swatches": swatches, "ship": ship, "glim": glim,
		"themes_ok": Designs.ids().filter(func(id: String) -> bool: return RobotDesign.theme_unlocked(id)),
		"glows_ok": RobotDesign.GLOWS.map(func(g: Array) -> String: return str(g[0])).filter(
			func(g: String) -> bool: return RobotDesign.glow_unlocked(g))}


func _no_dupes(label: String, arr: Variant) -> void:
	if not arr is Array:
		return
	var seen := {}
	for v: Variant in arr:
		assert_false(seen.has(v), "%s holds %s twice" % [label, str(v)])
		seen[v] = true


func _receipts_unique() -> void:
	for key: String in ["skins_unlocked", "style_bought", "style_earned", "pet_friends"]:
		_no_dupes(key, GameState.flags.get(key))
	_no_dupes("ship_style.owned", ShipStyle.st().get("owned"))
	_no_dupes("glim.owned", Glim.st().get("owned"))


# --- One random equip step (only production setters) --------------------------------------------

func _random_step() -> String:
	var designs := Designs.ids()
	match _rng.randi() % 7:
		0:
			var id: String = designs[_rng.randi() % designs.size()]
			Designs.select(id)
			return "select " + id
		1:
			var id: String = designs[_rng.randi() % designs.size()]
			LumiStyle.wear_preset(id)
			return "wear_preset " + id
		2:
			var s := LumiStyle.randomized(_rng, LumiStyle.preset(designs[_rng.randi() % designs.size()]))
			LumiStyle.set_current(s)
			return "set_current " + str(s["bonus"])
		3:
			var on := _rng.randf() < 0.5
			Designs.set_looks_only(on)
			return "looks_only %s" % on
		4:
			var pet := _rng.randi_range(-1, Cat.NAMES.size() - 1)
			Cat.select(pet)
			return "pet %d" % pet
		5:
			var t: String = Economy.robot_order[_rng.randi() % Economy.robot_order.size()]
			var choices: Array = [""] + designs
			var id: String = choices[_rng.randi() % choices.size()]
			RobotDesign.set_theme(null, t, id)
			return "theme %s %s" % [t, id]
		_:
			var t: String = Economy.robot_order[_rng.randi() % Economy.robot_order.size()]
			var g: String = ["", "cyan", "mint", "amber", "rose", "violet", "white"][_rng.randi() % 7]
			RobotDesign.set_field(null, t, "glow", g)
			return "glow %s %s" % [t, g]


func _unlock_everything_legitimately() -> void:
	GameState.flags["locker_owned"] = true
	GameState.flags["skins_unlocked"] = Designs.ids().duplicate()
	GameState.flags["pet_friends"] = Cat.NAMES.duplicate()


# --- Tests -----------------------------------------------------------------------------------

func test_six_hundred_equip_cycles_never_stack_a_bonus() -> void:
	_unlock_everything_legitimately()
	var neutral := _neutral()
	var start_kit := _kit()
	var start := _measure()
	assert_eq(_diff("start", start, _expect(neutral, start_kit)), 0)
	var bad := 0
	var trace: Array[String] = []
	for i: int in 600:
		trace.append(_random_step())
		bad += _diff("step %d (%s)" % [i, trace[-1]], _measure(), _expect(neutral, _kit()))
		if bad > 0:
			break
	assert_eq(bad, 0, "every reading equals neutral x ledger after each of 600 seeded steps")
	# Back to the starting kit: every value is bit-for-bit the first reading.
	Designs.set_looks_only(false)
	LumiStyle.wear_preset(start_kit.design)
	Cat.select(start_kit.pet)
	for t: String in Economy.robot_order:
		RobotDesign.set_theme(null, t, str(start_kit.themes[t]))
	assert_eq(_measure(), start, "the original kit reads exactly the original values")
	assert_eq(_neutral(), neutral, "the neutral readings never drifted")
	_receipts_unique()
	gut.p("O090 cycle trace head: %s" % str(trace.slice(0, 12)))


func test_a_hundred_identical_equips_change_nothing() -> void:
	_unlock_everything_legitimately()
	Designs.select("patch")
	Cat.select(1)
	RobotDesign.set_theme(null, Economy.robot_order[0], "bolt")
	var once := _measure()
	for i: int in 100:
		Designs.select("patch")
		LumiStyle.wear_preset("patch")
		Cat.select(1)
		RobotDesign.set_theme(null, Economy.robot_order[0], "bolt")
		Designs.check_unlocks(true)
		LumiStyle.remember_earned()
		Glim.remember_designs()
	assert_eq(_measure(), once, "re-wearing the same kit 100 times is idempotent")
	_receipts_unique()


func test_locked_variants_are_refused_and_change_no_reading() -> void:
	GameState.flags["locker_owned"] = true
	GameState.currencies = {"parts": BigNum.from_float(10.0), "cubes": BigNum.from_float(10.0)}
	var before_owned := _owned()
	var before := _measure()
	var flags := GameState.flags.duplicate(true)
	var t: String = Economy.robot_order[0]
	for id: String in Designs.ids():
		if id == Designs.DEFAULT:
			continue
		assert_false(Designs.select(id), "locked design " + id)
		assert_false(LumiStyle.wear_preset(id), "locked preset " + id)
		assert_false(RobotDesign.set_theme(null, t, id), "locked crew theme " + id)
		LumiStyle.set_current(LumiStyle.preset(id))
		assert_eq(Designs.current(), Designs.DEFAULT, "a custom look cannot carry a locked bonus " + id)
	for g: Array in RobotDesign.GLOWS:
		if str(g[0]) != "cyan":
			assert_false(RobotDesign.set_field(null, t, "glow", str(g[0])), "locked glow " + str(g[0]))
	for i: int in Cat.NAMES.size():
		Cat.select(i)
		assert_eq(Cat.chosen(), -1, "a stranger's pet cannot be walked (%d)" % i)
	assert_false(ShipStyle.wear("paints", "moss"), "tier 2 paint at tier 1")
	assert_false(ShipStyle.buy("paints", "coral"), "150 Parts paint with 10")
	assert_false(LumiStyle.buy("swatch", "midnight"), "40 Parts swatch with 10")
	assert_false(Glim.wear("shells", "moss"), "Juno is not found yet")
	assert_false(RobotDesign.set_field(null, t, "livery", "livery_neon"), "unowned contract livery")
	assert_eq(GameState.get_currency("parts").to_float(), 10.0, "no failed purchase charged")
	assert_eq(_owned(), before_owned, "no variant became available")
	var after := _measure()
	assert_eq(after, before, "no reading changed")
	# set_current wrote a (default-bonus) custom style. Nothing else may differ.
	var changed := []
	for k: String in GameState.flags:
		if k == "lumi_style" or k == "patch_skin" or str(GameState.flags[k]) == str(flags.get(k)):
			continue
		# Readers create empty buckets on first look (Contracts.owned -> shop_owned: []).
		var v: Variant = GameState.flags[k]
		if not flags.has(k) and (v is Array or v is Dictionary) and v.is_empty():
			continue
		changed.append(k)
	assert_eq(changed, [], "only the worn look changed")


func test_paid_variants_charge_once_over_repeated_buy_and_wear_cycles() -> void:
	GameState.flags["locker_owned"] = true
	Glim.set_found(true)
	GameState.currencies = {"parts": BigNum.from_float(1000.0), "cubes": BigNum.from_float(1000.0)}
	GameState.stats["hexes_cleaned"] = 600
	var ledger := 1000.0
	var buys := [["lumi", "swatch", "midnight", 40.0], ["lumi", "swatch", "copper", 60.0], ["lumi", "", "advanced_picker", 80.0],
		["ship", "paints", "coral", 150.0], ["ship", "glows", "violet", 200.0], ["glim", "glows", "violet", 40.0]]
	for rnd: int in 5:
		for b: Array in buys:
			var ok: bool
			match str(b[0]):
				"lumi":
					ok = LumiStyle.buy(b[1], b[2])
				"ship":
					ok = ShipStyle.buy(b[1], b[2])
				_:
					ok = Glim.buy_look(b[1], b[2])
			assert_eq(ok, rnd == 0, "%s %s:%s pays only once (round %d)" % [b[0], b[1], b[2], rnd])
			if ok:
				ledger -= float(b[3])
		assert_true(ShipStyle.wear("paints", "coral"))
		assert_true(ShipStyle.wear("paints", "pearl"))
		assert_true(Glim.wear("glows", "violet"))
		assert_true(Glim.wear("glows", "matched"))
	assert_almost_eq(GameState.get_currency("parts").to_float(), ledger, 1e-9, "Parts = 1000 - each price once")
	_receipts_unique()


func test_travel_reload_and_profile_switch_keep_exact_bonuses_and_no_unearned_variant() -> void:
	# Earn a real kit on Verdance with production calls.
	YardBuilds.mark_built("locker")
	GameState.flags["locker_owned"] = true
	GameState.stats["robots_built"] = 15
	assert_eq(Designs.check_unlocks(true), ["bolt"] as Array[String])
	GameState.add_currency("parts", BigNum.from_float(100.0))
	var parts_before := GameState.get_currency("parts").to_float()
	assert_true(LumiStyle.buy("swatch", "midnight"))
	assert_almost_eq(GameState.get_currency("parts").to_float(), parts_before - 40.0, 1e-9)
	assert_true(Cat.befriend(0))
	Cat.select(0)
	var crew: String = Economy.robot_order[0]
	assert_true(RobotDesign.set_theme(null, crew, "bolt"))
	assert_true(LumiStyle.wear_preset("bolt"))
	var earned := _owned()
	var neutral := _neutral()
	var verdance_kit := _kit()
	var verdance := _measure()
	assert_eq(_diff("verdance", verdance, _expect(neutral, verdance_kit)), 0)
	assert_true(SaveManager.save_game(false))
	var trace: Array[String] = []
	for trip: int in 6:
		var dest := 1 if trip % 2 == 0 else 0
		assert_true(Homeward.travel_to_planet(dest, null), "flight %d to planet %d" % [trip, dest])
		assert_eq(_owned(), earned, "trip %d: the same entitlement on planet %d" % [trip, dest])
		_receipts_unique()
		# Each planet's neutral can differ (hubs, research). The ledger factor cannot.
		var here := _neutral()
		assert_eq(_diff("trip %d arrival" % trip, _measure(), _expect(here, _kit())), 0)
		for i: int in 40:
			trace.append(_random_step())
		assert_eq(_diff("trip %d after cycles" % trip, _measure(), _expect(here, _kit())), 0)
		assert_eq(_owned(), earned, "trip %d: cycling equips unlocked nothing" % trip)
		# Reload this world from disk (Continue) twice.
		assert_true(SaveManager.save_game(false))
		var kit := _kit()
		for n: int in 2:
			_use(1)
			assert_eq(_kit(), kit, "trip %d reload %d keeps the worn kit" % [trip, n])
			assert_eq(_diff("trip %d reload %d" % [trip, n], _measure(), _expect(_neutral(), kit)), 0)
			assert_eq(_owned(), earned, "trip %d reload %d: no new variant" % [trip, n])
	assert_eq(LumiStyle.bought(), ["swatch:midnight"], "one receipt after six flights")
	# Another profile in the same process inherits nothing.
	_use(2)
	var fresh := _owned()
	assert_eq(fresh["designs"], ["aurora"], "profile 2 has only the default design")
	assert_eq(fresh["pets"], [], "profile 2 has no pet")
	assert_false("midnight" in fresh["swatches"], "profile 2 did not buy midnight")
	assert_eq(_kit()["pet"], -1)
	assert_eq(_diff("profile 2", _measure(), _expect(_neutral(), _kit())), 0)
	_use(1)
	assert_eq(_owned(), earned, "profile 1 back intact")
	gut.p("O090 travel cycle trace head: %s" % str(trace.slice(0, 12)))


## Records the cumulative first-clear index of each exploration paint.
## Base: flags.paint_search is per world, so the 3/14/40 schedule restarts on
## each new planet (copper 3, midnight 16, rosegold 27 with 13 clears on
## Verdance). Bounded: never a duplicate, never more than three.
func test_exploration_paints_are_found_at_most_once_across_worlds() -> void:
	YardBuilds.mark_built("locker")
	GameState.flags["locker_owned"] = true
	var found: Array[String] = []
	var at: Array[int] = []
	var clears := 0
	for i: int in 13:  # first clears 1..13 on Verdance: copper at 3
		clears += 1
		var p := LumiStyle.find_paint()
		if p != "":
			found.append(p)
			at.append(clears)
	assert_eq(found, ["copper"] as Array[String])
	assert_true(SaveManager.save_game(false))
	for trip: int in 4:
		var dest := 1 if trip % 2 == 0 else 0
		assert_true(Homeward.travel_to_planet(dest, null))
		for i: int in 60:
			clears += 1
			var p := LumiStyle.find_paint()
			if p != "":
				found.append(p)
				at.append(clears)
		assert_true(SaveManager.save_game(false))
	_no_dupes("found paints", found)
	assert_true(found.size() <= 3, "three exploration paints exist: %s" % str(found))
	_no_dupes("style_earned", GameState.flags.get("style_earned"))
	assert_false(LumiStyle.buy("swatch", "copper"), "a found paint is never sold again")
	gut.p("O090 paints found in order: %s at cumulative first clears %s" % [str(found), str(at)])
