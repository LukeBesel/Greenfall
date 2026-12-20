extends GutTest
## O231 · Beetle payout raced against simultaneous cleanup and a save checkpoint.
##
## Real production code: planet/sites/scrap_beetles.gd (_find, _physics_process flight branch,
## _impact, claim), GameState.to_dict/from_dict, SaveManager.write_dict/load_game, the campaign
## Parts receipt (systems/campaign_parts.gd) in an isolated profile folder.
## Fixture parts: the beetle's world is the headless globe of tests/test_scrap_beetles.gd
## (SphereGrid freq 16, empty SiteManager yard), a stub slice with no HUD and no modal, a follow
## SphereCam, and the second toss starts from `_flight = 0` (the aim/scoop/ray readiness gate is
## not driven). A crew/Lumi clean is the first step of SliceOrbit.on_hex_clean:
## globe.cells.set_state(cell, 1). No human play.
##
## Ledger (independent of the wallet): `kills` counts toss impacts that land while the cell is
## still dirty with hits reaching 2 and the cell never paid before. Invariant: Parts delta
## == REWARD x kills on any one timeline, and a payout never happens without such a kill.

const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const Parts := preload("res://systems/campaign_parts.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const DT := 1.0 / 60.0

var _state: Dictionary
var _previous: Array
var bugs: Node3D
var globe: OrbitPlanet
var cell := -1


class Slice extends Node3D:
	var hud = null
	func any_modal_open() -> bool:
		return false


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	GameState.new_game()
	_world()


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	if SaveManager.dev_dir.begins_with("test_opus_231"):
		for n: int in [1, 2]:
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
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


## The headless beetle world, then the first real beetle cell `_find` picks.
func _world() -> void:
	bugs = Beetles.new()
	add_child_autofree(bugs)
	bugs.set_physics_process(false)
	bugs.lumi = Patch.new()
	add_child_autofree(bugs.lumi)
	bugs.lumi.set_physics_process(false)
	bugs.sites = autofree(OrbitSites.new())
	bugs.sites.sm = autofree(SiteManager.new())
	var so: SliceOrbit = autofree(SliceOrbit.new())
	bugs.sites.so = so
	so.w = Slice.new()
	add_child_autofree(so.w)
	so.cam = SphereCam.new()
	add_child_autofree(so.cam)
	so.cam.set_process(false)
	so.cam.set_physics_process(false)
	so.cam.view = "follow"
	globe = autofree(OrbitPlanet.new())
	so.globe = globe
	globe.grid = SphereGrid.for_freq(16)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	var yard := globe.terrain.ground(globe.grid.centers[0])
	bugs.sites.sm.sites.append({"transform": Transform3D(Basis.IDENTITY, yard)})
	cell = _spawn()
	assert_gte(cell, 0, "fixture: a real beetle cell exists")


## Walk Lumi over the globe until the real `_find` shows a beetle; returns its cell or -1.
func _spawn() -> int:
	for i: int in range(0, globe.grid.cell_count(), 31):
		bugs.lumi.global_position = globe.terrain.ground(globe.grid.centers[i])
		bugs._find()
		if bugs.cell >= 0:
			bugs.lumi.global_position = bugs.global_position + bugs.global_basis.z * 8.0
			return bugs.cell
	return -1


## Would the production `_find` show a beetle on exactly `c` with Lumi standing there?
## Other qualifying cells nearby are hidden with temporary flags, removed afterwards.
func _respawn_at(c: int) -> int:
	bugs._clear()
	bugs.lumi.global_position = globe.terrain.ground(globe.grid.centers[c])
	var hidden: Array[String] = []
	for i: int in 12:
		bugs._find()
		if bugs.cell < 0 or bugs.cell == c:
			break
		var k := "scrap_beetle_%d" % bugs.cell
		hidden.append(k)
		GameState.flags[k] = true
		bugs._clear()
	for k: String in hidden:
		GameState.flags.erase(k)
	if bugs.cell == c:
		bugs.lumi.global_position = bugs.global_position + bugs.global_basis.z * 8.0
		return c
	bugs._clear()
	return -1


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## A tin leaves Lumi now (the production toss start, minus the readiness gate).
func _toss() -> void:
	bugs._from = bugs.lumi.global_position
	bugs._flight = 0.0
	bugs._tin.show()


## One physics tick of the real beetle loop; `clean_first` cleans the cell earlier in the same tick.
func _tick(clean_first := false) -> void:
	if clean_first:
		globe.cells.set_state(cell, 1)
	bugs._physics_process(DT)


func _fly_to_impact() -> void:
	for i: int in 120:
		if bugs._flight < 0.0:
			return
		_tick()


func _first_hit() -> void:
	_toss()
	_fly_to_impact()
	assert_eq(bugs.hits, 1)
	assert_eq(bugs.cell, cell)


func test_kill_pays_exactly_once_and_marks_the_cell() -> void:
	var p0 := _parts()
	_first_hit()
	assert_eq(_parts(), p0, "no payout on the first hit")
	_toss()
	_fly_to_impact()
	assert_eq(_parts() - p0, float(Beetles.REWARD))
	assert_true(GameState.flags.has("scrap_beetle_%d" % cell))
	assert_eq(bugs.cell, -1, "beetle gone after the kill")
	for i: int in 60:
		_tick()
	assert_eq(_respawn_at(cell), -1, "a paid cell never shows a beetle again")
	assert_eq(_parts() - p0, float(Beetles.REWARD))


## Cleanup lands while the killing tin is still in the air: the kill never happens, so no reward.
func test_cleanup_during_the_killing_toss_pays_nothing(frac: float = use_parameters([0.0, 0.25, 0.5, 0.9, 0.97])) -> void:
	var p0 := _parts()
	_first_hit()
	_toss()
	while bugs._flight >= 0.0 and bugs._flight < frac:
		_tick()
	assert_true(bugs._flight >= 0.0, "fixture: still in flight at the cleanup")
	_tick(true)
	assert_eq(_parts(), p0, "no kill, no reward")
	assert_false(GameState.flags.has("scrap_beetle_%d" % cell))
	assert_eq(bugs.cell, -1)
	assert_false(bugs._tin.visible, "the tin does not hang in the air")
	for i: int in 60:
		_tick()
	assert_eq(_parts(), p0)
	assert_eq(_respawn_at(cell), -1, "clean cells never respawn")


## Both orders inside the impact tick.
func test_same_tick_cleanup_order() -> void:
	var p0 := _parts()
	_first_hit()
	_toss()
	while bugs._flight >= 0.0 and bugs._flight + DT / Beetles.TOSS_S < 1.0:
		_tick()
	# Cleaner first, then the beetle's tick: denied.
	_tick(true)
	assert_eq(_parts(), p0, "clean before the impact in the same tick: no kill")
	# Fresh beetle on another cell, impact first, then the cleaner in the same tick.
	bugs._clear()
	var other := -1
	for i: int in range(0, globe.grid.cell_count(), 7):
		if i != cell and globe.cells.is_dirty(i) and _respawn_at(i) >= 0:
			other = i
			break
	assert_gte(other, 0, "fixture: a second beetle cell")
	cell = other
	_first_hit()
	_toss()
	_fly_to_impact()
	globe.cells.set_state(cell, 1)
	_tick()
	assert_eq(_parts() - p0, float(Beetles.REWARD), "impact first: exactly one reward")
	assert_true(GameState.flags.has("scrap_beetle_%d" % cell))


func _round_trip() -> void:
	var path := "user://test_opus_231_%d.save" % OS.get_process_id()
	assert_true(SaveManager.write_dict(path, GameState.to_dict()))
	var d := SaveManager.read_save(path)
	GameState.from_dict(SaveManager.migrate(d))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + SaveManager.BACKUP_EXT))


## A save + Continue at every phase of the fight. One timeline, one reward.
func test_save_checkpoint_at_every_phase(phase: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	var p0 := _parts()
	var kills := 0
	if phase == 0:
		_round_trip()
	_first_hit()
	if phase == 1:  # after hit one: Continue forgets the hit count, the beetle is back at 0/2
		_round_trip()
		assert_eq(_respawn_at(cell), cell)
		_first_hit()
	_toss()
	for i: int in 10:
		_tick()
	if phase == 2:  # mid flight of the killing tin
		_round_trip()
		assert_eq(_respawn_at(cell), cell)
		_first_hit()
		_toss()
	_fly_to_impact()
	kills += 1
	if phase == 3:  # right after the reward, cell still dirty
		_round_trip()
	globe.cells.set_state(cell, 1)
	if phase == 4:
		_round_trip()
	for i: int in 30:
		_tick()
	assert_eq(_parts() - p0, float(Beetles.REWARD) * kills)
	assert_true(GameState.flags.has("scrap_beetle_%d" % cell))
	globe.cells.set_state(cell, 0)  # even a re-dirtied cell stays paid
	assert_eq(_respawn_at(cell), -1)


## Background autosave gathers mid flight, the kill lands, the game dies before the next save:
## wallet and flag roll back together, the re-fight pays once.
func test_background_gather_mid_flight_rolls_back_together() -> void:
	var p0 := _parts()
	_first_hit()
	_toss()
	_tick()
	var snap := GameState.to_dict()
	_fly_to_impact()
	assert_eq(_parts() - p0, float(Beetles.REWARD))
	GameState.from_dict(SaveManager.migrate(JSON.parse_string(JSON.stringify(snap))))
	assert_eq(_parts(), p0)
	assert_false(GameState.flags.has("scrap_beetle_%d" % cell))
	assert_eq(_respawn_at(cell), cell)
	_first_hit()
	_toss()
	_fly_to_impact()
	assert_eq(_parts() - p0, float(Beetles.REWARD))


## Campaign Parts are profile-wide once a second world exists. The world file and the profile
## receipt are separate files. When the newest world file is unreadable, load_game falls back
## to the world's .bak while the profile receipt keeps the newer balance (by revision).
## Records the outcome: the beetle (a world flag) comes back and pays again.
func test_campaign_receipt_newer_than_world_backup() -> void:
	SaveManager.dev_dir = "test_opus_231_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	GameState.add_currency("parts", BigNum.from_float(20.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_true(Parts._active(), "fixture: shared campaign Parts are active on Verdance")
	assert_true(SaveManager.save_game(false))  # checkpoint A (no kill)
	var p0 := _parts()
	_first_hit()
	_toss()
	_fly_to_impact()
	assert_eq(_parts() - p0, float(Beetles.REWARD))
	assert_true(SaveManager.save_game(false))  # checkpoint B: world + profile receipt, flag set
	var rev_b := int(Parts.receipt(CradleMode.profile).get("rev", 0))
	# Main world file unreadable (O012 class): load_game uses the .bak (checkpoint A).
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f.close()
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game())
	var flag_back := GameState.flags.has("scrap_beetle_%d" % cell)
	var parts_back := _parts()
	gut.p("[O231] after .bak fallback: flag=%s parts=%.2f (A=%.2f, B=%.2f) profile rev=%d" % [flag_back, parts_back, p0, p0 + Beetles.REWARD, rev_b])
	assert_false(flag_back, "world rolled back to A")
	assert_eq(parts_back, p0 + Beetles.REWARD, "profile receipt B wins by revision")
	# The same beetle is there again and pays again.
	assert_eq(_respawn_at(cell), cell)
	_first_hit()
	_toss()
	_fly_to_impact()
	gut.p("[O231] second kill of the same beetle: parts=%.2f, ledger kills=1 (one per cell) expects %.2f" % [_parts(), p0 + Beetles.REWARD])
	assert_eq(_parts(), p0 + 2.0 * Beetles.REWARD, "RECORDED: one beetle paid twice after a .bak fallback")
