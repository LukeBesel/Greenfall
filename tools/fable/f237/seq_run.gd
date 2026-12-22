extends Node
## [F237] One sequence of player operations on the loaded game, with the invariants checked
## after every operation. Operations (one letter each, `--f237-ops=P,B,W,...`):
##   P paint three dirty cells for cleaning     U unpaint one painted cell
##   B pay for a Scoopie at the home Bot Bay    W let 60 s of assembly pass (fleet.advance_orders)
##   R release the finished robot               F fly to the other base and land
##   X take off, then quit mid-flight and Continue (the scene is loaded again from the save)
##   C save at rest and Continue                S read the USB drive that is out
##   O put the player's own map pin down        Q clear the map pin
##   G collect the CD the USB pin points at     T let 1.5 s pass
##   K another robot joins the cleaning crew by itself (as the Fabricator's would)
## An operation that is not possible in the current state (no drive out, no order to release,
## not at home) is skipped and logged as such: sequences stay valid.
##
## Fixture, declared: 3,000 cubes and 300 Parts, the Scoopie research done, the home Bot Bay built, the first CD found.
## docs/fable/F237.md.

const Sem := preload("res://systems/fable/f236/save_semantics.gd")
const LIVE: PackedStringArray = ["stat/time_played", "robot_load", "bales", "bale_value", "crew_cashed", "wallet/cubes", "stat/cubes_earned_total", "stat/"]
const ROBOT: String = "scoopie"

var done: bool = false
var out: Dictionary = {}
var violations: Array = []
var w: Node
var sites: OrbitSites
var crew: SphereCrew
var fleet: SphereFleet
var so: SliceOrbit
var planet: String
var home: int = -1
var far: int = -1
var _args: Dictionary = {}
var _budget: Script = load("res://systems/build_budget.gd")
var _i: int = -1
var _op: String = ""
# The model the game is held to.
var painted: Dictionary = {}       # cells the player painted and did not unpaint
var starts: int = 0                # orders paid
var refunds: int = 0               # orders refunded on release
var rolled: int = 0                # robots released
var robots0: int = 0
var own_pin: Vector3 = Vector3.ZERO  # the player's own pin, while he has one down
var at_site: int = -1              # where the rocket and Lumi are


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f237-"):
			_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _bad(what: String) -> void:
	violations.append({"at": _i, "op": _op, "what": what})
	print("[f237] VIOLATION at %d (%s): %s" % [_i, _op, what])


func _handles() -> bool:
	w = get_tree().current_scene
	sites = OrbitSites.of(w)
	so = w.get("orbit") as SliceOrbit
	if sites == null or sites.sm == null or so == null or so.crews == null or so.crews.crew == null:
		return false
	crew = so.crews.crew
	fleet = w.get("fleet") as SphereFleet
	planet = sites.sm.planet_id
	return fleet != null


func _world_up(old_id: int, settle: int = 90) -> void:
	var quiet := 0
	var guard := 0
	while quiet < settle and guard < 200000:
		await get_tree().process_frame
		guard += 1
		var sc: Node = get_tree().current_scene
		if sc == null or sc.get_instance_id() == old_id or _budget.get("current") != null or Loader.active:
			quiet = 0
		else:
			quiet += 1


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _orders() -> Dictionary:
	return fleet.bay_orders()


func _clues() -> Node:
	return so.get_node_or_null("UsbClues")


func _gather() -> Dictionary:
	get_tree().call_group("persist", "persist_save")
	return JSON.parse_string(JSON.stringify(GameState.to_dict()))


func _lumi() -> Node3D:
	return w.get("patch") as Node3D


## Continue: the scene is loaded again from the save on disk.
func _continue(save_first: bool) -> bool:
	var before: Dictionary = {}
	var saved := false
	if save_first:
		saved = SaveManager.save_game()
		before = Sem.facts(_gather())
	else:
		saved = SaveManager.save_game()  # a quit asks for a save; in flight the game refuses it
	SaveManager.finish_write()
	var on_disk: Dictionary = Sem.facts(SaveManager.read_dict(SaveManager.slot_path()))
	var old_id: int = get_tree().current_scene.get_instance_id()
	if not SaveManager.load_game():
		_bad("the save on disk did not load")
		return false
	GameState.reload_in_memory = true
	CradleMode._change_scene(get_tree())
	await _world_up(old_id)
	if not _handles():
		_bad("no crew or fleet after Continue")
		return false
	var after: Dictionary = Sem.facts(_gather())
	var d: Array = Sem.drift(on_disk, after, LIVE)
	if not d.is_empty():
		_bad("Continue changed what the save on disk meant: %s" % str(d).left(400))
	if save_first and saved:
		var d2: Array = Sem.drift(before, on_disk, LIVE)
		if not d2.is_empty():
			_bad("the save differs from the game at the moment of saving: %s" % str(d2).left(400))
	out["continues"] = int(out.get("continues", 0)) + 1
	return true


func _dirty_ring() -> Array:
	var cells: Array = []
	for c: int in crew.grid.cells_around(crew.hub_cell, 4):
		if crew.cells != null and crew.cells.is_dirty(c) and not painted.has(c):
			cells.append(c)
	return cells


func _apply(op: String) -> String:
	match op:
		"P":
			var free: Array = _dirty_ring()
			if free.size() < 3:
				return "skip: no dirty cells left near home"
			for k: int in 3:
				var c: int = free[(k * 7 + _i * 3) % free.size()]
				crew.set_zone_cell("clean", c, true)
				painted[c] = true
			return "ok"
		"U":
			if painted.is_empty():
				return "skip: nothing painted"
			var keys: Array = painted.keys()
			keys.sort()
			var c: int = keys[_i % keys.size()]
			crew.set_zone_cell("clean", c, false)
			painted.erase(c)
			return "ok"
		"B":
			var bay := BotBay.of(w, BotBay.HOME)
			if at_site != home or bay == null:
				return "skip: not at the home Bot Bay"
			var cubes := _cubes()
			var parts := _parts()
			var had: bool = _orders().has(bay.key)
			var cost_c: float = fleet.build_cost(ROBOT).to_float()
			var cost_p: float = fleet.build_parts(ROBOT).to_float()
			var ok: bool = fleet.start_order(bay, ROBOT)
			if ok:
				starts += 1
				if had:
					_bad("a second order was taken while one was open")
				if absf(cubes - _cubes() - cost_c) > 0.51 or absf(parts - _parts() - cost_p) > 0.51:
					_bad("an order cost %.2f cubes and %.2f Parts, the price is %.2f and %.2f" % [cubes - _cubes(), parts - _parts(), cost_c, cost_p])
				return "ok"
			if absf(cubes - _cubes()) > 1e-6 or absf(parts - _parts()) > 1e-6:
				_bad("a refused order still took money (%.2f cubes, %.2f Parts)" % [cubes - _cubes(), parts - _parts()])
			return "refused"
		"W":
			if _orders().is_empty():
				return "skip: no order"
			fleet.advance_orders(60.0)
			return "ok"
		"R":
			var bay := BotBay.of(w, BotBay.HOME)
			if at_site != home or bay == null or not _orders().has(bay.key):
				return "skip: no order at the home Bot Bay"
			var order: Dictionary = _orders()[bay.key]
			var ready: bool = float(order.get("left", 1.0)) <= 0.0
			var n: int = crew.robots().size()
			var cubes := _cubes()
			var parts := _parts()
			var ok: bool = fleet.release_order(bay, ROBOT)
			var gained: int = crew.robots().size() - n
			if not ready:
				if ok or gained != 0 or not _orders().has(bay.key):
					_bad("an unfinished order was released (ok %s, robots %+d)" % [ok, gained])
				return "refused: still building"
			if gained == 1:
				rolled += 1
			elif _cubes() > cubes + 0.5 or _parts() > parts + 0.5:
				refunds += 1
			if _orders().has(bay.key):
				_bad("a finished order stayed open after release (ok %s)" % ok)
			elif gained != 1 and not (_cubes() > cubes + 0.5 or _parts() > parts + 0.5):
				_bad("a finished, paid order ended with no robot and no refund (ok %s)" % ok)
			if gained > 1:
				_bad("one order gave %d robots" % gained)
			return "ok" if ok else "returned false"
		"F":
			var dest: int = far if at_site == home else home
			var ok: bool = await sites.hop_to(dest)
			if not ok:
				return "refused"
			at_site = dest
			return "ok"
		"X":
			var dest: int = far if at_site == home else home
			sites.hop_to(dest)  # not awaited: the ship takes off
			var waited := 0
			while not sites.hop.flying and waited < 240:
				await get_tree().process_frame
				waited += 1
			if not sites.hop.flying:
				return "skip: the flight did not start"
			await get_tree().create_timer(0.6).timeout
			var mid: bool = sites.hop.flying
			await _continue(false)
			if sites.hop.flying:
				_bad("still flying after Continue")
			return "ok" if mid else "ok (landed before the quit)"
		"C":
			await _continue(true)
			return "ok"
		"S":
			var clues: Node = _clues()
			if clues == null or clues.get("drive") == null:
				return "skip: no USB drive out"
			var mine: Vector3 = Waypoint.personal_point()
			var had_pin: Variant = GameState.flags.get("verdance_usb_pin")
			var song: String = str(clues.get("song"))
			var n: int = (GameState.flags.get("verdance_usb", []) as Array).size()
			clues.call("_read")
			var now: Array = GameState.flags.get("verdance_usb", [])
			if now.size() != n + 1 or not now.has(song):
				_bad("reading the drive for %s left the list at %s" % [song, str(now)])
			if mine != Vector3.ZERO and not (had_pin is Dictionary) and not Waypoint.personal_point().is_equal_approx(mine):
				_bad("the USB clue replaced the player's own pin")
			if mine == Vector3.ZERO:
				own_pin = Vector3.ZERO
			return "ok: " + song
		"O":
			var p: Vector3 = crew.grid.centers[crew.grid.cells_around(crew.hub_cell, 5)[20 + _i]] * sites.sm.pad_xf(home).origin.length()
			Waypoint.set_personal(p)
			own_pin = Waypoint.personal_point()
			return "ok"
		"Q":
			Waypoint.set_personal(Vector3.ZERO)
			own_pin = Vector3.ZERO
			return "ok"
		"G":
			var pin: Variant = GameState.flags.get("verdance_usb_pin")
			if not (pin is Dictionary):
				return "skip: no USB pin"
			return "ok" if Tunes.grant(str(pin["id"]), true) else "refused"
		"K":
			crew.spawn(ROBOT, 0, crew.grid.cells_around(crew.hub_cell, 2)[1 + (_i % 6)])
			robots0 += 1
			return "ok (crew of %d, cap %d)" % [fleet.crew_size("clean"), fleet.crew_cap()]
		"T":
			await get_tree().create_timer(1.5).timeout
			return "ok"
	return "skip: unknown"


## What must hold after every operation.
func _invariants() -> void:
	if _cubes() < -1e-6 or _parts() < -1e-6:
		_bad("the wallet is below zero (%.2f cubes, %.2f Parts)" % [_cubes(), _parts()])
	# Every paid order is a robot, a refund or still open. Nothing is lost, nothing is doubled.
	var open: int = _orders().size()
	var gained: int = crew.robots().size() - robots0
	if gained != rolled:
		_bad("%d robots joined, %d were released" % [gained, rolled])
	if starts != rolled + refunds + open:
		_bad("%d orders paid: %d robots, %d refunds, %d open" % [starts, rolled, refunds, open])
	# Painted work: nothing the player did not paint, nothing dirty dropped.
	var zone: Dictionary = crew.zones.get("clean", {})
	for c: Variant in zone:
		if not painted.has(int(c)):
			_bad("cell %d is in the clean zone and was never painted" % int(c))
			break
	for c: int in painted:
		if crew.cells.is_dirty(c) and not zone.has(c):
			_bad("painted cell %d is still dirty and left the zone" % c)
			break
	# USB leads.
	var found: Array = GameState.flags.get("verdance_usb", [])
	var seen: Dictionary = {}
	for id: Variant in found:
		if seen.has(id):
			_bad("USB lead %s is listed twice" % str(id))
		seen[id] = true
	var pin: Variant = GameState.flags.get("verdance_usb_pin")
	if pin is Dictionary and not found.has((pin as Dictionary).get("id")):
		_bad("a USB pin points at %s, which was never read" % str((pin as Dictionary).get("id")))
	if own_pin != Vector3.ZERO and not Waypoint.personal_point().is_equal_approx(own_pin):
		_bad("the player's own pin moved or vanished")
	# Travel.
	if sites.hop.flying:
		_bad("the ship is still flying after the operation")
	if int(GameState.orbit.get("rocket_site", home)) != at_site:
		_bad("the rocket is at base %d, expected %d" % [int(GameState.orbit.get("rocket_site", home)), at_site])
	var lumi: Node3D = _lumi()
	var gap: float = lumi.global_position.distance_to(sites.sm.pad_xf(at_site).origin) if lumi != null else -1.0
	if gap < 0.0 or gap > 90.0:
		_bad("Lumi is %.0f m from the pad of base %d" % [gap, at_site])
	if at_site != home:
		var ok := false
		for e: Dictionary in sites.destinations():
			if HubPlan.is_home(planet, int(e["site"])) and str(e.get("locked", "")) == "":
				ok = true
		if not ok:
			_bad("no unlocked way home from base %d" % at_site)


func _run() -> void:
	if not _handles():
		_bad("the loaded scene has sites, a crew and a fleet")
		_end()
		return
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			home = int(e["site"])
		if int(e.get("order", -1)) == 3:
			far = int(e["site"])
	at_site = home
	GameState.add_currency("cubes", BigNum.from_float(3000.0))
	GameState.add_currency("parts", BigNum.from_float(300.0))
	Research.grant(str(Research.robot_requirement(ROBOT)))
	BotBay.mark_built(BotBay.HOME)
	Tunes.find_first_cd()
	await get_tree().create_timer(1.0).timeout
	robots0 = crew.robots().size()
	out["fixture"] = {"home": home, "far": far, "robots": robots0, "can_build": fleet.can_build(ROBOT), "bay": BotBay.of(w, BotBay.HOME) != null, "block": fleet.build_block_reason(ROBOT), "requirement": str(Research.robot_requirement(ROBOT)),
		"cost_cubes": fleet.build_cost(ROBOT).to_float(), "cost_parts": fleet.build_parts(ROBOT).to_float(), "cds": Treasures.cds("verdance").size()}
	var ops: PackedStringArray = str(_args.get("--f237-ops", "")).split(",", false)
	var log: Array = []
	for i: int in ops.size():
		_i = i
		_op = ops[i]
		var res: String = await _apply(_op)
		await get_tree().process_frame
		if _op in ["S", "G", "O", "Q", "T", "F"]:
			await get_tree().create_timer(0.6).timeout  # one poll of the USB trail
		_invariants()
		log.append("%s %s" % [_op, res])
		print("[f237] %d %s: %s" % [i, _op, res])
	out["log"] = log
	out["end"] = {"robots": crew.robots().size(), "starts": starts, "rolled": rolled, "refunds": refunds, "open": _orders().size(),
		"painted": painted.size(), "usb": GameState.flags.get("verdance_usb", []), "cubes": _cubes(), "parts": _parts(), "at": at_site}
	_end()


func _end() -> void:
	out["violations"] = violations
	print("[f237] %d violations" % violations.size())
	if _args.has("--f237-out"):
		var fa := FileAccess.open(str(_args["--f237-out"]), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(out, "\t"))
	SaveManager.finish_write()
	done = true
