extends Node
## [F129] One landing with an objective completing and a crew sale landing round it.
##
## The flight is the game's own OrbitSites.hop_to. Three moments exist round a landing:
##   pre  - during the approach (no save can be written while the ship flies)
##   mid  - after the game's own landing handlers, before the landing save hop_to writes
##   post - in the same frame, right after that save was handed to the writer
## The objective is the story step "Fly to the next base" (it counts bases seen, so it cannot
## hold before the landing); the sale is a waiting crew bale cashed through SphereCrew.cash.
## A case names a moment for each. The save file is copied the instant it is on disk (a power
## cut there) and `--f129-resume` loads that copy as Continue and checks it.
##
## Fixture, declared: the story is moved to its next "Fly to the next base" step, and one crew
## bale worth MARK cubes is laid at the home scale. Nothing else is granted.

const MARK: float = 37.25
const CASES: Array = [
	# [objective moment, sale moment, objective first when both share a moment]
	["mid", "pre", true], ["mid", "mid", true], ["mid", "mid", false], ["mid", "post", true],
	["post", "pre", true], ["post", "mid", true], ["post", "post", true], ["post", "post", false],
]

var done: bool = false
var fails: PackedStringArray = []
var out: Dictionary = {}
var w: Node
var sites: OrbitSites
var crew: SphereCrew
var ob: Objectives
var planet: String
var _args: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f129-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if not ok:
		fails.append(what)
		print("[f129] FAIL %s" % what)
	return ok


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _bale_waiting() -> bool:
	for b: Dictionary in crew.bales:
		if is_equal_approx(float(b["value"]), MARK):
			return true
	return false


func _state() -> Dictionary:
	return {"cubes": _cubes(), "step": int(GameState.flags.get("objective_step", -1)), "ob_step": ob.step,
		"hubs_seen": int(GameState.stats.get("hubs_seen", 0)), "rocket_site": int(GameState.orbit.get("rocket_site", -1)),
		"rocket_owned": bool(GameState.orbit.get("rocket_owned", false)), "hubs_flown": GameState.orbit.get("hubs_flown", []).duplicate(),
		"goals_done": (GameState.flags.get("goals_done", []) as Array).duplicate(), "bale": _bale_waiting(),
		"crew_cashed": crew.cashed, "nearest": sites.sm.nearest}


func _home_row(picker_rows: bool) -> Dictionary:
	var list: Array = sites._picker_destinations() if picker_rows else sites.destinations()
	var r := {"found": false, "first": false, "locked": "", "rows": list.size()}
	for j: int in list.size():
		var e: Dictionary = list[j]
		if HubPlan.is_home(planet, int(e["site"])):
			r["found"] = true
			r["first"] = j == 0
			r["locked"] = str(e.get("locked", ""))
	return r


func _handles() -> bool:
	w = get_tree().current_scene
	sites = OrbitSites.of(w)
	var so := w.get("orbit") as SliceOrbit
	ob = w.get("objectives") as Objectives
	if sites == null or sites.sm == null or so == null or so.crews == null or so.crews.crew == null or ob == null:
		return _check(false, "the loaded scene has sites, a crew and the story")
	crew = so.crews.crew
	planet = sites.sm.planet_id
	return true


func _sale() -> void:
	for b: Dictionary in crew.bales.duplicate():
		if is_equal_approx(float(b["value"]), MARK):
			crew.bale_taken(b)
			crew.cash(MARK, crew.hub_cell)
			return
	_check(false, "the marked bale was there to sell")


func _objective() -> void:
	ob._hold = 0.0
	ob._refresh()


func _at(moment: String, c: Array) -> void:
	var o: bool = str(c[0]) == moment
	var s: bool = str(c[1]) == moment
	if o and s:
		if bool(c[2]):
			_objective()
			_sale()
		else:
			_sale()
			_objective()
	elif o:
		_objective()
	elif s:
		_sale()


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for f: String in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for d: String in DirAccess.get_directories_at(from):
		_copy_dir(from.path_join(d), to.path_join(d))


func _run() -> void:
	if not _handles():
		_end()
		return
	if _args.has("--f129-resume"):
		await _resume()
	else:
		await _case(int(_args.get("--f129-case", "0")))
	_end()


func _case(k: int) -> void:
	var c: Array = CASES[k]
	out["case"] = k
	out["objective_at"] = c[0]
	out["sale_at"] = c[1]
	out["objective_first"] = c[2]
	var home := -1
	var far := -1
	for e: Dictionary in HubPlan.entries(planet):
		var i := int(e["site"])
		if HubPlan.is_home(planet, i):
			home = i
	# Fixture: the story stands on "Fly to the next base" for the third base, and that base is the
	# destination. (The second base is a walk on Verdance; its step never completes by rocket.)
	var idx := -1
	for i: int in ob.chain.size():
		if str(ob.chain[i].get("id", "")) == "hub_fly_3":
			idx = i
	for e: Dictionary in HubPlan.entries(planet):
		if int(e.get("order", -1)) == 3:
			far = int(e["site"])
	out["home"] = home
	out["far"] = far
	if not _check(idx >= 0 and far >= 0 and not HubPlan.seen(far), "the 'Fly to the next base' step and its unseen base exist"):
		return
	ob.step = idx
	GameState.flags["objective_step"] = idx
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	ob.revealed = true
	out["step_id"] = str(ob.chain[idx].get("id", ""))
	crew.bales.append({"id": 990129, "cell": crew.hub_cell, "dir": crew.grid.centers[crew.hub_cell], "value": MARK, "units": 5.0, "claimed": ""})
	await get_tree().create_timer(1.5).timeout
	_check(ob.step == idx, "the story holds on the fly step before the flight (step %d, wanted %d: %s)" % [ob.step, idx, str(ob.current().get("id", ""))])
	_check(_bale_waiting(), "the marked bale waits at the home scale")
	out["before"] = _state()
	var at_save := {}
	var pre_frame := [-1]
	var land_frame := [-1]
	sites.hop.approaching.connect(func() -> void:
		pre_frame[0] = Engine.get_process_frames()
		_at("pre", c), CONNECT_ONE_SHOT)
	sites.hop.hopped.connect(func(_to: int) -> void:
		land_frame[0] = Engine.get_process_frames()
		_at("mid", c)
		at_save.merge(_state()), CONNECT_ONE_SHOT)
	var ok: bool = await sites.hop_to(far)
	var post_frame := Engine.get_process_frames()
	_at("post", c)
	out["flew"] = ok
	out["frames"] = {"approach": pre_frame[0], "landing": land_frame[0], "after_save": post_frame}
	_check(ok, "the flight to site %d landed" % far)
	_check(land_frame[0] == post_frame, "landing handlers, the landing save and the post events share one frame (%d, %d)" % [land_frame[0], post_frame])
	out["at_save"] = at_save
	out["live"] = _state()
	var cur: Dictionary = ob.current()
	out["card_after"] = {"id": str(cur.get("id", "")), "value": ob.value_of(cur) if not cur.is_empty() else -1.0, "target": ob.target_of(cur) if not cur.is_empty() else -1.0,
		"keys": cur.keys(), "visiting": ob._visiting_yard, "home_route": not ob._home_route.is_empty(), "chain_value": ob.value_of(ob.chain[idx]), "chain_target": ob.target_of(ob.chain[idx])}
	# The power cut: the file exactly as the landing save left it.
	SaveManager.finish_write()
	var src: String = ProjectSettings.globalize_path(SaveManager.root_dir())
	var dst: String = src.get_base_dir().path_join(src.get_file().replace(SaveManager.dev_dir, SaveManager.dev_dir + "snap"))
	_copy_dir(src, dst)
	out["snap"] = dst
	var d: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	var text := JSON.stringify(d)
	var file := {"cubes": BigNum.from_serialized(d["currencies"]["cubes"]).to_float(), "step": int(d["flags"].get("objective_step", -1)),
		"hubs_seen": int(d["stats"].get("hubs_seen", 0)), "rocket_site": int(d["orbit"].get("rocket_site", -1)),
		"hubs_flown": d["orbit"].get("hubs_flown", []), "bale": text.contains(str(MARK))}
	out["file"] = file
	# The file is the landing-save moment, whole: never a mix of before and after.
	_check(is_equal_approx(float(file["cubes"]), float(at_save["cubes"])), "file wallet %.2f = wallet at the save %.2f" % [file["cubes"], at_save["cubes"]])
	_check(int(file["step"]) == int(at_save["step"]), "file story step %d = step at the save %d" % [file["step"], at_save["step"]])
	_check(bool(file["bale"]) == bool(at_save["bale"]), "file bale waiting %s = at the save %s" % [file["bale"], at_save["bale"]])
	_check(int(file["rocket_site"]) == far and (file["hubs_flown"] as Array).has(float(far)) or (file["hubs_flown"] as Array).has(far), "file has the rocket at site %d and the landing in its history" % far)
	_check(int(file["hubs_seen"]) == int(out["before"]["hubs_seen"]) + 1, "file counts the new base once")
	# Value is conserved in the file: wallet + waiting bale = before + what was sold.
	var sold: float = float(at_save["crew_cashed"]) - float(out["before"]["crew_cashed"])
	out["sold_at_save"] = sold
	_check(bool(file["bale"]) != (sold > 0.0), "in the file the bale is either waiting or paid, never both, never neither (waiting %s, paid %.2f)" % [file["bale"], sold])
	# Live, after everything: step advanced once, bale sold once.
	var live: Dictionary = out["live"]
	_check(int(live["ob_step"]) > idx, "the fly step completed (%d -> %d)" % [idx, live["ob_step"]])
	_check(not bool(live["bale"]) and float(live["crew_cashed"]) > float(out["before"]["crew_cashed"]), "the bale was sold")
	_check(int(live["rocket_site"]) == far and int(live["nearest"]) == far, "live: the rocket and Lumi are at site %d (rocket %d, nearest %d)" % [far, live["rocket_site"], live["nearest"]])
	var hr := _home_row(false)
	var pr := _home_row(true)
	out["home_row"] = {"list": hr, "picker": pr}
	_check(hr.found and hr.first and hr.locked == "" and pr.found and pr.first and pr.locked == "", "live: home is the first open row of the rocket's list")


func _resume() -> void:
	var f := FileAccess.open(str(_args["--f129-resume"]), FileAccess.READ)
	var exp: Dictionary = JSON.parse_string(f.get_as_text())
	var at: Dictionary = exp["at_save"]
	var far := int(exp["far"])
	out["case"] = exp["case"]
	var first := _state()
	out["first"] = first
	_check(int(first["rocket_site"]) == far, "Continue: the rocket stands at site %d (%d)" % [far, first["rocket_site"]])
	var lumi := w.get("patch") as Patch
	var pad: Vector3 = sites.sm.pad_xf(far).origin
	out["lumi_to_pad_m"] = lumi.global_position.distance_to(pad)
	_check(float(out["lumi_to_pad_m"]) < 40.0, "Continue: Lumi stands by that pad (%.1f m)" % out["lumi_to_pad_m"])
	_check(HubPlan.seen(far), "Continue: the base is marked seen")
	_check((first["hubs_flown"] as Array).has(far) or (first["hubs_flown"] as Array).has(float(far)), "Continue: the landing is in the flight history")
	_check(int(first["hubs_seen"]) == int(at["hubs_seen"]), "Continue: bases seen %d = %d" % [first["hubs_seen"], at["hubs_seen"]])
	sites._sync_rocket()
	var hr := _home_row(false)
	var pr := _home_row(true)
	out["home_row"] = {"list": hr, "picker": pr, "rocket_shown": sites.rocket_spot.visible, "blocker": str(sites.picker.blocker_fn.call())}
	_check(hr.found and hr.first and hr.locked == "", "Continue: home is the first open row of the list")
	_check(pr.found and pr.first and pr.locked == "", "Continue: home is the first open row of the picker")
	_check(sites.rocket_spot.visible and str(sites.picker.blocker_fn.call()) == "", "Continue: the rocket stands at the pad and the picker opens")
	_check(bool(first["bale"]) == bool(at["bale"]), "Continue: the bale waits exactly when it did at the save (%s, %s)" % [first["bale"], at["bale"]])
	_check(float(first["cubes"]) >= float(at["cubes"]) - 0.001, "Continue: no cubes lost (%.2f, saved %.2f)" % [first["cubes"], at["cubes"]])
	# Play on: the fly step must end up completed exactly once, the bale sold at most once.
	await get_tree().create_timer(8.0).timeout
	var later := _state()
	out["later"] = later
	var idx := int(exp["before"]["step"])
	_check(int(later["ob_step"]) > idx, "after Continue the fly step is complete (step %d, was %d)" % [later["ob_step"], idx])
	var ids := {}
	for id: Variant in later["goals_done"]:
		_check(not ids.has(id), "goal %s is recorded once" % str(id))
		ids[id] = true
	_check(int(later["hubs_seen"]) == int(at["hubs_seen"]), "bases seen did not move by itself (%d)" % later["hubs_seen"])
	# And the way home works: fly it.
	var ok: bool = await sites.hop_to(int(exp["home"]))
	out["flew_home"] = ok
	_check(ok and sites.rocket_site() == int(exp["home"]), "the flight home from site %d landed" % far)


func _end() -> void:
	out["fails"] = fails
	print("[f129] %s: %d failed checks" % ["resume" if _args.has("--f129-resume") else "case %s" % str(out.get("case", "?")), fails.size()])
	if _args.has("--f129-out"):
		var fa := FileAccess.open(str(_args["--f129-out"]), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(out, "\t"))
	SaveManager.finish_write()
	done = true
