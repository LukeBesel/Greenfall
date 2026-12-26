extends GutTest
## Saves that older builds really wrote (tests/fixtures/old_saves/real, one folder per case: v1117_verdance is
## the build of 17 November on Verdance; _flat_ ones are from before the round world). Each opens the way the
## title's Continue opens it, and nothing the player owned in the file may be missing or smaller afterwards.
## The story goes on at the step named in STEPS. Everything is in a scratch folder (SaveManager.dev_dir).

const DIR: String = "res://tests/fixtures/old_saves/real/"
const DEV: String = "old_real_test"

## Case -> the story step today's game goes on with.
const STEPS: Dictionary = {"v1107_flat_verdance": "glim", "v1107b_flat_oldtown": "glim", "v1117_verdance": "power", "v1111_verdance": "hub_fly_4", "v1117_verdance_crew": "hub_fly_3", "v1208_verdance": "hub_fly_3",
	"v1223a_tidewell": "tw_dredger", "v1223e_ochre": "ochre_sam_1", "v1223e_rime": "hub_wake_2"}

## Flags older builds kept that today's game ends on purpose (planting, the ledger story).
const DROPPED_FLAGS: Array[String] = ["press_hopper", "ledger_act", "ledger_resolved", "ledger_relay_hub", "ledger_coupons", "rocket_ready_unix"]

var _keep: Array
var _planet: String
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
	_state = GameState.to_dict()
	_planet = PlanetCfg.current


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = DEV
	_wipe(SaveManager.root_dir())
	_wipe(SaveManager.old_flat_root())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	await _close()
	SaveManager.enabled = false
	_wipe(SaveManager.root_dir())
	_wipe(SaveManager.old_flat_root())


func after_all() -> void:
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_state)
	PlanetCfg.current = _planet
	PlanetWords.apply()
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


## The title's Continue: folders of older layouts are moved or copied over, then the current world opens.
func _continue() -> bool:
	SaveManager.enabled = true
	SaveManager.migrate_to_profiles(SaveManager.root_dir())
	SaveManager.import_flat_tree(SaveManager.old_flat_root(), SaveManager.root_dir())
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	if not CradleMode.select_world(CradleMode.current_index()):
		return false
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get("objectives") == null or SaveManager.loading()) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	# The world's last building steps too: a world closed in the middle of them leaves them waiting for
	# ever, and Godot crashes when the program closes.
	while BuildBudget.active() and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for i: int in 10:
		await get_tree().physics_frame
	return true


func _now() -> Dictionary:
	get_tree().call_group("persist", "persist_save")
	return GameState.to_dict()


func _step() -> String:
	var o: Objectives = _world.get("objectives")
	return str(o.chain[o.step].get("id", "")) if o.step < o.chain.size() else "(done)"


func _at(d: Dictionary, path: String) -> Variant:
	var v: Variant = d
	for k: String in path.split("/"):
		if not (v is Dictionary) or not (v as Dictionary).has(k):
			return null
		v = v[k]
	return v


## Everything in `was` is in `now`, no number smaller, no list entry gone.
func _held(was: Variant, now: Variant, path: String, out: Array[String]) -> void:
	if was is Dictionary:
		if not (now is Dictionary):
			out.append("%s is gone" % path)
			return
		for k: Variant in was:
			if not (now as Dictionary).has(k):
				out.append("%s/%s is gone (%s)" % [path, k, str(was[k]).left(60)])
			else:
				_held(was[k], now[k], "%s/%s" % [path, k], out)
	elif was is Array:
		if not (now is Array):
			out.append("%s is gone" % path)
			return
		if not (was as Array).is_empty() and was[0] is float:  # one number per base
			for i: int in (was as Array).size():
				_held(was[i], now[i] if i < (now as Array).size() else null, "%s/%d" % [path, i], out)
			return
		for e: Variant in was:
			if not (now as Array).has(e):
				out.append("%s lost %s" % [path, str(e).left(60)])
	elif was is bool:
		if was and not now:
			out.append("%s is off" % path)
	elif was is float or was is int:
		if now == null or float(now) < float(was) - 0.001:
			out.append("%s went from %s to %s" % [path, was, now])


## What the player owns, by the keys of the save file.
const OWNED: Array[String] = ["upgrades", "orbit/hubs", "orbit/hexes_paid", "orbit/hub_plan", "orbit/site_state/built",
	"flags/treasures", "flags/shards_found", "flags/trinkets", "flags/museum_eggs", "flags/museum_gnomes", "flags/visions_found",
	"flags/pet_friends", "flags/skins_unlocked", "flags/ship_fittings", "flags/style_bought", "flags/style_earned", "flags/achievements",
	"flags/goals_done", "flags/robot_designs", "flags/chapters_seen", "flags/songs/owned", "flags/songs/found"]


## Name, type and tier of every robot, on the globe or in the flat districts. A save from before version 7 has Scoopies for
## its planting robots (SaveManager.drop_planting).
func _robots(d: Dictionary) -> Array[String]:
	var old: bool = int(d.get("version", 7)) < 7
	var lists: Array = [_at(d, "orbit/robots/robots")]
	if d.get("orbit", {}).is_empty():
		for k: Variant in d.get("districts", {}):
			lists.append(d["districts"][k].get("robots"))
	var out: Array[String] = []
	for l: Variant in lists:
		if l is Array:
			for r: Dictionary in l:
				out.append("%s %s t%d" % [r["name"], "scoopie" if old and r["type"] in SaveManager.PLANTING_ROBOTS else r["type"], int(r["tier"])])
	out.sort()
	return out


## Junk left on each hex of the globe (0 = clean); empty for a flat save.
func _junk(d: Dictionary) -> PackedFloat32Array:
	var s: Variant = _at(d, "orbit/planet/junk")
	return Marshalls.base64_to_raw(s).to_float32_array() if s is String else PackedFloat32Array()


func _check_kept(name: String, was: Dictionary, now: Dictionary) -> void:
	for id: String in ["cubes", "parts"]:
		if (was.currencies as Dictionary).has(id):
			var a: float = BigNum.from_serialized(was.currencies[id]).to_float()
			assert_gte(BigNum.from_serialized(now.currencies[id]).to_float(), a - 0.5 - a * 1e-6, "%s: %s kept" % [name, id])
	var lost: Array[String] = []
	now.upgrades.merge(now.flags.get("levels_over", {}), true)  # levels over today's maximum are kept there
	for path: String in OWNED:
		var v: Variant = _at(was, path)
		if v != null:
			_held(v, _at(now, path), path, lost)
	for flag: String in was.flags:
		if not flag in DROPPED_FLAGS and not (now.flags as Dictionary).has(flag):
			lost.append("flag " + flag)
	for k: String in ["hexes_cleaned", "robots_built", "hubs_woken", "upgrades_bought", "bales_sold", "junk_scooped", "time_played"]:
		if (was.stats as Dictionary).has(k) and float(now.stats.get(k, 0.0)) < float(was.stats[k]) - 0.001:
			lost.append("stat " + k)
	var robots: Array[String] = _robots(now)
	for r: String in _robots(was):
		if r in robots:
			robots.erase(r)  # two can have one name
		else:
			lost.append("robot " + r)
	var a_junk: PackedFloat32Array = _junk(was)
	var b_junk: PackedFloat32Array = _junk(now)
	if not a_junk.is_empty():
		assert_eq(b_junk.size(), a_junk.size(), "%s: the same globe" % name)
		var dirtier: int = 0
		for i: int in mini(a_junk.size(), b_junk.size()):
			if b_junk[i] > a_junk[i] + 0.001:
				dirtier += 1
		assert_eq(dirtier, 0, "%s: hexes with more junk than in the file" % name)
	assert_eq(lost, [] as Array[String], "%s: owned things missing" % name)


func test_every_real_old_save_keeps_what_it_owned() -> void:
	var cases: PackedStringArray = DirAccess.get_directories_at(DIR)
	assert_gt(cases.size(), 0)
	for name: String in cases:
		var flat: bool = "_flat_" in name
		var dir: String = (SaveManager.old_flat_root() if flat else SaveManager.root_dir()).path_join("p1")
		DirAccess.make_dir_recursive_absolute(dir)
		var slot: String = ""
		for f: String in DirAccess.get_files_at(DIR + name):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(DIR + name + "/" + f), ProjectSettings.globalize_path(dir.path_join(f)))
			if f.begins_with("slot_"):
				slot = f
		var was: Dictionary = SaveManager.read_dict(dir.path_join(slot))
		assert_false(was.is_empty(), "%s: readable" % name)
		if not await _continue():
			fail_test("%s: Continue refused the save" % name)
			continue
		var now: Dictionary = _now()
		_check_kept(name, was, now)
		assert_eq(SaveManager.damage_notice, "", "%s: no damage message" % name)
		var step: String = _step()
		assert_eq(step, STEPS.get(name, "?"), "%s: the story goes on here" % name)
		assert_true(SaveManager.save_game(), "%s: saves" % name)
		SaveManager.finish_write()
		await _close()
		# today's file, opened again
		assert_true(await _continue(), "%s: opens again" % name)
		_check_kept(name + " again", now, _now())
		assert_eq(_step(), step, "%s: same step after a second load" % name)
		gut.p("%s v%d: step %s, %d robots" % [name, int(was.version), step, _robots(now).size()])
		await _close()
		SaveManager.enabled = false
		_wipe(SaveManager.root_dir())
		_wipe(SaveManager.old_flat_root())
