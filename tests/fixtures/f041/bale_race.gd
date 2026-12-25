extends RefCounted
## F041 harness: one bale, three takers (Lumi, a Haul Bug, the scale) and a save
## boundary, driven through the game's own code in any order.
##
## Every op is one atomic step of the single-threaded game: "simultaneous" in play
## means the same frame in some order, or inside the 0.3 s window between two
## SphereBales.sync() calls. After every op the bale must be held exactly once
## (or paid exactly once), both live and in what a save would write.
##
## Ops (one letter each, so a failing trace is a short string):
##   F  the Haul Bug is dispatched (SphereCrew._find_haul)
##   H  the Haul Bug reaches the bale (SphereCrew._arrive, mode to_bale)
##   U  the Haul Bug reaches the scale with its load (SphereCrew._arrive, to_depot)
##   L  Lumi presses E beside the bale (Patch._handle_interact)
##   P  Lumi puts his top bale down (Patch.place_top_cube; the 0.2 s drop starts)
##   W  Lumi stands on the scale for one physics tick (Depot feeds from his stack)
##   D  the loose bale rolls onto the scale plate, one Depot physics tick
##   T  every running tween ends (drop lands, intake animation finishes)
##   S  SphereBales.sync()
##   A  SphereBales.adopt_loose() after the rest time
##   X  Lumi is far away / back beside the bale (cubes retire to records and return)
##   R  save, quit, Continue: the world is rebuilt from what the save holds

const HOME := 100
const BALE_M := 9.0  # outside the scale's 6 m keep-out and its pad
const FAR_AWAY_M := 400.0
const CREW_VALUE := 11.0
const LUMI_VALUE := 7.0
const BONUS := 0.5  # the scale's sell factor is 1.5, so a wrong price path shows
const OPS := "FHULPWDTSAXR"

class Yard extends Node3D:
	var launching := false
	var _cubes_root := Node3D.new()
	var depot := Depot.new()
	var fleet: SphereFleet
	var objectives: Objectives
	var events = null
	var field = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)

var host: Node
var origin := "crew"
var yard: Yard
var crew: SphereCrew
var view: SphereBales
var player: Patch
var controls: FeelProbe.FeelInput
var driver: Dictionary
var far := false
var scale_paid: Array[float] = []
var crew_paid: Array[float] = []
var start_cubes := 0.0
var _grid: SphereGrid


func _init(p_host: Node, p_origin: String) -> void:
	host = p_host
	origin = p_origin
	_grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	JunkCube.planet_radius = _grid.radius_m
	GameState.currencies = {"cubes": BigNum.from_float(0.0)}
	EventBus.cube_cashed.connect(_on_scale)
	_build()
	match origin:
		"crew":  # pressed by a Scoopie: a record, shown as a cube beside Lumi
			crew._bale_seq += 1
			var d := _point(BALE_M)
			crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": _grid.cell_at(d), "value": CREW_VALUE, "units": 10.0, "claimed": ""})
			view.sync()
		"adopted":  # Lumi's own bale, already the haulers'
			_lumi_bale()
			view.adopt_loose(SphereBales.ADOPT_REST_S + 0.1)
		"loose":  # Lumi's own bale, adoption still to come
			_lumi_bale()


func close() -> void:
	EventBus.cube_cashed.disconnect(_on_scale)
	_teardown()


func _on_scale(v: BigNum, _at: Vector3) -> void:
	scale_paid.append(v.to_float())


func _on_crew(v: float) -> void:
	crew_paid.append(v)


func _build() -> void:
	yard = Yard.new()
	host.add_child(yard)
	yard._cubes_root.name = "Cubes"
	yard.add_child(yard._cubes_root)
	crew = SphereCrew.new()
	crew.visuals = false
	yard.add_child(crew)
	crew.setup(_grid, SphereCells.new(_grid.cell_count()), null, SphereSurface.new(_grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.world = yard
	crew.bale_cashed.connect(_on_crew)
	view = SphereBales.new()
	view.set_process(false)  # the harness decides when a sync happens
	crew.add_child(view)
	crew.bale_view = view
	view.crew = crew
	var up := _grid.centers[HOME]
	yard.depot.bare = true
	yard.depot.world = yard
	yard.depot.value_bonus = BONUS
	yard.depot.set_physics_process(false)
	yard.add_child(yard.depot)
	yard.depot.global_transform = Transform3D(SphereGrid.frame(up), crew.surface.ground(up))
	player = Patch.new()
	controls = FeelProbe.FeelInput.new()
	player.input = controls
	player.world = yard
	yard.add_child(player)
	player.set_physics_process(false)
	player.sphere = crew.surface
	crew.focus = player
	yard.depot.patch = player
	_stand()
	driver = crew.spawn("haulbug", 0, HOME, HOME)


func _teardown() -> void:
	for tw: Tween in host.get_tree().get_processed_tweens():
		tw.kill()
	yard.free()


func _point(metres: float) -> Vector3:
	var start := _grid.centers[HOME]
	return SphereMath.advance(start, SphereGrid.frame(start).x, metres / crew.surface.radius)[0]


func _stand(metres: float = BALE_M - 1.0) -> void:
	var d := _point(FAR_AWAY_M if far and metres != 0.0 else metres)
	player.global_transform = Transform3D(SphereGrid.frame(d), crew.surface.ground(d))


func _lumi_bale() -> void:
	var cube := JunkCube.create(BigNum.from_float(LUMI_VALUE), SphereBales.bale_info(12.0))
	yard.add_cube(cube)
	var d := _point(BALE_M)
	cube.global_position = crew.surface.ground(d) + d * 0.3
	cube._park(true)


## The physical bale wherever it is free to be taken: a crew cube or a loose one.
func _free_cube() -> JunkCube:
	for n: Node in host.get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if yard.is_ancestor_of(c) and not c.carried and not c.claimed and not c.is_queued_for_deletion():
			return c
	return null


func apply(op: String) -> void:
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
			if not (driver["carry"] as Array).is_empty():
				_move_driver(_grid.centers[HOME])
				driver["mode"] = "to_depot"
				driver["drop"] = ""
				crew._arrive(driver)
		"L":
			if not far:
				controls.interact = true
				player._handle_interact()
				controls.interact = false
		"P":
			if not player.carried.is_empty() and not far:
				player.place_top_cube()
		"W":
			if not far:
				_stand(0.0)
				yard.depot._feed_timer = 0.0
				yard.depot._physics_process(1.0 / 60.0)
				_stand()
		"D":
			var c := _free_cube()
			if c and not far:
				c.global_position = yard.depot.global_position + yard.depot.global_basis.y * 0.3
				yard.depot._feed_timer = 1.0  # this tick is about the plate, not Lumi's stack
				yard.depot._look_t = 0.0  # put there by hand from 9 m off; in play it rolls or falls there
				yard.depot._physics_process(1.0 / 60.0)
		"T":
			for tw: Tween in host.get_tree().get_processed_tweens():
				if tw.is_valid():
					tw.custom_step(10.0)
		"S":
			view.sync()
		"A":
			view.adopt_loose(SphereBales.ADOPT_REST_S + 0.1)
		"X":
			far = not far
			_stand()
		"R":
			_reload(JSON.parse_string(JSON.stringify(snapshot())))


func _move_driver(d: Vector3) -> void:
	(driver["rec"] as Dictionary)["dir"] = d
	if driver["bot"] != null:  # shown beside Lumi: the body is what the crew reads
		(driver["bot"] as SphereBot).dir = d


## What scenes/slice_orbit.gd persist_save() writes for bales: the crew's dict, the
## loose cubes under the world's Cubes node by its own filter, and Lumi's stack.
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
	return {"crew": crew.to_dict(), "cubes": cubes, "lumi": {"carried": player.to_dict()["carried"]}, "far": far}


func saved_count(snap: Dictionary) -> int:
	var n: int = (snap["crew"]["bales"] as Array).size() + (snap["cubes"] as Array).size() + (snap["lumi"]["carried"] as Array).size()
	for r: Dictionary in snap["crew"]["robots"]:
		n += (r["carry"] as Array).size()
	return n


func _reload(snap: Dictionary) -> void:
	_teardown()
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
	view.sync()  # the first sync of the new session


## Every place the bale counts as held right now, and every payment made for it.
func holders() -> Dictionary:
	var records := 0
	var ids: Dictionary = {}
	for b: Dictionary in crew.bales:
		ids[int(b["id"])] = true
		if view.still_owned(int(b["id"])):
			records += 1
	var loose := 0
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.is_queued_for_deletion() and (not c.carried or c.has_meta(Patch.DROP_POSE)):
			loose += 1
	# A cube parked under the bale view with no record behind it can still be picked up.
	var orphans := 0
	for n: Node in view.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.carried and not c.is_queued_for_deletion() and not ids.has(view._cubes.find_key(c)):
			orphans += 1
	return {"records": records, "loose": loose, "orphans": orphans, "lumi": player.carried.size(),
		"cargo": (driver["carry"] as Array).size(), "paid": scale_paid.size() + crew_paid.size()}


## "" when the books balance, else what is wrong.
func audit() -> String:
	var h := holders()
	var total: int = h["records"] + h["loose"] + h["orphans"] + h["lumi"] + h["cargo"] + h["paid"]
	if total != 1:
		return "held %d times %s" % [total, str(h)]
	var saved := saved_count(snapshot())
	if saved + int(h["paid"]) != 1:
		return "a save here holds it %d times with %d paid %s" % [saved, h["paid"], str(h)]
	var wallet := GameState.get_currency("cubes").to_float()
	var paid := 0.0
	for v: float in scale_paid + crew_paid:
		paid += v
	if absf(wallet - paid) > 0.0001:
		return "wallet %.3f, receipts %.3f" % [wallet, paid]
	return ""


## Plays on until the bale is sold: nothing may stay lost.
func drain() -> String:
	if far:
		apply("X")
	for turn: int in 8:
		var h0 := holders()
		if int(h0["paid"]) > 0:
			break
		var steps := "TS"
		if int(h0["lumi"]) > 0:
			steps = "WTS"
		elif int(h0["cargo"]) > 0:
			steps = "UTS"
		elif int(h0["records"]) > 0:
			steps = "TSFH"
		elif int(h0["loose"]) > 0:
			steps = "TSA" if turn < 4 else "TSL"
		for op: String in steps.split(""):
			apply(op)
			var bad := audit()
			if bad != "":
				return "drain %s: %s" % [op, bad]
	var h := holders()
	if int(h["paid"]) != 1:
		return "never sold %s" % str(h)
	var price: float = (scale_paid + crew_paid)[0]
	var raw := CREW_VALUE if origin == "crew" else LUMI_VALUE
	var fair: Array[float] = [raw * yard.depot.sell_factor()]
	if origin == "crew":
		fair.append(raw * Hub.trade_mult())  # a crew bale a Haul Bug sells: the crew's own rate
	for f: float in fair:
		if absf(price - f) < 0.0001:
			return ""
	return "sold for %.3f, expected one of %s" % [price, str(fair)]


## Runs one trace from a fresh world. "" on success, else "op index: reason".
static func run(p_host: Node, p_origin: String, trace: String) -> String:
	var world := new(p_host, p_origin)
	var bad := world.audit()
	if bad != "":
		world.close()
		return "start: " + bad
	for i: int in trace.length():
		world.apply(trace[i])
		bad = world.audit()
		if bad != "":
			world.close()
			return "after %s (step %d): %s" % [trace[i], i + 1, bad]
	bad = world.drain()
	world.close()
	return bad
