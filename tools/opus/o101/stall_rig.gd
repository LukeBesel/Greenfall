extends RefCounted
## O101 stall rig: several bales, every taker and payer on this base, a real frame loop
## that can be stalled, and an independent per-bale ledger.
##
## Ported from the F041 harness (tests/fixtures/f041/bale_race.gd, already on 6762a034).
## New here: six bales with their own identities instead of one, a real Stations node
## (conveyor feeder, belt, recycler) on the same yard, a second scale over the first,
## the real SceneTree loop driven under forced stalls, and Stations.persist_save() in the
## save step.
##
## Identity: every bale has a unique raw value (1000 + i). Whatever holds or pays a bale
## reports its raw value, so a doubled or lost bale shows by id, not only by count.
##
## Atomic ops (synchronous, the game's own calls):
##   F  Haul Bug dispatch (SphereCrew._find_haul)
##   H  Haul Bug reaches its bale (_arrive, to_bale)
##   U  Haul Bug reaches the scale (_arrive, to_depot)
##   L  Lumi presses E by the pile (Patch._handle_interact)
##   P  Lumi puts his top bale down (place_top_cube; 0.2 s drop tween starts)
##   W  Lumi on the scale plate for one Depot tick (feeds from his stack)
##   D  a free bale rolls onto the scale plate (bumped / pushed), one tick of BOTH scales
##   C  a free bale rolls onto the conveyor feeder pad (no tick)
##   S  SphereBales.sync()     A  adopt_loose(rest time)
##   T  every running tween jumps to its end (custom_step 10 s)
##   R  save (real persist filters + Stations.persist_save) and Continue
## Real-loop ops (await frames of the actual SceneTree):
##   Z  three real frames under the current stall settings
## Stall settings (toggles, applied to the next Z):
##   p  SceneTree.paused        l  Loader.active        n  world.launching
##   m  Settings.reduced_motion k  Engine.time_scale 40  q  300 ms OS stall per frame
##                                                          (8 physics ticks per frame)

const HOME := 100
const PILE_M := 9.0
const BONUS := 0.5
const RAW0 := 1000.0
const OPS := "FHULPWDCSATRZ"
const STALLS := "plnmkq"
## Lumi starts at the pile with these origins (one bale each).
const ORIGINS: Array[String] = ["crew", "crew", "adopted", "loose", "loose", "crew"]


class Yard extends Node3D:
	var launching := false
	var _cubes_root := Node3D.new()
	var depot := Depot.new()
	var fleet: SphereFleet
	var objectives: Objectives
	var events = null
	var field = null
	var patch: Patch
	var stations: Stations

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


var host: Node
var yard: Yard
var scale2: Depot  # a second scale over the first (overlapping pads)
var crew: SphereCrew
var view: SphereBales
var player: Patch
var controls: FeelProbe.FeelInput
var driver: Dictionary
var all_ids: Array[int] = []
## id -> Array of [route, price]
var paid: Dictionary = {}
var wallet0 := 0.0
var receipts := 0.0
var gated_receipts: Array[String] = []
var stall := {"p": false, "l": false, "n": false, "m": false, "k": false, "q": false}
var _grid: SphereGrid
var _live_before: Array[int] = []
var _paid_before := 0
var _paid_log: Array[int] = []
var _recycled0 := 0


func _init(p_host: Node) -> void:
	host = p_host
	_grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	JunkCube.planet_radius = _grid.radius_m
	GameState.currencies = {"cubes": BigNum.from_float(0.0), "parts": BigNum.from_float(0.0)}
	GameState.world = {"stations": {"conveyor": true, "recycler": true, "route_n": 2}}
	EventBus.cube_cashed.connect(_on_scale)
	_build()
	for i: int in ORIGINS.size():
		all_ids.append(int(RAW0) + i)
		_seed_bale(ORIGINS[i], RAW0 + i, i)
	view.sync()
	wallet0 = _wallet()


func close() -> void:
	_restore_stall()
	if EventBus.cube_cashed.is_connected(_on_scale):
		EventBus.cube_cashed.disconnect(_on_scale)
	_teardown()


func _wallet() -> float:
	return GameState.get_currency("cubes").to_float()


func _gated() -> bool:
	return bool(stall["l"]) or bool(stall["n"])


func _on_scale(v: BigNum, _at: Vector3) -> void:
	var f := yard.depot.sell_factor()
	var raw := v.to_float() / f
	_pay(roundi(raw), "scale", v.to_float())


func _on_crew(v: float) -> void:
	# A Haul Bug's load is one receipt: the ids are whatever left its cargo (see _crew_ids).
	_crew_pending.append(v)


var _crew_pending: Array[float] = []
var _cargo_before: Array[int] = []
var _manual_before: Array[int] = []


func _pay(id: int, route: String, price: float) -> void:
	receipts += price
	if not paid.has(id):
		paid[id] = []
	(paid[id] as Array).append([route, price])
	_paid_log.append(id)
	if _gated():
		gated_receipts.append("%d by %s while %s" % [id, route, _stall_text()])


func _stall_text() -> String:
	var s := ""
	for k: String in stall:
		if stall[k]:
			s += k
	return s if s != "" else "-"


func _build() -> void:
	yard = Yard.new()
	host.add_child(yard)
	yard._cubes_root.name = "Cubes"
	yard.add_child(yard._cubes_root)
	crew = SphereCrew.new()
	crew.visuals = false
	yard.add_child(crew)
	crew.setup(_grid, SphereCells.new(_grid.cell_count()), null, SphereSurface.new(_grid.radius_m))
	crew.set_process(false)  # the crew's frame loop needs a whole planet; its haul steps are ops
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.world = yard
	crew.bale_cashed.connect(_on_crew)
	view = SphereBales.new()
	crew.add_child(view)
	view.set_process(false)  # on only inside a real-loop op
	crew.bale_view = view
	view.crew = crew
	var up := _grid.centers[HOME]
	var xf := Transform3D(SphereGrid.frame(up), crew.surface.ground(up))
	yard.depot.bare = true
	yard.depot.world = yard
	yard.depot.value_bonus = BONUS
	yard.add_child(yard.depot)
	yard.depot.global_transform = xf
	yard.depot.set_physics_process(false)
	scale2 = Depot.new()  # an outpost scale built over the same plate
	scale2.bare = true
	scale2.world = yard
	scale2.value_bonus = BONUS
	yard.add_child(scale2)
	scale2.global_transform = xf
	scale2.set_physics_process(false)
	player = Patch.new()
	controls = FeelProbe.FeelInput.new()
	player.input = controls
	player.world = yard
	yard.add_child(player)
	yard.patch = player
	player.set_physics_process(false)
	player.sphere = crew.surface
	crew.focus = player
	yard.depot.patch = player
	scale2.patch = player
	# The real Stations as orbit_sites._build_stations places it: feeder frame round the depot.
	var st := Stations.new()
	st.name = "Stations"
	st.world = yard
	st.transform = xf * Transform3D(Basis(), Vector3(0, 0, 1.8))
	yard.add_child(st)
	yard.stations = st
	_machines(false)
	_stand()
	driver = crew.spawn("haulbug", 0, HOME, HOME)


func _machines(on: bool) -> void:
	for n: Node in [yard.stations.conveyor, yard.stations.recycler]:
		if n:
			n.set_physics_process(on)


func _teardown() -> void:
	for tw: Tween in host.get_tree().get_processed_tweens():
		tw.kill()
	yard.free()


func _point(metres: float, side: float = 0.0) -> Vector3:
	var start := _grid.centers[HOME]
	var f := SphereGrid.frame(start)
	var d: Vector3 = SphereMath.advance(start, f.x, metres / crew.surface.radius)[0]
	if side != 0.0:
		d = SphereMath.advance(d, f.z, side / crew.surface.radius)[0]
	return d


func _stand(metres: float = PILE_M - 1.0) -> void:
	var d := _point(metres)
	player.global_transform = Transform3D(SphereGrid.frame(d), crew.surface.ground(d))


func _seed_bale(origin: String, raw: float, i: int) -> void:
	var d := _point(PILE_M, (i - 2.5) * 1.3)
	match origin:
		"crew":
			crew._bale_seq += 1
			crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": _grid.cell_at(d), "value": raw, "units": 10.0, "claimed": ""})
		"adopted", "loose":
			var cube := JunkCube.create(BigNum.from_float(raw), SphereBales.bale_info(12.0))
			yard.add_cube(cube)
			cube.global_position = crew.surface.ground(d) + d * 0.3
			cube._park(true)
			if origin == "adopted":
				view.adopt(cube)
		"stack":
			var cube := JunkCube.create(BigNum.from_float(raw), SphereBales.bale_info(12.0))
			yard.add_cube(cube)
			player.pick_up(cube)


func _free_cube() -> JunkCube:
	for n: Node in host.get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if yard.is_ancestor_of(c) and not c.carried and not c.claimed and not c.is_queued_for_deletion() \
				and not yard.stations.is_ancestor_of(c) and not yard.depot.pad_contains(c.global_position) \
				and not yard.stations.conveyor.pad_contains(c.global_position):
			return c
	return null


func _cargo_ids() -> Array[int]:
	var out: Array[int] = []
	var cargo: Array = driver["carry"]
	var manual: Dictionary = driver.get("manual_raw", {})
	for k: int in cargo.size():
		out.append(roundi(float(manual.get(str(k), cargo[k]))))
	return out


func _queue_ids() -> Array[int]:
	var out: Array[int] = []
	var rc := yard.stations.recycler
	if rc:
		for c: JunkCube in rc.queue:
			if is_instance_valid(c):
				out.append(roundi(c.value.to_float()))
	return out


## Watches payouts that have no per-bale signal: a Haul Bug's load and the recycler.
func _before_step() -> void:
	_cargo_before = _cargo_ids()
	_manual_before.clear()
	for k: String in (driver.get("manual_raw", {}) as Dictionary):
		_manual_before.append(roundi(float(driver["manual_raw"][k])))
	_crew_pending.clear()
	_live_before = live_ids()
	_paid_before = _paid_log.size()
	_recycled0 = int(GameState.stats.get("bales_recycled", 0))


func _after_step() -> void:
	if not _crew_pending.is_empty():
		var left := _cargo_before.duplicate()
		for id: int in _cargo_ids():
			left.erase(id)
		var total := 0.0
		for v: float in _crew_pending:
			total += v
		receipts += total
		var expect := 0.0
		for id: int in left:
			expect += id * (yard.depot.sell_factor() if _manual_before.has(id) else Hub.trade_mult())
		if absf(expect - total) > 0.01:
			paid[-3] = [["crew load %s paid %.3f, fair %.3f" % [str(left), total, expect], total]]
		for id: int in left:
			if not paid.has(id):
				paid[id] = []
			(paid[id] as Array).append(["crew", total / maxf(left.size(), 1.0)])
			_paid_log.append(id)
			if _gated():
				gated_receipts.append("%d by crew while %s" % [id, _stall_text()])
		if left.is_empty():
			paid[-1] = [["crew receipt for nothing", total]]
	var burnt := int(GameState.stats.get("bales_recycled", 0)) - _recycled0
	if burnt > 0:
		# The recycler has no receipt signal: what left every holder this step and
		# was not paid by a scale or a Haul Bug went into the drums.
		var gone := _live_before.duplicate()
		for id: int in live_ids():
			gone.erase(id)
		for i: int in range(_paid_before, _paid_log.size()):
			gone.erase(_paid_log[i])
		for id: int in gone:
			var price := id * float(yard.stations.def("recycler").get("cube_mult", 0.25))
			_pay(id, "recycler", price)
		if gone.size() != burnt:
			paid[-2] = [["recycler count %d vs vanished %d" % [burnt, gone.size()], 0.0]]


func apply(op: String) -> void:
	_before_step()
	match op:
		"F":
			if str(driver["mode"]) != "to_bale":
				crew._find_haul(driver, crew.unit_cell(driver))
		"H":
			if str(driver["mode"]) == "to_bale":
				var bi := crew._bale_index(int(driver["bale"]))
				if bi >= 0:
					var c := view.cube_of(int(crew.bales[bi]["id"]))
					_move_driver(crew.surface.up_at(c.global_position) if c else crew.bales[bi]["dir"])
				crew._arrive(driver)
		"U":
			if not (driver["carry"] as Array).is_empty() and not _gated():
				if str(driver["mode"]) == "to_bale":
					# A loaded driver only turns home after dropping its pickup claim
					# (SphereCrew._unstick: _drop_job, then _deliver_load). Forcing
					# to_depot over a live claim strands that record (F043's note).
					crew._drop_job(driver)
				_move_driver(_grid.centers[HOME])
				driver["mode"] = "to_depot"
				driver["drop"] = ""
				crew._arrive(driver)
		"L":
			controls.interact = true
			player._handle_interact()
			controls.interact = false
		"P":
			if not player.carried.is_empty():
				player.place_top_cube()
		"W":
			_stand(0.0)
			for s: Depot in [yard.depot, scale2]:
				s._feed_timer = 0.0
				s._physics_process(1.0 / 60.0)
			_stand()
		"D":
			var c := _free_cube()
			if c:
				c.global_position = yard.depot.global_position + yard.depot.global_basis.y * 0.3
				for s: Depot in [yard.depot, scale2]:
					s._feed_timer = 1.0
					s._physics_process(1.0 / 60.0)
		"C":
			var c := _free_cube()
			if c:
				var cv := yard.stations.conveyor
				c.global_position = cv._g(cv.hopper_pos() + Vector3(0, 0.3, 0))
		"S":
			view.sync()
		"A":
			view.adopt_loose(SphereBales.ADOPT_REST_S + 0.1)
		"T":
			for tw: Tween in host.get_tree().get_processed_tweens():
				if tw.is_valid():
					tw.custom_step(10.0)
		"R":
			_reload(JSON.parse_string(JSON.stringify(snapshot())))
		_:
			if STALLS.contains(op):
				stall[op] = not stall[op]
				_apply_stall()
	_after_step()


func _move_driver(d: Vector3) -> void:
	(driver["rec"] as Dictionary)["dir"] = d
	if driver["bot"] != null:
		(driver["bot"] as SphereBot).dir = d


## Real frames of the SceneTree: depots, belt, recycler, bale view and tweens all run
## by themselves under the current stall settings.
func frames(n: int = 3) -> void:
	_before_step()
	yard.depot.set_physics_process(true)
	scale2.set_physics_process(true)
	_machines(true)
	view.set_process(true)
	for i: int in n:
		if stall["q"]:
			OS.delay_msec(300)
		await host.get_tree().physics_frame
	await host.get_tree().process_frame
	yard.depot.set_physics_process(false)
	scale2.set_physics_process(false)
	_machines(false)
	view.set_process(false)
	_after_step()


func _apply_stall() -> void:
	host.get_tree().paused = stall["p"]
	Loader.active = stall["l"]
	yard.launching = stall["n"]
	Settings.reduced_motion = stall["m"]
	Engine.time_scale = 40.0 if stall["k"] else 1.0


func _restore_stall() -> void:
	for k: String in stall:
		stall[k] = false
	_apply_stall()


## What a save writes: slice_orbit.persist_save()'s cube filter, the crew's dict, Lumi's
## stack and the real Stations.persist_save() held list.
func snapshot() -> Dictionary:
	var cubes: Array = []
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c == null or c.claimed:
			continue
		if c.carried and not c.has_meta(Patch.DROP_POSE):
			continue
		var cd := c.to_dict()
		var at: Vector3 = (c.get_meta(Patch.DROP_POSE) as Transform3D).origin if c.carried else c.global_position
		cd["pos"] = [at.x, at.y, at.z]
		cubes.append(cd)
	yard.stations.persist_save()
	var st: Dictionary = (GameState.world["stations"] as Dictionary).duplicate(true)
	return {"crew": crew.to_dict(), "cubes": cubes, "lumi": {"carried": player.to_dict()["carried"]}, "stations": st}


func saved_ids(snap: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for b: Dictionary in snap["crew"]["bales"]:
		out.append(roundi(float(b.get("raw", b["value"]))))
	for r: Dictionary in snap["crew"]["robots"]:
		var manual: Dictionary = r.get("manual_raw", {})
		var carry: Array = r["carry"]
		for k: int in carry.size():
			out.append(roundi(float(manual.get(str(k), carry[k]))))
	for cd: Dictionary in snap["cubes"]:
		out.append(roundi(BigNum.from_serialized(cd["value"]).to_float()))
	for cd: Dictionary in snap["lumi"]["carried"]:
		out.append(roundi(BigNum.from_serialized(cd["value"]).to_float()))
	for cd: Dictionary in snap["stations"].get("held", []):
		out.append(roundi(BigNum.from_serialized(cd["value"]).to_float()))
	return out


func _reload(snap: Dictionary) -> void:
	var keep := stall.duplicate()
	_teardown()
	GameState.world = {"stations": snap["stations"]}
	_build()
	for cd: Dictionary in snap["cubes"]:
		var c := JunkCube.from_dict(cd)
		yard.add_cube(c)
		var p: Array = cd["pos"]
		c.global_position = Vector3(p[0], p[1], p[2])
		c._park(true)
	crew.from_dict(snap["crew"])
	driver = crew.units[0]
	player.restore_cargo(snap["lumi"])
	_stand()
	view.sync()
	stall = keep
	_apply_stall()


## Every bale held right now, by id.
func live_ids() -> Array[int]:
	var out: Array[int] = []
	var ids: Dictionary = {}
	for b: Dictionary in crew.bales:
		ids[int(b["id"])] = true
		if view.still_owned(int(b["id"])):
			out.append(roundi(float(b.get("raw", b["value"]))))
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.is_queued_for_deletion() and (not c.carried or c.has_meta(Patch.DROP_POSE)):
			out.append(roundi(c.value.to_float()))
	for n: Node in view.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.carried and not c.is_queued_for_deletion() and not ids.has(view._cubes.find_key(c)):
			out.append(roundi(c.value.to_float()))
	for c: JunkCube in player.carried:
		out.append(roundi(c.value.to_float()))
	out.append_array(_cargo_ids())
	var cv := yard.stations.conveyor
	for dest: String in cv.lines:
		for it: Dictionary in (cv.lines[dest] as Conveyor.Line).items:
			if is_instance_valid(it["cube"]):
				out.append(roundi((it["cube"] as JunkCube).value.to_float()))
	if cv._pending and is_instance_valid(cv._pending):
		out.append(roundi(cv._pending.value.to_float()))
	out.append_array(_queue_ids())
	return out


func paid_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in paid:
		for p: Array in paid[id]:
			out.append(id)
	return out


func _diff(have: Array[int]) -> String:
	var want := all_ids.duplicate()
	var extra: Array[int] = []
	for id: int in have:
		if want.has(id):
			want.erase(id)
		else:
			extra.append(id)
	if want.is_empty() and extra.is_empty():
		return ""
	return "missing %s, extra %s" % [str(want), str(extra)]


## "" when every bale is held or paid exactly once, live and in a save, and the wallet
## moved by exactly the receipts.
func audit() -> String:
	var p := paid_ids()
	var live := live_ids()
	live.append_array(p)
	var bad := _diff(live)
	if bad != "":
		return "live: " + bad
	var saved := saved_ids(snapshot())
	saved.append_array(p)
	bad = _diff(saved)
	if bad != "":
		return "save: " + bad
	if absf(_wallet() - wallet0 - receipts) > 0.01:
		return "wallet moved %.3f, receipts %.3f" % [_wallet() - wallet0, receipts]
	if not gated_receipts.is_empty():
		return "paid while held: " + ", ".join(gated_receipts)
	return ""


## Ends the stalls and plays on until every bale is paid; then checks each price.
func drain() -> String:
	_restore_stall()
	Engine.time_scale = 40.0  # play on quickly: a belt trip is several seconds
	for turn: int in 30:
		if paid_ids().size() >= all_ids.size():
			break
		var steps := "TSZ"
		if not player.carried.is_empty():
			steps = "WTZ"
		elif not (driver["carry"] as Array).is_empty():
			steps = "UTS"
		elif _has_record():
			steps = "TSFHZ"
		elif _free_cube() != null:
			steps = "DTZ" if turn % 2 == 0 else "LWTZ"
		if OS.has_environment("O101_VERBOSE"):
			print("[o101] drain %d %s mode %s bale %s carry %s recs %s lumi %d free %s" % [turn, steps, driver["mode"], driver["bale"], driver["carry"],
				str(crew.bales.map(func(b: Dictionary) -> Array: return [b["id"], b.get("raw", b["value"]), b["claimed"], view.still_owned(int(b["id"]))])), player.carried.size(), _free_cube()])
		for op: String in steps.split(""):
			if op == "Z":
				await frames(8)
			else:
				apply(op)
			var bad := audit()
			if bad != "":
				return "drain %s: %s" % [op, bad]
	Engine.time_scale = 1.0
	if paid_ids().size() != all_ids.size():
		return "never sold: live %s paid %s" % [str(live_ids()), str(paid)]
	return prices()


func _has_record() -> bool:
	for b: Dictionary in crew.bales:
		if view.still_owned(int(b["id"])):
			return true
	return false


## Each bale paid a fair price for the route that took it.
func prices() -> String:
	var f := yard.depot.sell_factor()
	var cm := float(yard.stations.def("recycler").get("cube_mult", 0.25))
	for id: int in paid:
		if id < 0:
			return str(paid[id])
		for p: Array in paid[id]:
			var price: float = p[1]
			var fair: Array[float] = []
			match str(p[0]):
				"scale":
					fair = [id * f]
				"recycler":
					fair = [id * cm]
				"crew":
					fair = [id * Hub.trade_mult(), id * f]
			var ok := false
			for x: float in fair:
				ok = ok or absf(price - x) < 0.01
			if str(p[0]) == "crew":
				ok = true  # a load is one receipt; its sum is checked when it is paid (_after_step)
			if not ok:
				return "bale %d paid %.3f by %s, expected one of %s" % [id, price, p[0], str(fair)]
	return ""


## One trace from a fresh world. "" on success, else "step: reason".
static func run(p_host: Node, trace: String) -> String:
	var w := new(p_host)
	var bad := w.audit()
	if bad != "":
		w.close()
		return "start: " + bad
	for i: int in trace.length():
		if trace[i] == "Z":
			await w.frames()
		else:
			w.apply(trace[i])
		bad = w.audit()
		if bad != "":
			w.close()
			return "after %s (step %d): %s" % [trace[i], i + 1, bad]
	bad = await w.drain()
	w.close()
	return bad
