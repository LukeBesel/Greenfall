extends Node
## [F127] The trips of tools/fable/f127/home_probe.gd, on the loaded game.
## For each far base: fly there with the game's own OrbitSites.hop_to, empty
## the wallet, fill the chest, and ask the real rocket list for the way home,
## first as a visited base and then as a woken one. Then fly home with
## hop_to and compare the wallet. Nothing is granted: money is only removed.

var done: bool = false
var rows: Array = []
var fails: PackedStringArray = []


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if not ok:
		fails.append(what)
		print("[f127] FAIL %s" % what)
	return ok


func _wallet() -> Dictionary:
	var out := {}
	for id: String in GameState.currencies:
		out[id] = (GameState.currencies[id] as BigNum).to_float()
	return out


func _empty_wallet() -> void:
	for id: String in GameState.currencies:
		GameState.currencies[id] = BigNum.zero()


func _fill_chest(lumi: Patch) -> float:
	var room := lumi.capacity() - lumi.compartment.fill
	if room > 0.0:
		lumi.compartment.add("metal", room)
	return lumi.compartment.ratio(lumi.capacity())


## The home row of the rocket's list as the player would see it:
## {found, first, locked, rows}.
func _home_row(sites: OrbitSites, picker_rows: bool) -> Dictionary:
	var list: Array = sites._picker_destinations() if picker_rows else sites.destinations()
	var out := {"found": false, "first": false, "locked": "", "rows": list.size()}
	for j: int in list.size():
		var e: Dictionary = list[j]
		if HubPlan.is_home(sites.sm.planet_id, int(e["site"])):
			out["found"] = true
			out["first"] = j == 0
			out["locked"] = str(e.get("locked", ""))
	return out


func _settle(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _run() -> void:
	var w: Node = get_tree().current_scene
	var sites := OrbitSites.of(w)
	var lumi := w.get("patch") as Patch
	if sites == null or sites.sm == null or lumi == null:
		_check(false, "the loaded scene has rocket sites and Lumi")
		_end()
		return
	var planet: String = sites.sm.planet_id
	var home := -1
	var far: Array[int] = []
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			home = int(e["site"])
		else:
			far.append(int(e["site"]))
	var wake_only: Array[int] = []  # empty: wake every base before flying home
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f127-sites="):
			far.clear()
			for s: String in a.get_slice("=", 1).split(","):
				far.append(int(s))
		elif a.begins_with("--f127-wake-only="):
			for s: String in a.get_slice("=", 1).split(","):
				wake_only.append(int(s))
	print("[f127] planet %s, home site %d, far bases %s, rocket tier %d (reach %d bases)" % [planet, home, str(far), RocketTiers.tier(), RocketTiers.hub_limit()])
	for site: int in far:
		var row := {"site": site, "name": HubPlan.hub_name(planet, site)}
		var t0 := Time.get_ticks_msec()
		row["out_ok"] = await sites.hop_to(site)
		await _settle(1.0)
		row["out_ms"] = Time.get_ticks_msec() - t0
		row["frame_bent"] = bool(GameState.flags.get("rocket_frame_bent", false))
		if not _check(row["out_ok"] and sites.rocket_site() == site, "flew out to site %d" % site):
			rows.append(row)
			continue
		for woken: bool in [false, true]:
			if woken and not wake_only.is_empty() and not wake_only.has(site):
				continue
			if woken:
				HubPlan.wake(planet, site)
			_empty_wallet()
			row["chest"] = _fill_chest(lumi)
			sites._sync_rocket()
			var key := "woken" if woken else "visited"
			var a := _home_row(sites, false)
			var b := _home_row(sites, true)
			row[key] = {"list": a, "picker": b, "rocket_shown": sites.rocket_spot.visible,
				"blocker": str(sites.picker.blocker_fn.call()), "at_limit": HubPlan.at_limit(planet)}
			_check(a.found and a.first and a.locked == "", "site %d (%s): home is the first open row of the list" % [site, key])
			_check(b.found and b.first and b.locked == "", "site %d (%s): home is the first open row of the picker" % [site, key])
			_check(sites.rocket_spot.visible, "site %d (%s): the rocket stands at the pad" % [site, key])
			_check(str(sites.picker.blocker_fn.call()) == "", "site %d (%s): the picker has no blocker" % [site, key])
		_empty_wallet()
		var before := _wallet()
		row["home_bent"] = bool(GameState.flags.get("rocket_frame_bent", false))
		t0 = Time.get_ticks_msec()
		row["home_ok"] = await sites.hop_to(home)
		row["home_ms"] = Time.get_ticks_msec() - t0
		var after := _wallet()
		row["wallet_after"] = after
		row["chest_after"] = lumi.compartment.ratio(lumi.capacity())
		var pad: Vector3 = sites.sm.pad_xf(home).origin
		row["lumi_to_pad_m"] = lumi.global_position.distance_to(pad)
		_check(row["home_ok"] and sites.rocket_site() == home, "site %d: the flight home landed" % site)
		_check(float(row["lumi_to_pad_m"]) < 30.0, "site %d: Lumi stands by the home pad (%.1f m)" % [site, row["lumi_to_pad_m"]])
		for id: String in before:
			_check(float(after[id]) >= float(before[id]), "site %d: the flight home took no %s" % [site, id])
		print("[f127] site %d %s: out %s (%d ms, bent frame %s), visited %s, woken %s, home %s (%d ms, bent frame %s), Lumi %.1f m from the pad, chest %.2f, wallet %s" % [
			site, row["name"], row["out_ok"], row["out_ms"], row["frame_bent"], str(row.get("visited", {})), str(row.get("woken", {})),
			row["home_ok"], row["home_ms"], row["home_bent"], row["lumi_to_pad_m"], row["chest_after"], str(after)])
		rows.append(row)
		await _settle(1.0)
	_end()


func _end() -> void:
	print("[f127] %d bases, %d failed checks" % [rows.size(), fails.size()])
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f127-json="):
			var fa := FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if fa != null:
				fa.store_string(JSON.stringify({"rows": rows, "fails": fails}, "\t"))
	SaveManager.finish_write()
	done = true
