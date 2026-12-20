extends GutTest
## O083: post-Verdance unlock graph for Magnetizer (magnet_arm), Auto Bale (auto_compactor)
## and Auto Collect (auto_collect), on the real Economy / Research / Homeward / CradleMode /
## SaveManager code, through real flights (Homeward.travel_to_planet) in an isolated profile
## folder. Covers: the pure state graph, first landing, early return, repeat flights, a
## save/load round trip on each side, and migrated (pre-gate) saves that already own the gear.

const IDS := ["magnet_arm", "auto_compactor", "auto_collect"]
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
## Lumi's travelling prerequisites for the whole chain (Chest 6 + Baler for Auto Bale,
## Scoop Width 3 + Lift 2 for the Magnetizer).
const PREREQ := {"baler": 1, "lift_strength": 2, "compartment_size": 6, "scoop_width": 3}

var _state: Dictionary
var _previous: Array


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_083_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var dir := SaveManager.profile_dir(1)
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
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _verdance_ready(research: bool, hub_level: int) -> void:
	for id: String in PREREQ:
		GameState.upgrades[id] = int(PREREQ[id])
	GameState.world["hub_level"] = hub_level
	if research:
		Research.grant("auto_baler")
	GameState.currencies.cubes = BigNum.from_float(1.0e6)


## Independent oracle from the design: open once Lumi has landed on Ochre (any later
## planet or an Ochre record), then the upgrade's own requirements.
func _oracle(id: String, landed: bool) -> bool:
	if not landed:
		return false
	var u: Dictionary = Economy.upgrade_defs[id]
	for rid: String in u.get("requires", {}):
		if GameState.level_of(rid) < int(u["requires"][rid]):
			return false
	if str(u.get("requires_research", "")) != "" and not Research.has(str(u["requires_research"])):
		return false
	var mb := int(u.get("min_base_level", 0))
	if mb > 0 and Frontiers.bases_at_level(mb) == 0:
		return false
	return true


func test_state_graph_matches_oracle() -> void:
	# planet record layouts: verdance alone, verdance + ochre record, standing on planets 1..4
	CradleMode.persist = false
	var rows := 0
	var bad: Array = []
	for layout: int in 6:
		for research: bool in [false, true]:
			for hub: int in [1, 2]:
				for owned: Array in [[], ["auto_compactor"], ["magnet_arm"], ["auto_compactor", "magnet_arm"]]:
					CradleMode.profile = CradleMode.default_profile()
					GameState.new_game()
					Research.reload()
					if layout >= 1:
						Homeward.make_planet_world(1)
					for k: int in range(2, layout):
						Homeward.make_planet_world(k)
					if layout >= 2:
						CradleMode.profile["current"] = CradleMode.worlds().size() - 1
					_verdance_ready(research, hub)
					for o: String in owned:
						GameState.upgrades[o] = 1
					var landed := layout >= 1
					for id: String in IDS:
						rows += 1
						var got: bool = Economy.is_unlocked(id) and not Economy.is_maxed(id)
						var want: bool = _oracle(id, landed) and not Economy.is_maxed(id)
						if got != want:
							bad.append([layout, research, hub, owned, id, got, want, Economy.lock_reason(id)])
						if not landed:
							assert_eq(Economy.lock_reason(id), tr("Land on Ochre"))
							assert_eq(Economy.available_levels(id), GameState.level_of(id), "Buy Max stays at the owned level")
	gut.p("O083 graph rows=%d mismatches=%d %s" % [rows, bad.size(), str(bad.slice(0, 5))])
	assert_eq(bad.size(), 0)
	assert_eq(rows, 6 * 2 * 2 * 4 * 3)


func test_first_landing_early_return_and_repeat_flight() -> void:
	_verdance_ready(true, 3)
	for id: String in IDS:
		assert_false(Economy.is_unlocked(id), id + " is shut on Verdance before Ochre")
		assert_eq(Economy.buy_upgrade(id), 0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(Homeward.current_planet(), 1)
	# Ochre: the arrival kit's research tier gives the Auto-Baler project; Chest 6 travelled.
	assert_true(Research.has("auto_baler"), "arrival research tier covers auto_baler")
	assert_eq(GameState.level_of("compartment_size"), 6)
	assert_true(Economy.is_unlocked("auto_compactor"), "Auto Bale on landing: " + Economy.lock_reason("auto_compactor"))
	# The Magnetizer waits for a level-2 base on the new planet (fresh hub is level 1).
	var magnet_reason := Economy.lock_reason("magnet_arm")
	gut.p("O083 Ochre landing: magnet_arm lock='%s' auto_collect lock='%s'" % [magnet_reason, Economy.lock_reason("auto_collect")])
	assert_eq(Economy.is_unlocked("magnet_arm"), Frontiers.bases_at_level(2) > 0)
	assert_eq(Economy.buy_upgrade("auto_compactor"), 1)
	assert_true(Pace.automatic_press())
	assert_true(SaveManager.save_game(false))
	# Early return: Verdance (base level 3) now sells the Magnetizer and then Auto Collect.
	assert_true(Homeward.travel_to_planet(0, null))
	assert_eq(Homeward.current_planet(), 0)
	assert_eq(GameState.level_of("auto_compactor"), 1, "Auto Bale travels home")
	assert_true(Economy.is_unlocked("magnet_arm"), Economy.lock_reason("magnet_arm"))
	assert_eq(Economy.buy_upgrade("magnet_arm"), 1)
	assert_true(Economy.is_unlocked("auto_collect"), Economy.lock_reason("auto_collect"))
	assert_eq(Economy.buy_upgrade("auto_collect"), 1)
	assert_true(Pace.auto_collect())
	assert_true(SaveManager.save_game(false))
	# Repeat flight: everything travels, nothing is charged again or doubled.
	var cubes_before := GameState.get_currency("cubes").to_float()
	assert_true(Homeward.travel_to_planet(1, null))
	for id: String in IDS:
		assert_eq(GameState.level_of(id), 1, id + " on Ochre after the second flight")
	assert_true(Pace.auto_collect())
	assert_true(Pace.automatic_press())
	gut.p("O083 Ochre cubes after round trip=%.0f (Verdance had %.0f)" % [GameState.get_currency("cubes").to_float(), cubes_before])
	# Reload the Ochre slot from disk.
	assert_true(SaveManager.save_game(false))
	GameState.new_game()
	assert_true(SaveManager.load_game())
	for id: String in IDS:
		assert_eq(GameState.level_of(id), 1, id + " after reload")


func test_early_return_without_buying_on_ochre() -> void:
	# Verdance never researched the Auto-Baler: Auto Bale stays researchable at home.
	_verdance_ready(false, 2)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(Economy.is_unlocked("auto_compactor"))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_false(Research.has("auto_baler"), "research stays per world")
	var why := Economy.lock_reason("auto_compactor")
	gut.p("O083 early return, Verdance without research: auto_compactor lock='%s'" % why)
	assert_ne(why, tr("Land on Ochre"), "the landing gate is open after the visit")
	gut.p("O083 Verdance auto_baler research status=%s can_start=%s" % [Research.status("auto_baler"), str(Research.can_start("auto_baler"))])
	assert_true(Economy.is_unlocked("magnet_arm"), Economy.lock_reason("magnet_arm"))


func test_migrated_pre_gate_save_keeps_owned_gear() -> void:
	# A Verdance save written before the landing gate, already holding the gear.
	_verdance_ready(true, 3)
	GameState.upgrades["auto_compactor"] = 1
	GameState.upgrades["magnet_arm"] = 2
	GameState.upgrades["auto_collect"] = 1
	assert_true(SaveManager.save_game(false))
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_eq(Homeward.world_of(1), -1)
	assert_true(Pace.automatic_press(), "owned Auto Bale still presses")
	assert_true(Pace.auto_collect(), "owned Auto Collect still collects")
	assert_almost_eq(Economy.stat("magnet_radius"), Economy.base_stat("magnet_radius") + 1.2, 0.001)
	assert_eq(Economy.available_levels("magnet_arm"), 2, "no further level before Ochre")
	assert_eq(Economy.buy_upgrade("magnet_arm"), 0)
	assert_eq(Economy.lock_reason("magnet_arm"), tr("Land on Ochre"))
	# The bench toggle still works on locked-but-owned gear.
	assert_true(Pace.set_auto_collect(false))
	assert_false(Pace.auto_collect())
	assert_true(Pace.set_auto_collect(true))
	# After the first flight the remaining levels open; nothing is lost or refunded.
	var cubes := GameState.get_currency("cubes").to_float()
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(GameState.level_of("magnet_arm"), 2)
	assert_eq(GameState.level_of("auto_collect"), 1)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(Economy.is_unlocked("magnet_arm"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cubes, 0.5, "Verdance wallet unchanged by the round trip")
