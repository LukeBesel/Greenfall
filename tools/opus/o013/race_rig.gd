extends Node
## O013 rig: one start yard with the real machines, Lumi and the real save path, played frame by
## frame. A fixture stands in for scenes/slice.gd (Yard below: the members SliceOrbit, Stations,
## Depot and Patch read) and for the globe's ground (a flat floor at y = 0, JunkCube.planet_radius
## left at 0). Everything that moves or pays a bale is production code: Patch (chest press, lift,
## depot feed), Depot (intake + payout), Stations / Conveyor / AutoBaler / Recycler (built through
## OrbitSites._build_stations), SliceOrbit.persist_save / restore_world, SaveManager.save_game
## (the autosave's background write) and SaveManager.load_game.
##
## Scenario (60 fixed frames a second, seed fixed):
##   f0   three bales with distinct values on the conveyor pad (route: every 2nd to the recycler),
##        the auto-baler gets 14 units (one bale's worth, it presses at once),
##        Lumi's chest is filled and the bale press starts (Patch.start_cube).
##   f90  Lumi lifts the bale his press ejected (Patch.pick_up).
##   f120 Lumi stands on the scale's plate: Depot._feed_player pops it and pays.
##   f170 Lumi steps off.
## Every bale has a distinct value, so the value is its identity in the ledger.

const DT: float = 1.0 / 60.0
const SEED: int = 1301
const BELT_VALUES: Array[float] = [101.0, 203.0, 307.0, 409.0, 503.0]
const ACT_LIFT: int = 90
const ACT_FEED: int = 120
const ACT_OFF: int = 170


class Yard extends Node3D:
	var _cubes_root: Node3D
	var patch: Patch
	var field: SphereField
	var garden: Garden
	var hex_levels: HexLevels
	var events: Node
	var depot: Depot
	var stations: Stations
	var so: SliceOrbit  # not "orbit": Stations._seat_on_globe would move the baler onto the globe
	var launching: bool = false

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)

	func persist_save() -> void:  # = scenes/slice.gd persist_save
		so.persist_save()


## A: Lumi sells his bale at the scale (Depot), the belt routes every 2nd bale to the recycler.
## B: Lumi feeds his bale to the recycler by hand (its intake plate), every belt bale goes there
##    too (route 1: the recycler's queue fills, the incline belt waits at its top).
## C: Lumi drops his bale on the conveyor's pad (route every 2nd).
var variant: String = "A"
var yard: Yard
var so: SliceOrbit
var sites: OrbitSites
var player: Patch
var frame: int = 0
var trace: Array[String] = []
## Independent ledger: every bale identity (value) that left the game this run, with where it went
## ("depot" / "recycler") and the frame. Built from what the machines hold frame by frame and the
## stats the payouts bump, never from the payout code's own numbers.
var fates: Array = []
var _last: Dictionary = {}  # identity -> location last frame
var _last_stats: Array = [0, 0]
var _sf: float = 1.0


## Builds the yard. fresh: the scenario's starting state; else Continue from GameState (loaded).
func build(fresh: bool, lumi_at: Vector3 = Vector3(-4.0, 0.0, 4.0)) -> void:
	seed(SEED)
	yard = Yard.new()
	yard.name = "O013Yard"
	add_child(yard)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var fs := CollisionShape3D.new()
	fs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(fs)
	yard.add_child(floor_body)
	yard._cubes_root = Node3D.new()
	yard._cubes_root.name = "Cubes"
	yard.add_child(yard._cubes_root)
	yard.hex_levels = HexLevels.new()
	yard.hex_levels.world = yard
	yard.add_child(yard.hex_levels)
	so = SliceOrbit.new()
	so.w = yard
	yard.so = so
	yard.add_child(so)
	yard.add_to_group("persist")
	so.day = OrbitDay.new()
	yard.add_child(so.day)
	so.crews = OrbitCrews.new()
	yard.add_child(so.crews)
	so.cam = SphereCam.new()
	yard.add_child(so.cam)
	var g := OrbitPlanet.new()
	yard.add_child(g)
	so.globe = g
	g.grid = SphereGrid.for_hex_size(3)
	g.terrain = SphereTerrain.new(g.grid)
	g.planet = PlanetData.new(4471, 3)
	g.cells = SphereCells.new(g.grid.cell_count())
	g.planet.junk = g.cells.junk.duplicate()
	g.planet.state = g.cells.state.duplicate()
	g.field = SphereField.new(g.grid, g.terrain, g.cells)
	yard.field = g.field
	player = Patch.new()
	yard.patch = player
	player.world = yard
	yard.add_child(player)
	player.set_physics_process(false)  # the rig moves him (teleports) and runs his press per frame
	player.sphere = SphereSurface.new(g.grid.radius_m)
	player.sphere.height_fn = g.terrain.height
	player.global_position = Vector3(-4.0, 0.0, 4.0)
	var dep := Depot.new()
	dep.name = "Depot"
	dep.world = yard
	dep.patch = player
	dep.position = Vector3(0, 0, -1.8)  # Stations then stands at the origin (the flat layout)
	yard.depot = dep
	yard.add_child(dep)
	sites = OrbitSites.new()
	sites.so = so
	yard.add_child(sites)
	if fresh:
		GameState.upgrades["baler"] = 1  # Lumi's bale press (Pace.baler_unlocked)
		GameState.world["stations"] = {"conveyor": true, "recycler": true, "route_n": 1 if variant == "B" else 2, "route_count": 0,
			"baler": {"pos": [-5.8, -2.2]}}
	sites._build_stations()  # OrbitSites builds Stations before SliceOrbit.restore_world (slice_orbit.gd)
	yard.stations = sites.stations
	if fresh:
		var hp: Vector3 = yard.stations.conveyor._g(yard.stations.conveyor.hopper_pos())
		for i: int in (5 if variant == "B" else 3):
			var c := JunkCube.create(BigNum.from_float(BELT_VALUES[i]), {"fill": 0.8 + 0.05 * i, "volume": 9.0 + i,
				"dominant": ["metal", "glass", "plastic", "metal", "rubber"][i], "colors": [Color(0.5, 0.5, 0.5)]})
			yard.add_cube(c)
			c.global_position = hp + Vector3(0.0, 0.4 + 0.7 * i, 0.0)
		yard.stations.baler.accept({"metal": 9.0, "plastic": 5.0}, yard.stations.baler.global_position)
		player.compartment.add("metal", player.capacity())
		player.start_cube()
	else:
		# restore_world puts Lumi on the globe's ground (SphereMotor.place). The rig's yard is a flat
		# fixture, so he is put back where he stood when the save was made (only his position).
		player.sphere_motor = SphereMotor.new(player.sphere)
		so.restore_world()
		player.global_position = lumi_at


func teardown() -> void:
	if yard:
		yard.remove_from_group("persist")
		remove_child(yard)
		yard.free()
	yard = null
	so = null
	sites = null
	player = null


## The player's part of frame f (the rig's input), then one real engine frame. A policy, not a
## fixed timeline, so a Continue that undid part of it (a press cancelled by the load) plays the
## same intent on: press a full chest, lift his bale (from f90), carry it onto the scale (from
## f120), step off once it is in.
func act(f: int) -> void:
	if player._cubing > 0.0:
		player._handle_cubing(DT)  # Patch._physics_process runs this every tick
		return
	if player.compartment.fill > 0.0001:
		player.start_cube()  # a full chest after Continue: he presses again
		return
	var target := _target()
	var on_pad := player.global_position.distance_to(target) < 0.05
	if player.carried.is_empty():
		if on_pad and f >= ACT_OFF:
			player.global_position = Vector3(-4.0, 0.0, 4.0)
		elif not on_pad and f >= ACT_LIFT:
			var c := _lumi_bale()
			if c:
				player.pick_up(c)
	elif not on_pad and f >= ACT_FEED:
		player.global_position = target


## Where Lumi stands to hand his bale over (per variant).
func _target() -> Vector3:
	match variant:
		"B":
			return yard.stations.recycler.to_global(Recycler.PAD_LOCAL) + Vector3(0, 0.1, 0)
		"C":
			return yard.stations.conveyor._g(yard.stations.conveyor.hopper_pos()) + Vector3(0, 0.1, 0)
	return yard.depot.global_position + Vector3(0, 0.1, 0)


## Lumi's own bale: the loose cube whose value is not a belt or baler bale.
func _lumi_bale() -> JunkCube:
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.carried and not c.claimed and not c.is_queued_for_deletion() and not is_belt_value(c.value.to_float()) and c.global_position.distance_to(player.global_position) < 4.0:
			return c
	return null


static func is_belt_value(v: float) -> bool:
	for b: float in BELT_VALUES:
		if absf(b - v) < 0.001:
			return true
	return false


## True when nothing is in a machine and Lumi is idle (all payouts that will happen have happened).
func quiet() -> bool:
	var s := yard.stations
	if s.conveyor._pending != null:
		return false
	for dest: String in s.conveyor.lines:
		if not (s.conveyor.lines[dest] as Conveyor.Line).items.is_empty():
			return false
	if s.recycler.busy() or not s.baler.idle() or s.baler._ejecting != null or s.baler._bale != null:
		return false
	if s.baler.store_fill >= s.baler.bale_cap():
		return false
	if player._cubing > 0.0 or not player.carried.is_empty() or player.compartment.fill > 0.0001:
		return false
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.claimed and not c.carried and (s.conveyor.pad_contains(c.global_position) or yard.depot.pad_contains(c.global_position) or s.recycler.pad_contains(c.global_position)):
			return false
	return true


## Every bale the game still holds, by value (identity), and where.
func holdings() -> Array:
	var out: Array = []
	var s := yard.stations
	for n: Node in yard._cubes_root.get_children():
		var c := n as JunkCube
		if c and not c.is_queued_for_deletion() and not c.claimed:
			out.append(["loose", snappedf(c.value.to_float(), 0.001)])
	for c: JunkCube in player.carried:
		out.append(["carried", snappedf(c.value.to_float(), 0.001)])
	if player.compartment.fill > 0.0001:
		out.append(["chest", snappedf(player.compartment.fill, 0.001)])
	for d: Dictionary in s.conveyor.held_dicts():
		out.append(["belt:" + str(d.get("belt_to", "")), snappedf(BigNum.from_serialized(d["value"]).to_float(), 0.001)])
	for d: Dictionary in s.recycler.held_dicts():
		out.append(["recycler", snappedf(BigNum.from_serialized(d["value"]).to_float(), 0.001)])
	for d: Dictionary in s.baler.held_dicts():
		out.append(["baler", snappedf(BigNum.from_serialized(d["value"]).to_float(), 0.001)])
	if float(s.baler.to_dict()["fill"]) > 0.0001:
		out.append(["baler_store", snappedf(s.baler.to_dict()["fill"], 0.001)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return str(a) < str(b))
	return out


func _where() -> Dictionary:
	var at: Dictionary = {}
	for h: Array in holdings():
		if h[0] in ["chest", "baler_store"]:
			continue
		var key := str(h[1])
		if at.has(key):
			at[key + "#dup"] = h[0]
			trace.append("f%d two copies of %s: %s and %s" % [frame, key, at[key], h[0]])
		else:
			at[key] = h[0]
	return at


func start_tracking() -> void:
	_sf = yard.depot.sell_factor()
	_last = _where()
	_last_stats = [int(GameState.stats.get("cubes_cashed", 0)), int(GameState.stats.get("bales_recycled", 0))]


func _track() -> void:
	var now := _where()
	var st := [int(GameState.stats.get("cubes_cashed", 0)), int(GameState.stats.get("bales_recycled", 0))]
	var gone: Array = []
	for key: String in _last:
		if not now.has(key):
			gone.append(key)
	var cashed: int = st[0] - _last_stats[0]
	var recycled: int = st[1] - _last_stats[1]
	for key: String in gone:
		var to := "recycler" if _last[key] == "recycler" else "depot"
		fates.append([key, to, frame])
		if to == "recycler":
			recycled -= 1
		else:
			cashed -= 1
	if cashed != 0 or recycled != 0:
		trace.append("f%d payouts %d/%d without a bale leaving (or a bale left unpaid)" % [frame, cashed, recycled])
	_last = now
	_last_stats = st


func ledger() -> Dictionary:
	return {
		"cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.001),
		"parts": snappedf(GameState.get_currency("parts").to_float(), 0.001),
		"cubes_cashed": int(GameState.stats.get("cubes_cashed", 0)),
		"bales_recycled": int(GameState.stats.get("bales_recycled", 0)),
		"cubes_made": int(GameState.stats.get("cubes_made", 0)),
		"station_bales": int(GameState.stats.get("station_bales", 0)),
		"route_count": yard.stations.route_count,
		"holdings": holdings(),
	}


## Plays frames [from, to) with the scenario's actions, one engine physics+process frame each.
func play(from: int, to: int) -> void:
	for f: int in range(from, to):
		frame = f
		act(f)
		await get_tree().physics_frame
		await get_tree().process_frame
		_track()


## Plays on (no more actions past the scenario's) until the yard is quiet, then 60 more frames.
func drain(from: int, limit: int = 3000) -> int:
	var f: int = from
	var calm: int = 0
	while f < from + limit and calm < 60:
		frame = f
		act(f)
		await get_tree().physics_frame
		await get_tree().process_frame
		_track()
		calm = calm + 1 if quiet() else 0
		f += 1
	return f


## The autosave's own call: SaveManager.save_game(gather, background) and its finished write.
static func autosave() -> bool:
	var ok := SaveManager.save_game(true, true)
	SaveManager.finish_write()
	return ok
