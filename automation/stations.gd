class_name Stations
extends Node3D
## Bale automation and "remove it for good" at the base. Owns three optional machines:
##   Conveyor feeder (automation/conveyor.gd): hopper pad + belt into the depot scale.
##   Auto-baler (automation/auto_baler.gd): a field press cleaner robots tip their hoppers into.
##   Recycler (automation/recycler.gd): shreds and smelts bales into bolts + building stock.
## Bought in the Hub tab (ui/stations_panel.gd). State: GameState.world["stations"].
## Robots call the static hooks (claim_dump / dump_step / haul_drop / on_feeder).
## Dev hooks: --stations=all (or conveyor,baler,recycler) builds them free, --route=N sets auto-route,
## --stations-demo puts bales on the belts, --stations-pose=K freezes the baler at press progress K.

## Where the feeder's hopper pad and the recycler stand, in this node's frame (the scale is at
## (0, 0, -1.8)). A base with "stations" and "recycler" anchors says so itself (seat).
const HOPPER_POS := Vector3(6.4, 0.0, -0.2)
const RECYCLER_POS := Vector3(8.6, 0.0, -4.5)
## Without those anchors (VerdanceSite.CAMP_YARDS).
const CAMP_HOPPER_POS := Vector3(7.0, 0.0, -0.8)
const CAMP_RECYCLER_POS := Vector3(7.0, 0.0, -4.8)
const SCALE_POS := Vector3(0.0, 0.0, -1.8)
const DEMO_BALER_POS := Vector3(-5.8, 0.0, -2.2)
const FRONTIER_REFRESH_MS := 3000
## Auto-route settings: 0 = off, N = every Nth bale on the feeder goes to the recycler.
const ROUTES: Array[int] = [0, 4, 2, 1]

var hopper_at := HOPPER_POS
var recycler_at := RECYCLER_POS
var world: Node
var data: Dictionary = {}
var conveyor: Conveyor
var baler: AutoBaler
var recycler: Recycler
var route_n: int = 0
var route_count: int = 0
var _frontier := Vector3.ZERO
var _frontier_until := 0


func _ready() -> void:
	add_to_group("stations")
	add_to_group("persist")
	data = Economy.read_json("res://data/stations.json")
	var st: Dictionary = state()
	route_n = int(st.get("route_n", 0))
	route_count = int(st.get("route_count", 0))
	if DevHooks.has("stations"):
		var which: String = DevHooks.get_s("stations", "all")
		for id: String in ["conveyor", "recycler"]:
			if which == "all" or which == "1" or id in which:
				st[id] = true
		if (which == "all" or which == "1" or "baler" in which) and not st.has("baler"):
			st["baler"] = {"pos": [DEMO_BALER_POS.x, DEMO_BALER_POS.z]}
		if DevHooks.has("route"):
			route_n = int(DevHooks.get_f("route", 2.0))
	if st.get("conveyor", false):
		_spawn_conveyor()
	if st.get("recycler", false):
		_spawn_recycler()
	if st.has("baler"):
		var p: Array = st["baler"].get("pos", [DEMO_BALER_POS.x, DEMO_BALER_POS.z])
		_spawn_baler(Vector3(float(p[0]), 0.0, float(p[1])), false)
		baler.restore(st["baler"])
	_restore_held(st.get("held", []))
	st.erase("held")
	if DevHooks.has("stations-demo"):
		_demo_feed.call_deferred()


## Stands the hopper and the recycler on these spots (this node's frame), the belts between them.
## Bales riding the belts keep their place on them.
func seat(hopper: Vector3, recycler_spot: Vector3) -> void:
	hopper.y = 0.0
	recycler_spot.y = 0.0
	if hopper.is_equal_approx(hopper_at) and recycler_spot.is_equal_approx(recycler_at):
		return
	hopper_at = hopper
	recycler_at = recycler_spot
	if recycler:
		recycler.position = recycler_at
	if conveyor:
		var held: Array = conveyor.held_dicts()
		remove_child(conveyor)
		conveyor.queue_free()
		conveyor = null
		_spawn_conveyor()
		_restore_held(held)


static func of(n: Node) -> Stations:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().get_first_node_in_group("stations") as Stations


## [camp] Whether machine `id` ("conveyor", "auto_baler", "recycler") stands at this base, from
## the saved state (works without the scene: Economy uses it to lock the machine upgrades).
static func built_in_state(id: String) -> bool:
	var st: Variant = GameState.world.get("stations")
	if not (st is Dictionary):
		return false
	match id:
		"conveyor", "recycler":
			return bool((st as Dictionary).get(id, false))
		"auto_baler", "baler":
			return (st as Dictionary).has("baler")
	return false


func state() -> Dictionary:
	if not GameState.world.has("stations"):
		GameState.world["stations"] = {}
	return GameState.world["stations"]


func def(id: String) -> Dictionary:
	return data.get(id, {})


func hub_level() -> int:
	if world and world.get("hub") != null:
		return int(world.hub.level)
	return int(GameState.world.get("hub_level", 1))


## Upgrade multipliers (data/upgrades.json tab "hub"; bases of 1.0 in data/patch.json).
static func belt_mult() -> float:
	return maxf(Economy.stat("belt_speed"), 0.1)


static func baler_mult() -> float:
	return maxf(Economy.stat("baler_speed"), 0.1)


static func yield_mult() -> float:
	return maxf(Economy.stat("recycler_yield"), 0.1)


# --- Building ----------------------------------------------------------------------

func built(id: String) -> bool:
	match id:
		"conveyor":
			return conveyor != null
		"auto_baler":
			return baler != null
		"recycler":
			return recycler != null
	return false


## "" when it can be built now, else why not.
func block_reason(id: String) -> String:
	if built(id):
		return tr("Built.")
	# Research gate. Runs after built() so stations already standing in older saves (or placed by
	# the --stations dev hook) stay usable.
	if Research.exists(id) and not Research.has(id):
		return tr("Requires research: %s.") % tr(str(Research.def(id).get("name", id)))
	var d: Dictionary = def(id)
	if not Hub.can_pay(d.get("cost", {})):
		# TRANSLATORS: %s is the planet's money in a sentence: cubes, glass, salt, ice or ingots.
		return tr("Not enough %s or Parts.") % Currencies.local_unit()  # [money] [planets-money]
	return ""


func build(id: String) -> bool:
	if block_reason(id) != "":
		return false
	if not Hub.pay(def(id).get("cost", {})):
		return false
	var st: Dictionary = state()
	match id:
		"conveyor":
			st["conveyor"] = true
			_spawn_conveyor()
			conveyor.build_in()
			EventBus.toast.emit(tr("Conveyor Feeder online. Drop bales on the yellow pad."), "story")
			MachineReveal.reveal(world, tr(str(def("conveyor").get("name", "Conveyor Feeder"))), hopper_at, false)  # [camp]
		"recycler":
			st["recycler"] = true
			_spawn_recycler()
			recycler.build_in()
			EventBus.toast.emit(tr("Recycler lit. Bales that go in here come out as Parts."), "story")
			MachineReveal.reveal(world, tr(str(def("recycler").get("name", "Recycler"))), recycler_at, false)  # [camp]
		"auto_baler":
			var p := _baler_destination(true)
			_spawn_baler(p, true)
			st["baler"] = baler.to_dict()
			EventBus.toast.emit(tr("Auto-baler placed where the trash starts. Cleaners will tip their loads into it."), "story")
			MachineReveal.reveal(world, tr(str(def("auto_baler").get("name", "Auto-baler"))), p, false)  # [camp] it lands out at the frontier: follow the trail
	Audio.play("buy", 1.0, -2.0)
	return true


## The Build panel refreshes four times a second. Share the region scan
## between previews, but always check the live frontier before charging.
func _baler_destination(fresh := false) -> Vector3:
	var now := Time.get_ticks_msec()
	if fresh or now >= _frontier_until:
		_frontier = frontier_pos()
		_frontier_until = now + FRONTIER_REFRESH_MS
	return _frontier


func baler_at_frontier() -> bool:
	return baler != null and _baler_at(_baler_destination())


func _baler_at(destination: Vector3) -> bool:
	# The target is in the yard's tangent plane. The actual machine sits
	# on the terrain below it, or may still be descending onto the spot.
	return OrbitUp.ground_dist(baler.global_position, to_global(destination)) < 0.5


## Moves the auto-baler to the current cleaning frontier (small fee).
func relocate_baler() -> bool:
	if baler == null or not baler.idle():
		return false
	var destination := _baler_destination(true)
	if _baler_at(destination) or not Hub.pay(def("auto_baler").get("relocate_cost", {})):
		return false
	_spawn_baler(destination, true)
	state()["baler"] = baler.to_dict()
	return true


## A clean, open spot next to the most junk: the clean (or yard) hex closest to the centroid of
## what is left, weighted by remaining junk.
func frontier_pos() -> Vector3:
	if world == null or world.get("field") == null:
		return DEMO_BALER_POS
	if world.get("field") is SphereField:  # [orbD] the globe: the start hub's region only (Stations-local)
		return _frontier_on_globe()
	var field: HexField = world.field
	var c := Vector3.ZERO
	var wsum: float = 0.0
	for id: int in field.hex_count():
		if field.hex_hub[id] != 0 or field.is_clean(id) or field.is_water(id):
			continue
		var w: float = 1.0 - field.removed_fraction(id)
		c += field.hex_center(id) * w
		wsum += w
	if wsum <= 0.0:
		return DEMO_BALER_POS
	c /= wsum
	var best: int = -1
	var best_d: float = INF
	for id: int in field.hex_count():
		if field.hex_hub[id] == 2 or field.is_water(id) or not field.is_clean(id):
			continue
		var hc: Vector3 = field.hex_center(id)
		if hc.length() < 9.0:
			continue  # keep the base yard free
		var d: float = hc.distance_squared_to(c)
		if d < best_d:
			best_d = d
			best = id
	if best < 0:
		var dir: Vector3 = Vector3(c.x, 0, c.z).normalized()
		return dir * 10.0 if dir != Vector3.ZERO else DEMO_BALER_POS
	var p: Vector3 = field.hex_center(best)
	return Vector3(p.x, 0.0, p.z)


func _spawn_conveyor() -> void:
	if conveyor:
		return
	conveyor = Conveyor.new()
	conveyor.name = "Conveyor"
	conveyor.stations = self
	add_child(conveyor)
	if recycler:
		conveyor.add_recycler_line()


func _spawn_recycler() -> void:
	if recycler:
		return
	recycler = Recycler.new()
	recycler.name = "Recycler"
	recycler.stations = self
	recycler.position = recycler_at
	add_child(recycler)
	if conveyor:
		conveyor.add_recycler_line()


func _spawn_baler(pos: Vector3, animate: bool) -> void:
	if baler == null:
		baler = AutoBaler.new()
		baler.name = "AutoBaler"
		baler.stations = self
		add_child(baler)
	if animate and not (world and world.get("field") is SphereField):
		baler.drop_at(pos)
	else:
		baler.place(pos)
		_seat_on_globe(baler)  # [orbD]


# --- Routing -----------------------------------------------------------------------

## Where the next bale on the feeder goes: "recycler" every Nth bale (if built), else "depot".
func next_route(advance: bool = true) -> String:
	if recycler == null or route_n <= 0:
		return "depot"
	var next := route_count + 1
	if advance:
		route_count = next
	return "recycler" if next % route_n == 0 else "depot"


func cycle_route() -> void:
	var i: int = ROUTES.find(route_n)
	route_n = ROUTES[(i + 1) % ROUTES.size()]
	route_count = 0
	state()["route_n"] = route_n


static func route_text(n: int) -> String:
	match n:
		0:
			return TranslationServer.translate("Off: every bale to the scale")
		1:
			return TranslationServer.translate("All bales to the recycler")
		2:
			return TranslationServer.translate("Every 2nd bale to the recycler")
		3:
			return TranslationServer.translate("Every 3rd bale to the recycler")
	return TranslationServer.translate("Every %dth bale to the recycler") % n


# --- Robot hooks (robots/robot.gd) ----------------------------------------------------

## Cleaner with a full hopper: head for the auto-baler instead of baling on the spot.
static func claim_dump(r: Robot) -> bool:
	# Only cleaners tip into the baler: a Skimmer (or a Multibot on another job) would set
	# dump_to that its think step never reads and loop at the shore forever.
	if r.role() != "clean":
		return false
	var s: Stations = of(r)
	if s == null or s.baler == null or r.hopper.is_empty() or r.hopper.pending > 0.0:
		return false
	if not s.baler.can_accept(r.hopper.fill):
		return false
	if r.global_position.distance_to(s.baler.global_position) > float(s.def("auto_baler").get("service_range", 34.0)):
		return false
	r.set_meta("dump_to", s.baler)
	return true


## One think step while driving to the auto-baler. Tips the hopper on arrival.
static func dump_step(r: Robot) -> Vector3:
	var b: AutoBaler = r.get_meta("dump_to", null) as AutoBaler
	if b == null or not is_instance_valid(b) or r.hopper.is_empty():
		r.remove_meta("dump_to")
		return Vector3.ZERO
	var m: Vector3 = r._steer(b.dump_point(), 0.8)
	if m == Vector3.ZERO:
		var from: Vector3 = r.global_position + (s_up(r) * 0.8)  # [orbD] local up
		b.accept(r.hopper.take_all(), from)
		r._busy = 1.0
		r.remove_meta("dump_to")
		GameState.inc_stat("robot_dumps")
	return m


## Hauler drop-off: the conveyor hopper when it is closer than the scale.
static func haul_drop(r: Node3D, depot_pos: Vector3) -> Vector3:
	var s: Stations = of(r)
	if s == null or s.conveyor == null:
		return depot_pos
	if s.world and s.world.get("depot") != null and (s.world.depot as Depot).pad_contains(r.global_position):
		return depot_pos
	var hp: Vector3 = s.conveyor._g(s.conveyor.hopper_pos())  # [orbD] world point
	if r.global_position.distance_squared_to(hp) < r.global_position.distance_squared_to(depot_pos):
		return hp
	return depot_pos


## True for bales sitting on a feeder pad (haulers leave those alone).
static func on_feeder(c: JunkCube) -> bool:
	var s: Stations = of(c)
	if s == null:
		return false
	return (s.conveyor != null and s.conveyor.pad_contains(c.global_position)) \
		or (s.recycler != null and s.recycler.pad_contains(c.global_position))


# --- Helpers -----------------------------------------------------------------------

## Hold the press, belt and recycler after the pad save and until the
## incoming yard is visible. Local shuttles keep the machines running.
## StoryPause freezes time but a ready load could still be taken or paid.
func processing_held() -> bool:
	return Engine.time_scale <= 0.0 or Loader.active or (world != null and world.get("launching") == true)


func patch_node() -> Node3D:
	return world.get("patch") if world and world.get("patch") != null else null


## Puts a bale back into the world as a loose physics body.
func release_cube(c: JunkCube, pos: Vector3, vel: Vector3 = Vector3.ZERO) -> void:
	var root: Node = world.get_node_or_null("Cubes") if world else null
	if root == null:
		root = self
	if c.get_parent() != root:
		if c.get_parent():
			c.reparent(root, true)
		else:
			root.add_child(c)
	c.global_position = pos
	c.claimed = false
	c.set_meta("reserved", false)
	c.set_carried(false)
	c.linear_velocity = vel


func add_loose(c: JunkCube, pos: Vector3) -> void:
	if world and world.has_method("add_cube"):
		world.add_cube(c)
	else:
		add_child(c)
	c.global_position = global_transform * pos if is_inside_tree() else pos  # [orbD] pos is Stations-local


func persist_save() -> void:
	var st: Dictionary = state()
	st["route_n"] = route_n
	st["route_count"] = route_count
	if baler:
		st["baler"] = baler.to_dict()
	var held: Array = []
	if conveyor:
		held.append_array(conveyor.held_dicts())
	if recycler:
		held.append_array(recycler.held_dicts())
	if baler:
		held.append_array(baler.held_dicts())
	st["held"] = held


func _restore_held(list: Array) -> void:
	var i: int = 0
	for cd: Dictionary in list:
		var c: JunkCube = JunkCube.from_dict(cd)
		if conveyor and conveyor.restore_bale(c, cd):
			continue
		if recycler and cd.get("recycler_queue", false):
			recycler.restore_queued(c, cd)
			continue
		if baler and cd.get("baler_out", false):
			# [O013] Pressed (or on the ramp) at save time: loose at the end of the press's ramp. It
			# went to the base's feeder hopper, so a Continue carried it from the cleaning frontier to
			# the base, where the belt sold or recycled it and it took an auto-route slot.
			add_loose(c, baler.transform * Vector3(0, 0.14 + c.size * 0.5, 1.95))
			continue
		# Earlier saves and the auto-baler have no assigned destination.
		var base: Vector3 = conveyor.hopper_pos() if conveyor else Vector3(1.5, 0, 1.5)
		@warning_ignore("integer_division")
		add_loose(c, base + Vector3(-0.5 + (i % 3) * 0.5, 0.5 + (i / 3) * 0.6, -0.4 + (i % 2) * 0.6))
		i += 1


func _demo_feed() -> void:
	# Bales already riding the belts (and one on the pad) so screenshots show the line working.
	var kinds: Array = ["metal", "plastic", "glass", "rubber", "paper", "electronics"]
	var made: Array[JunkCube] = []
	for k: int in 6:
		var dom: String = kinds[k % kinds.size()]
		var cols: Array[Color] = [Color.html(str(Economy.junk_types.get(dom, {}).get("cube_color", "#888888")))]
		var c: JunkCube = JunkCube.create(BigNum.from_float(20.0 + k), {"fill": 0.85 + 0.05 * (k % 3), "colors": cols, "volume": 12.0, "dominant": dom})
		add_loose(c, (conveyor.hopper_pos() if conveyor else Vector3(1.5, 0, 0)) + Vector3(0, 0.7, 0))
		made.append(c)
	if conveyor:
		conveyor.demo_load(made)
	if baler:
		baler.accept({"metal": 9.0, "plastic": 7.0}, baler.global_position + Vector3(0, 2.5, -2.0))
		if DevHooks.has("stations-pose"):
			# Freeze the press mid-stroke for a screenshot.
			baler._start_press()
			baler._t = baler._dur * DevHooks.get_f("stations-pose", 0.3)
			baler._update_visuals(0.0)
			baler.set_physics_process(false)


## [orbD] Local up of whatever stands at node n (a planet's radial up, else +Y).
static func s_up(n: Node3D) -> Vector3:
	return n.global_position.normalized() if JunkCube.planet_radius > 0.0 else Vector3.UP


## [orbD] frontier_pos on a globe: the clean cell nearest the junk front of the start hub's region,
## in this node's local frame (164k cells would take seconds to scan).
func _frontier_on_globe() -> Vector3:
	var so: Variant = world.get("orbit")
	var sm: SiteManager = (so as SliceOrbit).globe.site_manager if so is SliceOrbit else null
	var field: SphereField = world.get("field")
	if sm == null or sm.regions.is_empty():
		return DEMO_BALER_POS
	var reg: PackedInt32Array = sm.regions[0]
	var c := Vector3.ZERO
	var wsum: float = 0.0
	for id: int in reg:
		if field.hex_hub[id] != 0 or field.is_clean(id) or field.is_water(id):
			continue
		var w: float = 1.0 - field.removed_fraction(id)
		c += to_local(field.hex_center(id)) * w
		wsum += w
	# Nothing left to clean here: beside the yard (c stays at its centre). The flat game's spare
	# spot (DEMO_BALER_POS) is the home workbench on the globe: the press landed on top of it.
	if wsum > 0.0:
		c /= wsum
	var cands: Array = []  # [distance to the junk front squared, Stations-local spot]
	for id: int in reg:
		if field.is_water(id) or not field.is_clean(id) or field.hex_hub[id] == 2:
			continue
		var lp: Vector3 = to_local(field.hex_center(id))
		if Vector2(lp.x, lp.z).length() < 14.0:
			continue  # keep the base yard free
		cands.append([lp.distance_squared_to(c), lp])
	var reach: TargetReach = TargetReach.for_world(world, true, self)  # the press itself is no obstacle to its own spot
	var best: Vector3 = Stations.pick_open(cands, func(lp: Vector3) -> bool: return _baler_fits(reach, lp))
	if best == Vector3.INF:  # no clean hex is open: the nearest open ground to a spot just outside the yard
		var dir: Vector3 = Vector3(c.x, 0, c.z).normalized()
		best = (dir if dir != Vector3.ZERO else Vector3.FORWARD) * 16.0
		if reach != null:
			best = to_local(reach.open_spot(to_global(best)))
	return Vector3(best.x, 0.0, best.z)


## The spot nearest the junk front where the machine can stand (`open`), from [[distance, spot]].
## A clean hex's centre can lie inside a house or on a parked car: the press landed there, no
## robot could drive to it and "relocate" offered the same spot again. Vector3.INF when none is open.
static func pick_open(cands: Array, open: Callable) -> Vector3:
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e: Array in cands:
		if bool(open.call(e[1])):
			return e[1]
	return Vector3.INF


## Whether the auto-baler can stand at a Stations-local spot: open walkable ground (no building,
## water, steep bank or collider) under the press, behind it where cleaners tip their hoppers and
## in front where its bales roll out, and a walk leads away from it.
func _baler_fits(reach: TargetReach, lp: Vector3) -> bool:
	if reach == null:
		return true
	var to_base := Vector3(-lp.x, 0.0, -lp.z).normalized()  # AutoBaler.place: the output faces the base
	for off: float in [0.0, -1.7, 2.3]:  # the press, AutoBaler.dump_point, AutoBaler.output_point
		if not reach.is_free(to_global(lp + to_base * off).normalized()):
			return false
	return reach.escapes(to_global(lp).normalized())


## [orbD] On a globe a machine placed far out in this node's tangent plane floats or sinks (the
## planet curves away): put it on the real ground under it, upright on the local up, same heading.
func _seat_on_globe(n: Node3D) -> void:
	var so: Variant = world.get("orbit") if world else null
	if not (so is SliceOrbit) or not n.is_inside_tree():
		return
	var terrain: SphereTerrain = (so as SliceOrbit).globe.terrain
	var up: Vector3 = n.global_position.normalized()
	var fwd: Vector3 = n.global_basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	n.global_transform = Transform3D(Basis(up.cross(fwd), up, fwd).orthonormalized(), terrain.ground(up))
