extends GutTest
## X018 · X007's one-shot settlement receipt wired into every world-local one-shot Parts reward.
## Each repro: shared campaign Parts are active (a second world exists), checkpoint A, the reward
## pays, checkpoint B (world marker + profile wallet receipt), the main world file is damaged, so
## SaveManager.load_game falls back to the world .bak (A) while the profile's newer wallet (B) wins
## by revision. The world forgot the reward and fires it again.
##   base 6762a034 (+ X007 only): the Parts are paid a second time (O231's duplication).
##   X007 + X018 diff: the Parts are paid once; the reward's world-local half (cubes) is paid again,
##   because the older world lost it too.
## The repro tests fail on base (that is the base column of docs/opus/X018.md); the legacy tests
## pass on both. gut.p lines "[x018] <case>: first=… again=…" carry the measured numbers.
##
## Real code: SaveManager.save_game/load_game (.bak fallback), CradleMode profile, CampaignParts,
## HubPlan.wake (base gift), Goals.complete, field relic reward, HexSalvage.pay (Lumi first clean),
## SphereCrew finder job (test_crew_v6's harness), LumiLevel.add, Contracts.grant_track.

const Parts := preload("res://systems/campaign_parts.gd")
const Relics := preload("res://systems/field_relics.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _prev: Array
var _dirs: Array[String] = []
var _g: SphereGrid
var _t: SphereTerrain


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	SaveManager.finish_write()
	var st := {}
	for key: String in STATE:
		st[key] = GameState.get(key)
	_prev = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile, CradleMode.persist,
		CradleMode.path_override, Loader.active, Homeward.hud_override, st, SaveManager.enabled, Economy.planet["name"]]


func after_each() -> void:
	SaveManager.finish_write()
	for d: String in _dirs:
		SaveManager.dev_dir = d
		_wipe(SaveManager.root_dir())
	_dirs.clear()
	SaveManager.dev_dir = _prev[0]
	SaveManager.profile_slot = _prev[1]
	SaveManager.slot = _prev[2]
	CradleMode.profile = _prev[3]
	CradleMode.persist = _prev[4]
	CradleMode.path_override = _prev[5]
	Loader.active = _prev[6]
	Homeward.hud_override = _prev[7]
	for key: String in STATE:
		GameState.set(key, _prev[8][key])
	SaveManager.enabled = _prev[9]
	Economy.planet["name"] = _prev[10]
	Research.reload()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _use(tag: String) -> void:
	var d := "test_opus_x018_%s_%d" % [tag, OS.get_process_id()]
	if d not in _dirs:
		_dirs.append(d)
	SaveManager.dev_dir = d
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.persist = true
	CradleMode.path_override = ""
	Loader.active = false


func _fresh(tag: String) -> void:
	_use(tag)
	_wipe(SaveManager.root_dir())
	_use(tag)
	GameState._income_log = []
	GameState._crew_sales = []
	CradleMode.reload_for_profile()
	GameState.new_game()


## Verdance (slot 0) with the shared Parts wallet active: a second world (Ochre) exists.
func _shared(tag: String) -> void:
	_fresh(tag)
	GameState.add_currency("parts", BigNum.from_float(20.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_true(Parts._active(), "fixture: shared campaign Parts are active on Verdance")


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _damage_slot() -> void:
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f = null


## Checkpoint A, pay(), checkpoint B, world falls back to A, pay() again (the world forgot it).
## `after_load` rebuilds any node state from the loaded world (the game does it on world entry).
## Returns the Parts and cubes of the first and the repeated payout.
func _rollback(tag: String, pay: Callable, after_load: Callable = Callable()) -> Dictionary:
	assert_true(SaveManager.save_game(false))  # checkpoint A (main), before the reward
	var p0 := _parts()
	var c0 := _cubes()
	pay.call()
	var p1 := _parts()
	var c1 := _cubes()
	assert_true(SaveManager.save_game(false))  # checkpoint B: A becomes slot .bak
	_damage_slot()
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game(), "the world falls back to checkpoint A")
	if after_load.is_valid():
		after_load.call()
	var p2 := _parts()
	var c2 := _cubes()
	pay.call()
	var out := {"first": p1 - p0, "again": _parts() - p2, "wallet": p2 - p0, "cubes_first": c1 - c0,
		"cubes_again": _cubes() - c2, "cubes_after_load": c2 - c0, "total": _parts() - p0}
	gut.p("[x018] %s: first=%.0f wallet_after_load=%.0f again=%.0f total=%.0f | cubes first=%.0f after_load=%.0f again=%.0f" % [
		tag, out.first, out.wallet, out.again, out.total, out.cubes_first, out.cubes_after_load, out.cubes_again])
	return out


func _pays_once(r: Dictionary, what: String) -> void:
	assert_gt(r.first, 0.0, what + ": the reward pays Parts")
	assert_eq(r.wallet, r.first, what + ": the newer shared wallet (with the reward) is restored")
	assert_eq(r.again, 0.0, what + ": the rolled-back world does not pay the same Parts again")
	assert_eq(r.total, r.first, what + ": paid once")


# --- Base gifts (planets.json "gift": 100-400 Parts) ---------------------------------------------

func _gift_site() -> int:
	for i: int in 40:
		var e: Dictionary = HubPlan.entry("verdance", i)
		var gift: Variant = e.get("gift", null)
		if gift is Dictionary and float(gift.get("parts", 0.0)) > 0.0 and not (gift as Dictionary).has("research"):
			return i
	return -1


func test_base_gift_after_world_backup_pays_once() -> void:
	_shared("gift")
	var site := _gift_site()
	assert_gte(site, 0, "fixture: a Verdance base with a Parts gift")
	var r := _rollback("base gift site %d" % site, func() -> void: HubPlan.wake("verdance", site))
	_pays_once(r, "base gift")
	assert_true(HubPlan.woken(site), "the base is woken again in the older world")


# --- Goals with Parts (goals.json reward {cubes, parts}) -----------------------------------------

func test_goal_reward_pays_parts_once_and_its_cubes_with_the_world() -> void:
	_shared("goal")
	var g := Goals.new()
	add_child_autofree(g)
	var i := -1
	for k: int in g.chain.size():
		var rw: Dictionary = g.reward_of(k)
		if float(rw.get("parts", 0.0)) > 0.0 and float(rw.get("cubes", 0.0)) > 0.0:
			i = k
			break
	assert_gte(i, 0, "fixture: a goal paying cubes and Parts")
	var r := _rollback("goal %s" % g.chain[i]["id"], func() -> void: g.complete(i), func() -> void: g.load_chain())
	_pays_once(r, "goal")
	assert_gt(r.cubes_first, 0.0)
	assert_eq(r.cubes_after_load, 0.0, "the world's cubes rolled back with the world")
	assert_eq(r.cubes_again, r.cubes_first, "so the goal's cubes are paid again: once per timeline")


# --- Night ferry fare box (30 Parts, Codex key in world flags) ----------------------------------

func test_relic_fare_box_after_world_backup_pays_once() -> void:
	_shared("relic")
	var r := _rollback("relic fare", func() -> void: Relics.reward("fare"))
	_pays_once(r, "fare box")
	assert_eq(r.first, 30.0)


# --- Lumi first-clean hex salvage (orbit.hexes_paid) --------------------------------------------

## What on_hex_clean does for Lumi's first clean of hex `h` (by_lumi, first): mark, then salvage.
func _lumi_first_clean(h: int) -> void:
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	if paid.has(str(h)):
		return
	paid[str(h)] = true
	GameState.orbit["hexes_paid"] = paid
	# The diff's pay(hid), or base's pay() (dynamic call: this file runs on base too).
	var s: Script = load("res://systems/hex_salvage.gd")
	if _keyed_salvage(s):
		s.call("pay", h)
	else:
		s.call("pay")


func _keyed_salvage(s: Script) -> bool:
	for m: Dictionary in s.get_script_method_list():
		if m.name == "pay":
			return m.args.size() > 0
	return false


func test_lumi_hex_salvage_after_world_backup_pays_once() -> void:
	_shared("hex")
	var r := _rollback("lumi hex salvage x3", func() -> void:
		for h: int in [101, 102, 103]:
			_lumi_first_clean(h))
	_pays_once(r, "hex salvage")
	assert_eq(r.first, 3.0 * floorf(HexSalvage.per_hex()), "fixture: whole Parts per hex")


# --- Parts Finder (SphereCrew.searched) ----------------------------------------------------------

var _crew: SphereCrew


func _crew_world() -> void:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	_crew.hub_cell = 100
	_crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	_crew.focus = lumi


func _run(seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		_crew.tick(dt)


func test_parts_finder_after_world_backup_pays_once() -> void:
	_shared("finder")
	_crew_world()
	_crew.spawn("finder", 0, 100)
	# The world carries the crew (the game's persist step); a load rebuilds it from that copy.
	GameState.world["x018_crew"] = JSON.parse_string(JSON.stringify(_crew.to_dict()))
	var r := _rollback("parts finder", func() -> void:
		_run(22.0)
		GameState.world["x018_crew"] = JSON.parse_string(JSON.stringify(_crew.to_dict())),
		func() -> void:
			_crew.from_dict(GameState.world["x018_crew"])
			assert_eq(_crew.searched.size(), 0, "the older world has no searched cell"))
	_pays_once(r, "finder")
	assert_eq(_crew.searched.size(), 1, "the finder searched the same cell again")


# --- Lumi level rewards (flags.lumi) --------------------------------------------------------------

func test_lumi_level_parts_after_world_backup_pay_once() -> void:
	_shared("lumi")
	var ll := LumiLevel.new()
	autofree(ll)
	var r := _rollback("lumi levels 1->6", func() -> void: ll.add("test", LumiLevel.total_to(6) - int(LumiLevel.state().get("total", 0))))
	assert_eq(LumiLevel.level(), 6, "the older world levels Lumi again")
	_pays_once(r, "lumi level")
	assert_eq(r.cubes_again, r.cubes_first, "the level's cubes are paid again with the world that lost them")


# --- Requests reward track (flags.contracts.track_done) -----------------------------------------

func test_requests_track_part_after_world_backup_pays_once() -> void:
	_shared("track")
	var c: Contracts = autofree(Contracts.new())
	var r := _rollback("requests track 0->7", func() -> void:
		var st := Contracts.state()
		st["done_total"] = 7
		c.grant_track(st))
	_pays_once(r, "requests track")
	assert_eq(r.first, RobotParts.value(3))


# --- Controls / legacy ----------------------------------------------------------------------------

func test_lone_world_rolls_flag_and_parts_back_together() -> void:
	# No second world: Parts are world money, the .bak loses both the gift and its Parts, the
	# repeated wake pays them once. No receipt book is written anywhere.
	_fresh("lone")
	assert_false(Parts._active())
	var site := _gift_site()
	var r := _rollback("lone world gift", func() -> void: HubPlan.wake("verdance", site))
	assert_gt(r.first, 0.0)
	assert_eq(r.wallet, 0.0, "the gift's Parts rolled back with the world")
	assert_eq(r.again, r.first, "and are paid again: once per timeline")
	assert_false(GameState.flags.has("settled"), "no receipt book in the world")
	assert_false(CradleMode.profile.has("settled") and (CradleMode.profile["settled"] as Dictionary).keys().any(
		func(id: String) -> bool: return id.begins_with("once:")), "no one-shot receipt in the profile")


func test_shared_wallet_without_receipts_loads_and_pays_as_before() -> void:
	# A world written before the diff (no receipt book) under a profile with none either: nothing is
	# settled on load and a reward pays exactly as on base.
	_shared("legacy")
	GameState.flags.erase("settled")
	CradleMode.profile.erase("settled")
	assert_true(SaveManager.save_game(false))
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_false(GameState.flags.has("settled"), "load adds no book")
	var p0 := _parts()
	Relics.reward("fare")
	assert_eq(_parts() - p0, 30.0, "the reward pays as on base")
	_lumi_first_clean(200)
	assert_eq(_parts() - p0, 30.0 + floorf(HexSalvage.per_hex()))
