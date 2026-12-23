extends RefCounted
## Dev: the machines' screens for the layout audit (tools/ui_audit_run.gd), each opened in a state a
## player meets in play: the Fabricator at every stage of a robot, the crew list of a base, bale
## stations, the Requests board, the launch pad and the Ark Bridge. Money, flags and builds are set
## for the picture and put back when the screen closes. Two machines of the bale stations stay up.

## Keys of GameState touched by the staging: {dictionary name: keys}.
const TOUCHED: Dictionary = {
	"flags": ["fabricator", "bench_tier", "bench_tabs", "requests_unlocked", "contracts", "rocket_tier", "tier_scoopie"],
	"world": ["stations", "hub_level"],
	"orbit": ["rocket_owned", "bot_bays"],
}

static var _keep: Dictionary = {}
static var _crewed: bool = false


static func screens(so: Node) -> Array[Dictionary]:
	var w: Node = so.get("w")
	var up: Array[UpgradesScreen] = [null]
	var root := func() -> Node: return up[0]
	var is_open := func() -> bool: return is_instance_valid(up[0]) and up[0].is_open
	var close := func() -> void: await _close(w, up)
	var out: Array[Dictionary] = []
	out.append({"name": "fabricator", "root": root, "is_open": is_open, "close": close,
		"open": func() -> void: await _open_bay(w, up),
		"tabs": func() -> Array: return ["start", "build", "short", "full", "next", "crew"],
		"set_tab": func(t: Variant) -> void:
			_line_state(w, up[0], str(t))
			await w.get_tree().create_timer(0.3, true, false, true).timeout})  # the list fits its picture every 0.25 s
	out.append({"name": "stations", "root": root, "is_open": is_open, "close": close,
		"open": func() -> void: await _open_bench(w, up, "patch", "stations_ctl", _stage_stations)})
	out.append({"name": "requests", "root": root, "is_open": is_open, "close": close,
		"open": func() -> void: await _open_bench(w, up, "contracts", "", _stage_requests)})
	out.append({"name": "launchpad", "root": root, "is_open": is_open, "close": close,
		"open": func() -> void: await _open_bench(w, up, "patch", "launch_pad", _stage_rocket)})
	var late := LateDirector.of(w)
	if late and late.bridge:
		var keep: Array[Dictionary] = [{}]
		out.append({"name": "ark", "root": func() -> Node: return late.bridge, "is_open": func() -> bool: return late.bridge.is_open,
			"open": func() -> void:
				keep[0] = CradleMode.profile
				_stage_ark()
				late.bridge.open_bridge(),
			"close": func() -> void:
				late.bridge.close_bridge()
				CradleMode.profile = keep[0]})
	return out


static func _money(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


static func _save() -> void:
	_keep = {"currencies": GameState.currencies.duplicate()}
	for part: String in TOUCHED:
		var d: Dictionary = GameState.get(part)
		var vals: Dictionary = {}
		for k: String in TOUCHED[part]:
			if d.has(k):
				vals[k] = d[k].duplicate(true) if d[k] is Dictionary or d[k] is Array else d[k]
		_keep[part] = vals


static func _restore() -> void:
	if _keep.is_empty():
		return
	GameState.currencies = _keep["currencies"]
	for part: String in TOUCHED:
		var d: Dictionary = GameState.get(part)
		for k: String in TOUCHED[part]:
			if (_keep[part] as Dictionary).has(k):
				d[k] = _keep[part][k]
			else:
				d.erase(k)
	_keep = {}


static func _screen(w: Node, up: Array[UpgradesScreen], solo: String) -> void:
	up[0] = UpgradesScreen.new()
	up[0].solo = solo
	up[0].fleet = w.get("fleet")
	up[0].hub = w.get("hub")
	w.add_child(up[0])
	await w.get_tree().process_frame


static func _close(w: Node, up: Array[UpgradesScreen]) -> void:
	if is_instance_valid(up[0]):
		up[0].close_screen()
		await w.get_tree().create_timer(0.3, true, false, true).timeout
		up[0].queue_free()
	var fab := BotFabricator.of(w)
	if fab and not _keep.is_empty() and not (_keep["flags"] as Dictionary).has("fabricator"):
		fab.free()
	_restore()


static func _open_bench(w: Node, up: Array[UpgradesScreen], tab: String, row: String, stage: Callable) -> void:
	_save()
	GameState.flags["bench_tier"] = BenchTiers.max_tier()
	GameState.world["hub_level"] = 3
	stage.call(w)
	await _screen(w, up, "")
	up[0].call("_set_tab", tab)
	up[0].open_screen()
	up[0].call("_set_tab", tab)
	if row != "" and up[0]._panel is ListDetail:
		(up[0]._panel as ListDetail).select_id(row)


# --- The Bot Bay's Fabricator and crew pages ----------------------------------------------

static func _open_bay(w: Node, up: Array[UpgradesScreen]) -> void:
	_save()
	BotBay.mark_built(BotBay.HOME)
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	var fleet := w.get("fleet") as SphereFleet
	if fleet and fleet.crew and not _crewed:
		_crewed = true
		var crew := fleet.crew
		var ring := crew.grid.cells_around(crew.hub_cell, 2)
		for k: int in 3:
			crew.spawn(["scoopie", "haulbug", "multibot"][k], 0, ring[k + 1], crew.hub_cell)
	var st := BotFabricator.state(BotFabricator.planet_of(w))
	st["built"] = true
	st["protected"] = true
	st["paused"] = true
	var fab := BotFabricator.attach(w)
	fab.process_mode = Node.PROCESS_MODE_DISABLED  # the same percentage in every size
	await _screen(w, up, "bots")
	up[0].open_screen()


static func _line_state(w: Node, up: UpgradesScreen, tab: String) -> void:
	var fab := BotFabricator.of(w)
	var st := BotFabricator.state(fab.planet_id)
	var ld := up._panel as ListDetail
	_money(400.0 if tab == "short" else 61000.0, 90.0 if tab == "short" else 1400.0)
	st["paused"] = tab == "start"
	st["queue"] = []
	st["cur"] = ""
	st["t"] = 0.0
	st.erase("paid")
	fab.cap = fab.fleet_size() if tab == "full" else 19
	if tab in ["build", "next"]:
		st["cur"] = "scoopie"
		st["t"] = 0.4
		st["paid"] = BotFabricator.robot_cost("scoopie", fab.planet_id)
	if tab == "next":
		st["queue"] = ["haulbug"]
	var row := "fabricator"
	if tab == "next":
		row = "priority"
	elif tab == "crew":
		row = "crew_%d" % (up.fleet as SphereFleet).crew.hub_cell
	ld.refresh()
	ld.select_id(row)
	ld.refresh()


# --- Workbench pages ----------------------------------------------------------------------

static func _stage_stations(w: Node) -> void:
	_money(5200.0, 300.0)
	var s := Stations.of(w)
	if s == null:
		return
	GameState.world["stations"] = {"conveyor": true, "recycler": true, "route_n": 4, "route_count": 2}
	s.call("_spawn_conveyor")
	s.call("_spawn_recycler")


static func _stage_requests(_w: Node) -> void:
	_money(5200.0, 300.0)
	GameState.flags["requests_unlocked"] = true
	var slots: Array = Contracts.slots()
	slots.clear()
	for id: String in ["dig_parts", "clean_hexes"]:
		var s := Contracts.make_offer(Contracts.template(id), 1)
		Contracts.accept_slot(s, 0.0)
		slots.append(s)
	slots[0]["state"] = "done"
	slots.append(Contracts.wait_slot(95.0))


static func _stage_rocket(_w: Node) -> void:
	_money(5200.0, 300.0)
	GameState.orbit["rocket_owned"] = true


## A profile that has finished one planet and seen three more, with a few Heirlooms.
static func _stage_ark() -> void:
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile["unlocked"] = true
	for i: int in 3:
		var sw: Dictionary = CradleMode._add_world()
		sw["stats"] = {"time_played": 3600.0 * (5.5 - i * 1.5), "hexes_cleaned": 380 - i * 110, "ark_waves": 4 - i, "eggs": 31 - i * 9}
		sw["finale"] = i == 0
	CradleMode.profile["current"] = 0
	var n := 0
	for h: Dictionary in CradleMode.heirloom_defs():
		(CradleMode.profile["heirlooms"] as Dictionary)[str(h["id"])] = [2, 0, int(h.get("max", 5)), 1][n % 4]
		n += 1
