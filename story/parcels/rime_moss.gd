extends ParcelWork
## Kelp and moss for Rime: on Tidewell the kelp stands in the shallows and the moss on wet stones; at Thaw
## Springs Lumi turns pipe pieces until warm water runs from the spring to a frozen pool, the ice thaws from
## the inlet outward, and the plants he lets go spread over all of it. The pool stays green and warm.
## own: {"at": [x, y, z], "way": [x, y, z] the garden's place and its long side, "turns": [quarter turns..],
## "run": the water runs through, "warm": the ice is gone, "green": the plants are in, "edge": [x, z] where}.

const Props := preload("res://story/parcels/rime_moss_props.gd")

# The garden, in metres from the middle of its pipes: x runs from the spring to the pool.
const CELL: float = Props.CELL_M
const SPRING := Vector3(-4.6, 0.0, 0.0)
const POOL := Vector3(7.6, 0.0, 1.2)
const HALF := Vector2(4.2, 3.5)     # the pool's half axes
const WATER_Y: float = 0.22
const TUBS := Vector3(-3.7, 0.0, 5.3)  # the first; the row runs along the pipes
const EDGE := Vector3(4.0, 0.0, 5.3)   # where the marker calls Lumi to the pool: from this side
const GROUND := Rect2(-6.4, -3.4, 18.8, 10.2)  # all of it, with room to walk round

## Pipe pieces by their cell; the water comes into START from the west and has to leave END to the east.
## A piece's quarter turns run clockwise from above; at 0 a straight one joins east and west, a bend east and
## south. The last piece leads nowhere: the water shows it.
const PIECES: Array = [[0, 1, true], [0, 0, true], [1, 0, false], [2, 0, true], [2, 1, false], [2, 2, true], [0, 2, true]]
const FIRST_TURNS: Array = [0, 2, 1, 3, 0, 2, 3]
const RIGHT_TURNS: Array = [2, 0, 0, 1, 1, 3, 3]
const START := Vector2i(0, 1)
const END := Vector2i(2, 2)
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const WEST: int = 2

const TURN_M: float = 1.7           # so near a piece E turns it
const NEAR_PAD: float = 26.0        # the garden's middle, from the pad
const FAR_PAD: float = 66.0
const LEVEL_M: float = 0.21          # the ground rises and falls no more than this
const RUN_SPEED: float = 1.5        # cells a second
const THAW_S: float = 15.0
const SPREAD_S: float = 17.0
const SPREAD_M: float = 11.5        # past the far side
const SEA_M: float = 175.0          # the sea is this far from the rocket at most
const YARD_NEAR: float = 17.0         # by the yard's own sea: from here on
const YARD_FAR: float = 44.0
const YARD_CLEAR: float = 22.0        # and this far from the rocket
const KELP_IN: float = 0.54         # how far from the shore into the hex the kelp stands
const BED_M: float = 0.6            # SphereTerrain.water_drop: how deep it stands
const LANES: Array[float] = [-6.8, -3.4, 0.0, 3.4, 6.8]  # as wide as the robots walk (ParcelWork)
const SHORE_REACH: float = 6.0

var _x: Transform3D                 # the garden's place
var _garden: Node3D
var _pieces: Array[Node3D] = []
var _water: Array[ShaderMaterial] = []
var _ends: Array[ShaderMaterial] = []  # the spring's own pipe and the pool's inlet
var _pool: ShaderMaterial
var _greens: Array[ShaderMaterial] = []
var _pool_steam: CPUParticles3D
var _head_steam: CPUParticles3D
var _tubs: Node3D
var _flow: Array = []
var _head: float = 0.0              # how far the water has come, in cells from the spring
var _thaw: float = 0.0
var _front: float = 0.0


func _process(delta: float) -> void:
	super(delta)
	if _garden != null:
		_run(delta)
		_lift_near(delta)


func close() -> void:
	for n: Node3D in _pieces:
		free_thing(n)
	_pieces.clear()
	free_thing(_garden)
	_garden = null
	_tubs = null
	_water.clear()
	_ends.clear()
	_greens.clear()
	super()


# --- Tidewell: kelp in the shallows, moss on wet stones -----------------------------------------------

func piece(i: int, where: String) -> Node3D:
	return _plant(str(def["offers"][i]), i, where)


func _plant(kind: String, i: int, where: String) -> Node3D:
	var out := Node3D.new()
	if kind == "moss":
		var stones: Node3D = Props.mossy_stones(i)
		stones.scale = Vector3.ONE * float({"field": 1.25, "arms": 0.62, "box": 0.66}[where])
		stones.position.y = 0.36 if where == "box" else 0.0
		out.add_child(stones)
		return out
	var clump: MeshInstance3D = Props.kelp_clump(kind, i)
	clump.scale = Vector3.ONE * float({"field": 1.15, "arms": 0.6, "box": 0.62}[where])
	out.add_child(clump)
	if where == "field":
		var more: MeshInstance3D = Props.kelp_clump(kind, i + 1)
		more.position = Vector3(0.42, 0.0, -0.3)
		more.scale = Vector3.ONE * 0.8
		out.add_child(more)
	elif where == "box":
		clump.position.y = 0.24
	return out


## Kelp stands in the water a few steps from land, moss lies on land at the water's edge.
func _find_spots() -> Array:
	var ground: SphereField = field()
	var sm: SiteManager = OrbitSites.of(world).sm
	var reach: TargetReach = TargetReach.for_world(world, true)
	var mid: Vector3 = pad()
	var land: Array[int] = []
	for c: int in sm.regions[0]:
		var away: float = ground.hex_center(c).distance_to(mid)
		if away >= NEAR_M and away <= SEA_M and not ground.is_water(c) and ground.hex_hub[c] == 0 and not _sea_by(c).is_empty():
			land.append(c)
	land.sort_custom(func(a: int, b: int) -> bool: return _far_and_dirty(a, mid) < _far_and_dirty(b, mid))
	var out: Array = _by_the_yard(reach)
	var gap: float = APART_M
	while out.size() < (def["offers"] as Array).size() and gap > 3.0:
		for c: int in land:
			if out.size() == (def["offers"] as Array).size():
				break
			for p: Vector3 in _shore_places(c, str(def["offers"][out.size()]) != "moss"):
				if out.all(func(v: Array) -> bool: return Vector3(v[0], v[1], v[2]).distance_to(p) >= gap) and is_open(p) and _to_land(reach, p):
					out.append([p.x, p.y, p.z])
					break
		gap *= 0.7
	return out


## The first two (one in the water, one on the beach) by the yard's own sea, when it has room for them.
func _by_the_yard(reach: TargetReach) -> Array:
	var out: Array = []
	var yard: TideSite = _yard()
	if yard == null:
		return out
	for i: int in 2:
		var deep: Vector2 = Vector2(0.34, 0.7) if str(def["offers"][i]) != "moss" else Vector2(-0.35, -0.06)
		for k: int in 480:
			var l: Vector2 = Vector2.from_angle(k * 2.39996) * lerpf(YARD_NEAR, YARD_FAR, k / 480.0)
			var depth: float = TideSite.SEA_Y - yard.bed_at(l.x, l.y).x
			var p: Vector3 = field().terrain.ground((yard.global_transform * Vector3(l.x, 0, l.y)).normalized())
			if depth < deep.x or depth > deep.y or p.distance_to(pad()) < YARD_CLEAR or yard._on_deck(Vector3(l.x, 0, l.y)) or not is_open(p):
				continue
			if out.all(func(v: Array) -> bool: return Vector3(v[0], v[1], v[2]).distance_to(p) > APART_M) and _to_land(reach, p):
				out.append([p.x, p.y, p.z])
				break
		if out.size() <= i:
			break
	return out


func _yard() -> TideSite:
	var p: SitePrefab = OrbitSites.of(world).sm.prefab(site)
	if p == null or p.content == null:
		return null
	var found: Array[Node] = p.content.get_children().filter(func(n: Node) -> bool: return n is TideSite)
	return found[0] as TideSite if not found.is_empty() else null


## How far under (or over) the globe's ground a piece stands: on the sea's bed, or on the yard's own beach.
func _bed(p: Vector3, wet: bool) -> float:
	var yard: TideSite = _yard()
	if yard != null:
		var l: Vector3 = yard.global_transform.affine_inverse() * p
		if Vector2(l.x, l.z).length() < YARD_FAR + 1.0:
			return yard.bed_at(l.x, l.z).x - l.y
	return -BED_M if wet else 0.0


func set_out() -> void:
	if _box != null:
		return
	super()
	for i: int in _offers.size():
		if _offers[i] != null:
			var down: float = _bed(_offers[i].global_position, str(def["offers"][i]) != "moss")
			for part: Node3D in _offers[i].get_children():
				part.position.y += down


## Free for every lane the robots walk, not only the middle one, and by the sea only as far as the land goes.
func _free_m(mid: Vector3, dir: Vector3, far: float) -> float:
	var free: float = super(mid, dir, far)
	var across: Vector3 = mid.normalized().cross(dir).normalized()
	var up: Vector3 = mid.normalized() * 0.9
	for lane: float in LANES:  # the base's stations are props, not walls
		var from: Vector3 = mid + dir * 5.0 + across * lane + up
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * (far - 5.0), PhysLayers.SOLID))
		if not hit.is_empty():
			free = minf(free, 5.0 + from.distance_to(hit["position"]))
	var yard: TideSite = _yard()
	if yard == null:
		return free
	var into: Transform3D = yard.global_transform.affine_inverse()
	for out: int in range(5, int(free) + 1):
		for lane: float in LANES:
			var l: Vector3 = into * (mid + dir * out + across * lane)
			if not yard._on_deck(Vector3(l.x, 0, l.z)) and yard.bed_at(l.x, l.z).x < TideSite.SEA_Y:
				return out
	return free


func _far_and_dirty(c: int, mid: Vector3) -> float:
	return field().hex_center(c).distance_to(mid) + (0.0 if field().is_clean(c) else 60.0)


func _sea_by(c: int) -> Array[int]:
	var out: Array[int] = []
	for n: int in field().grid.neighbors(c):
		if field().is_water(n):
			out.append(n)
	return out


func _shore_places(c: int, wet: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ground: SphereField = field()
	var at: Vector3 = ground.hex_center(c)
	for n: int in _sea_by(c):
		var sea: Vector3 = ground.hex_center(n)
		out.append(ground.terrain.ground(at.lerp(sea, 0.5 + KELP_IN * 0.5 if wet else 0.4).normalized()))
	return out


## Lumi floats over the shallows, but what he fetches there is never far from firm ground.
static func _to_land(reach: TargetReach, p: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(p.normalized())
	for r: float in [0.0, 2.0, 4.0, SHORE_REACH]:
		for k: int in 1 if r == 0.0 else 8:
			if reach.escapes((p + f.x.rotated(f.y, TAU * k / 8.0) * r).normalized()):
				return true
	return false


## The boxes are tubs with sea water in them.
func open_box(_fill: Color = Color.WHITE) -> Node3D:
	return Props.tub()


## The flag's stake goes down to the sea's bed.
func _ribbon() -> Node3D:
	var out: Node3D = super()
	var b := KitMesh.Builder.new(78, {}, "repaired")
	b.cyl("dark_steel", 0.02, 0.8, KitMesh.xf(Vector3(0.75, -0.78, 0)), 0.004, 6)
	out.add_child(KitMesh.instance(b, "repaired", false))
	return out


func crate() -> Node3D:
	var out: Node3D = Props.tub()
	var sprig: MeshInstance3D = Props.kelp_clump("ribbon", 2)
	sprig.scale = Vector3.ONE * 0.6
	sprig.position.y = 0.24
	out.add_child(sprig)
	return out


# --- The pipes, by themselves -------------------------------------------------------------------------

static func turns(d: Dictionary) -> Array:
	var own_: Dictionary = WorldParcels.own(d)
	var kept: Variant = own_.get("turns")
	if not kept is Array or (kept as Array).size() != PIECES.size():
		own_["turns"] = FIRST_TURNS.duplicate()
	return own_["turns"]


## The two sides a piece joins (0 east, 1 south, 2 west, 3 north).
static func joins(piece_: int, turn: int) -> Array[int]:
	return [posmod(turn, 4), posmod(turn + (1 if PIECES[piece_][2] else 2), 4)]


## The way of the water: [[piece, the side it comes in, the side it leaves]..] as far as the pieces join.
static func flow(turn: Array) -> Array:
	var out: Array = []
	var at: Vector2i = START
	var side: int = WEST
	while out.size() <= PIECES.size():
		var i: int = PIECES.find_custom(func(p: Array) -> bool: return at == Vector2i(p[0], p[1]))
		if i < 0:
			break
		var open_: Array[int] = joins(i, int(turn[i]))
		if not open_.has(side):
			break
		var leave: int = open_[1] if open_[0] == side else open_[0]
		out.append([i, side, leave])
		at += SIDES[leave]
		side = (leave + 2) % 4
	return out


static func runs_through(way: Array) -> bool:
	if way.is_empty():
		return false
	var last: Array = way[-1]
	return Vector2i(PIECES[last[0]][0], PIECES[last[0]][1]) == END and int(last[2]) == 0


## The first piece on the way to the pool that doesn't lead the water on (-1: it runs through).
static func wrong_piece(turn: Array) -> int:
	var way: Array = flow(turn)
	var right: Array = flow(RIGHT_TURNS)
	for k: int in right.size():
		if k >= way.size() or way[k] != right[k]:
			return int(right[k][0])
	return -1


static func cell_at(i: int) -> Vector3:
	return Vector3((int(PIECES[i][0]) - 1) * CELL, 0.0, (int(PIECES[i][1]) - 1) * CELL)


# --- The garden ----------------------------------------------------------------------------------------

func stand() -> void:
	if _garden != null:
		return
	_x = _place(WorldParcels.own(def))
	_clear_ground()
	_build()


func _build() -> void:
	var s: Dictionary = WorldParcels.own(def)
	_garden = Node3D.new()
	_garden.name = "Garden"
	add_child(_garden)
	_garden.global_transform = _x
	_build_spring()
	_build_pool()
	for i: int in PIECES.size():
		var made: Dictionary = Props.pipe(PIECES[i][2])
		var n: Node3D = made["node"]
		_garden.add_child(n)
		n.position = cell_at(i)
		n.rotation.y = -int(turns(def)[i]) * PI * 0.5
		_pieces.append(n)
		_water.append(made["water"])
		var foot: Node3D = Props.plate()
		foot.position = cell_at(i)
		_garden.add_child(foot)
	_flow = flow(turns(def))
	_thaw = 1.0 if s.get("warm", false) else 0.0
	_front = SPREAD_M if s.get("green", false) else 0.0
	_head = _flow.size() + 1.0 + (1.0 if s.get("run", false) else 0.0)
	_run(0.0)


func set_up() -> void:
	if _tubs != null:
		return
	parcels.keep()  # the garden's place
	for i: int in PIECES.size():
		own_thing(_pieces[i], TURN_M, func() -> String: return "E   " + tr(str(def["turn_prompt"])), _turn.bind(i), func() -> bool: return not WorldParcels.own(def).get("run", false) and not busy)
	_tubs = Node3D.new()
	_tubs.name = "Tubs"
	_garden.add_child(_tubs)
	var hold: Array = cargo(def)
	for k: int in hold.size():
		var one: Node3D = Props.tub()
		one.position = _on_ground(TUBS + Vector3(k * 1.28, 0.0, 0.12 * sin(k * 2.1)))
		one.rotation.y = k * 1.1
		var plant: Node3D = _plant(str(hold[k]), k, "box")
		plant.name = "Plant"
		one.add_child(plant)
		_solid(one, _drum(Vector2(0.56, 0.56), 0.56))
		_tubs.add_child(one)
	own_thing(_tubs, 16.0, func() -> String: return "E   " + tr(str(def["free_prompt"])), _let_go, _at_edge)


func new_card() -> Dictionary:
	var s: Dictionary = WorldParcels.own(def)
	if s.get("warm", false):
		return {"text": tr(str(def["free"])), "desc": tr(str(def["free_why"]))}
	if s.get("run", false):
		return {"text": tr(str(def["thaw"])), "desc": tr(str(def["thaw_why"]))}
	return {"text": tr(str(def["turn"])), "desc": tr(str(def["turn_why"]))}


## The marker stands at the piece that leads the water wrong, then at the pool's edge.
func new_target() -> Variant:
	if _garden == null:
		return null
	var s: Dictionary = WorldParcels.own(def)
	if s.get("run", false):
		return _x * (_edge_toward(EDGE))
	return _x * cell_at(wrong_piece(turns(def)))


static func cargo(d: Dictionary) -> Array:
	return WorldParcels.taken(d).map(func(i: int) -> String: return d["offers"][i]) + d["packed"]


func _turn(i: int) -> void:
	var turn: Array = turns(def)
	turn[i] = (int(turn[i]) + 1) % 4
	var n: Node3D = _pieces[i]
	var to: float = roundf(n.rotation.y / (PI * 0.5) - 1.0) * PI * 0.5
	if n.has_meta("turning"):
		(n.get_meta("turning") as Tween).kill()
		to = float(n.get_meta("to")) - PI * 0.5
	n.set_meta("to", to)
	var tw: Tween = n.create_tween()
	n.set_meta("turning", tw)
	tw.tween_property(n, "rotation:y", to, 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(n.remove_meta.bind("turning"))
	Audio.play_at("servo", n.global_position, 0.9, -9.0)
	var was: Array = _flow
	_flow = flow(turn)
	var same: int = 0
	while same < mini(was.size(), _flow.size()) and was[same] == _flow[same]:
		same += 1
	_head = minf(_head, same + 1.0)
	if runs_through(_flow):
		WorldParcels.own(def)["run"] = true
		Audio.play("chime", 0.9, -7.0)
	parcels.keep()


## The piece that E would turn comes up a little.
func _lift_near(delta: float) -> void:
	var near: Node3D = null
	if _tubs != null and not WorldParcels.own(def).get("run", false):
		near = (world.get("interactables") as Interactables).nearest(lumi()).get("node") as Node3D
	for n: Node3D in _pieces:
		n.position.y = move_toward(n.position.y, 0.08 if n == near else 0.0, delta * 0.5)


## Moves the water on, thaws the ice once it is through, and shows both.
func _run(delta: float) -> void:
	var s: Dictionary = WorldParcels.own(def)
	var end: float = _flow.size() + 1.0 + (1.0 if s.get("run", false) else 0.0)
	_head = minf(end, _head + delta * RUN_SPEED)
	if s.get("run", false) and _head >= end and _thaw < 1.0:
		if _thaw == 0.0:
			Audio.play_at("steam", _x * POOL, 0.8, -12.0)
		_thaw = minf(1.0, _thaw + delta / THAW_S)
		if _thaw >= 1.0:
			s["warm"] = true
			parcels.keep()
			say(def["warm_lines"])
	_ends[0].set_shader_parameter("fill", clampf(_head, 0.0, 1.0))
	_ends[1].set_shader_parameter("fill", clampf(_head - _flow.size() - 1.0, 0.0, 1.0) if s.get("run", false) else 0.0)
	var wet: Dictionary = {}
	for k: int in _flow.size():
		wet[int(_flow[k][0])] = k
	for i: int in PIECES.size():
		var k: int = wet.get(i, -1)
		_water[i].set_shader_parameter("fill", clampf(_head - 1.0 - k, 0.0, 1.0) if k >= 0 and not _pieces[i].has_meta("turning") else 0.0)
		if k >= 0:  # the water's own way along the piece's middle line
			_water[i].set_shader_parameter("back", joins(i, int(turns(def)[i]))[0] != int(_flow[k][1]))
	_pool.set_shader_parameter("thaw", _thaw)
	_pool_steam.emitting = _thaw > 0.35
	_head_steam.position = _water_end()
	for m: ShaderMaterial in _greens:
		m.set_shader_parameter("front", _front)


## Where the water stands now, for a wisp of steam.
func _water_end() -> Vector3:
	if _flow.is_empty():
		return Vector3(-1.5 * CELL, 0.45, 0.0)
	var k: int = clampi(int(_head - 1.0), 0, _flow.size() - 1)
	var side: Vector2i = SIDES[_flow[k][2]]
	return cell_at(_flow[k][0]) + Vector3(side.x, 0.0, side.y) * CELL * 0.45 + Vector3(0, 0.45, 0)


# --- Letting the plants go ------------------------------------------------------------------------------

func _edge_toward(local: Vector3) -> Vector3:
	var d: Vector2 = (Vector2(local.x - POOL.x, local.z - POOL.z) / HALF).normalized() * HALF
	return POOL + Vector3(d.x, 0.0, d.y)


func _at_edge() -> bool:
	if busy or not WorldParcels.own(def).get("warm", false) or WorldParcels.own(def).get("green", false):
		return false
	var at: Vector3 = _x.affine_inverse() * lumi()
	return at.distance_to(_edge_toward(at)) < 2.4


func _let_go() -> void:
	var s: Dictionary = WorldParcels.own(def)
	var from: Vector3 = _edge_toward(_x.affine_inverse() * lumi())
	s["green"] = true
	s["edge"] = [from.x - POOL.x, from.z - POOL.z]
	_set_edge()
	Audio.play("chime", 0.8, -7.0)
	for k: int in _tubs.get_child_count():
		_drift(_tubs.get_child(k).get_node("Plant") as Node3D, k, from)
	create_tween().tween_property(self, "_front", SPREAD_M, SPREAD_S).set_trans(Tween.TRANS_SINE).set_delay(1.5)
	await finish(_x * (POOL + Vector3(-7.6, 3.1, 7.0)), _x * (POOL + Vector3(-1.5, 2.5, 8.2)), _x * (POOL + Vector3(0, 0.3, 0)))
	free_thing(_tubs)
	_tubs = null


## A plant leaves its tub, floats out from the edge and goes down among the new green. They go in side by
## side, three on each side of Lumi.
func _drift(plant: Node3D, k: int, from: Vector3) -> void:
	plant.reparent(_garden)
	var edge: float = atan2((from.z - POOL.z) / HALF.y, (from.x - POOL.x) / HALF.x) + [0.75, 0.5, 0.25, -0.25, -0.5, -0.75][k]
	var over := Vector3(cos(edge) * HALF.x, 0.0, sin(edge) * HALF.y)
	var to: Vector3 = POOL + over * (0.35 + 0.2 * (k % 3))
	var tw: Tween = plant.create_tween()
	tw.tween_property(plant, "position", POOL + over + Vector3(0, 0.75, 0), 1.8 + 0.2 * k).set_trans(Tween.TRANS_SINE)
	tw.tween_property(plant, "position", Vector3(to.x, WATER_Y - 0.3, to.z), 5.0 + 0.4 * k).set_trans(Tween.TRANS_SINE)
	tw.tween_property(plant, "scale", Vector3.ONE * 0.01, 5.0)
	tw.tween_callback(plant.queue_free)


# --- Building it ----------------------------------------------------------------------------------------

func _build_spring() -> void:
	var basin: Node3D = Node3D.new()
	basin.position = SPRING
	_garden.add_child(basin)
	for k: int in 11:
		var a: float = TAU * (k + 0.5) / 11.0
		if absf(wrapf(a, -PI, PI)) < 0.3:
			continue  # the pipe leaves here
		_stone(basin, k, Vector3(cos(a) * 0.98, 0.2, sin(a) * 0.98), Vector3(0.56, 0.86 + 0.16 * sin(k * 2.3), 0.62), -a)
		if k % 2 == 0:
			_stone(basin, k + 2, _on_ground(SPRING + Vector3(cos(a + 0.2) * 1.42, 0.02, sin(a + 0.2) * 1.42)) - SPRING, Vector3(0.6, 0.46, 0.5), a)
	var top := CylinderMesh.new()
	top.top_radius = 0.5
	top.bottom_radius = 0.5
	top.height = 0.5
	var water: MeshInstance3D = Props.shown(top, Props.shaded(Props.POOL_CODE, {"size": Vector2(1.9, 1.9), "thaw": 4.0}))
	water.scale = Vector3(1.9, 1.0, 1.9)
	water.position.y = 0.12
	basin.add_child(water)
	var mist: CPUParticles3D = Props.steam(Vector2(0.4, 0.4), 9, 1.5)
	mist.position.y = 0.5
	basin.add_child(mist)
	_solid(basin, _drum(Vector2(1.3, 1.3), 0.6))
	var from := Vector3(SPRING.x + 0.75, 0.05, 0.0)
	_ends.append(_end_pipe([from, Vector3(-1.5 * CELL, 0.0, 0.0)]))


## A straight pipe of its own from the spring, or into the pool; the water comes in at its first point.
func _end_pipe(pts: Array[Vector3]) -> ShaderMaterial:
	var ahead: Vector3 = (pts[1] - pts[0]).normalized()
	var line: Array[Transform3D] = []
	for k: int in 5:
		line.append(Transform3D(Basis(Vector3.UP.cross(ahead).normalized(), ahead.cross(Vector3.UP.cross(ahead)).normalized(), ahead), pts[0].lerp(pts[1], k / 4.0)))
	var made: Dictionary = Props.pipe(false, line)
	_garden.add_child(made["node"])
	return made["water"]


func _build_pool() -> void:
	var pool := Node3D.new()
	pool.position = POOL
	_garden.add_child(pool)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.6
	disc.radial_segments = 64
	var inlet := Vector2(-HALF.x * 0.93, 2.0 - POOL.z)
	_pool = Props.shaded(Props.POOL_CODE, {"size": HALF * 2.0, "inlet": inlet})
	var face: MeshInstance3D = Props.shown(disc, _pool)
	face.scale = Vector3(HALF.x * 1.98, 1.0, HALF.y * 1.98)
	face.position.y = WATER_Y - 0.3
	pool.add_child(face)
	_greens.append(_pool)
	_ends.append(_end_pipe([Vector3(1.5 * CELL, 0.0, 2.0), Vector3(POOL.x - HALF.x + 0.6, -0.03, 2.0)]))
	_build_rim(pool)
	_build_kelp(pool)
	_set_edge()
	_pool_steam = Props.steam(HALF * 0.6, 22, 3.4)
	_pool_steam.position.y = WATER_Y + 0.15
	_pool_steam.emitting = false
	pool.add_child(_pool_steam)
	_head_steam = Props.steam(Vector2(0.1, 0.1), 5, 0.8)
	_garden.add_child(_head_steam)
	_solid(pool, _drum(HALF + Vector2(0.3, 0.3), 0.42))


func _set_edge() -> void:
	var e: Variant = WorldParcels.own(def).get("edge")
	for m: ShaderMaterial in _greens:
		m.set_shader_parameter("edge", Vector2(e[0], e[1]) if e is Array else Vector2(-HALF.x, 0))


## The stone edge, and the moss that will grow on it.
func _build_rim(pool: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var moss: Array[Array] = [[], [], [], []]
	var n: int = 27
	for k: int in n:
		var a: float = TAU * k / n
		var p := Vector3(cos(a) * (HALF.x + 0.08), 0.05, sin(a) * (HALF.y + 0.08))
		if p.x < 0.0 and absf(p.z - (2.0 - POOL.z)) < 0.45:
			_stone(pool, k, Vector3(-HALF.x + 0.02, -0.16, p.z), Vector3(0.7, 0.5, 0.8), 0.0)  # a low one under the inlet
			for side: float in [-0.44, 0.44]:
				_stone(pool, k + 1, Vector3(-HALF.x * 0.985, 0.04, 2.0 - POOL.z + side), Vector3(0.5, 0.62, 0.3), side)
			continue
		var along: float = -atan2(cos(a) * HALF.y, -sin(a) * HALF.x)
		var x: Transform3D = _stone(pool, k, p, Vector3(rng.randf_range(0.98, 1.16), rng.randf_range(0.76, 0.92), rng.randf_range(0.6, 0.78)), along)
		moss[k % 4].append(x)
	for k: int in 13:  # loose ones outside
		var a: float = TAU * (k + rng.randf_range(0.1, 0.7)) / 13.0
		var p := Vector3(cos(a) * (HALF.x + rng.randf_range(0.7, 1.0)), 0.0, sin(a) * (HALF.y + rng.randf_range(0.7, 1.0)))
		if p.x < -1.0:
			continue  # the pipes, and where Lumi stands with the tubs
		p = _on_ground(POOL + p) - POOL
		moss[(k + 1) % 4].append(_stone(pool, k + 1, p, Vector3(rng.randf_range(0.4, 0.75), rng.randf_range(0.3, 0.5), rng.randf_range(0.4, 0.6)), rng.randf() * TAU))
	var look: ShaderMaterial = Props.moss_material({"spread": true, "cover": 0.68, "tall": 0.055})
	_greens.append(look)
	for v: int in 4:
		_many(pool, Props.stone_mesh(v, Props.SHELLS), look, moss[v], 70.0)


func _build_kelp(pool: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var beds: Dictionary = {}
	for i: int in 46:
		var r: float = sqrt((i + 0.5) / 46.0) * 0.9
		var a: float = i * 2.39996 + rng.randf_range(-0.2, 0.2)
		if r < 0.25 or rng.randf() < 0.2:
			continue  # open water in between
		var p := Vector3(cos(a) * r * HALF.x, WATER_Y - rng.randf_range(0.42, 0.6), sin(a) * r * HALF.y)
		var key: String = "%s:%d" % ["kelp" if i % 5 < 2 else "ribbon", i % 3]
		(beds.get_or_add(key, []) as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 0.95)), p))
	for key: String in beds:
		var kind: String = key.get_slice(":", 0)
		var look: ShaderMaterial = Props.kelp_material(kind, {"spread": true})
		_greens.append(look)
		_many(pool, Props.kelp_mesh(kind, int(key.get_slice(":", 1))), look, beds[key], 110.0)


## Many of one mesh. Each knows where it stands, for the green front.
func _many(on: Node3D, mesh: Mesh, look: Material, at: Array, far: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i: int in at.size():
		var x: Transform3D = at[i]
		mm.set_instance_transform(i, x)
		mm.set_instance_custom_data(i, Color(x.origin.x, x.origin.z, fposmod(i * 0.618, 1.0), 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = look
	mi.visibility_range_end = far
	on.add_child(mi)


func _stone(on: Node3D, k: int, p: Vector3, size: Vector3, yaw: float) -> Transform3D:
	var mi: MeshInstance3D = Props.shown(Props.stone_mesh(k % 4), Props.stone_material())
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), p)
	on.add_child(mi)
	return mi.transform


## A low drum from under the ground up to `top`.
func _drum(half: Vector2, top: float) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for k: int in 20:
		for y: float in [-0.6, top]:
			pts.append(Vector3(cos(TAU * k / 20.0) * half.x, y, sin(TAU * k / 20.0) * half.y))
	var out := ConvexPolygonShape3D.new()
	out.points = pts
	return out


func _solid(on: Node3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	on.add_child(body)


# --- Where it stands ------------------------------------------------------------------------------------

## Clear, level ground beside the base, kept for good once it is found.
func _place(s: Dictionary) -> Transform3D:
	if not s.get("at") is Array or not s.get("way") is Array:
		var x: Transform3D = _find_place()
		s["at"] = [x.origin.x, x.origin.y, x.origin.z]
		s["way"] = [x.basis.x.x, x.basis.x.y, x.basis.x.z]
	return _frame(Vector3(s["at"][0], s["at"][1], s["at"][2]), Vector3(s["way"][0], s["way"][1], s["way"][2]))


static func _frame(at: Vector3, way: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	var east: Vector3 = way.slide(up).normalized()
	return Transform3D(Basis(east, up, east.cross(up)), at)


## Rings round the pad, nearest first. The first place where all of it is free and level wins; with none,
## the one with the most free ground.
func _find_place() -> Transform3D:
	var reach: TargetReach = TargetReach.for_world(world, true)
	var mid: Vector3 = pad()
	var f: Basis = SphereGrid.frame(mid.normalized())
	var best := Transform3D.IDENTITY
	var best_n: float = -INF
	var away: float = NEAR_PAD
	while away <= FAR_PAD:
		for k: int in 36:
			var out: Vector3 = f.x.rotated(f.y, TAU * k / 36.0)
			var at: Vector3 = field().terrain.ground((mid + out * away).normalized())
			for turn: float in [PI * 0.5, PI * 1.5]:  # along the foot of the base's own rise, not up it
				var x: Transform3D = _frame(at, out.rotated(f.y, turn))
				x.origin = at - x.basis * Vector3(GROUND.get_center().x, 0, GROUND.get_center().y)
				var n: float = _fits(reach, x)
				if n > best_n:
					best_n = n
					best = x
				if n >= 1.0:
					return _level(best)
		away += 4.0
	return _level(best)


## 1 where the whole garden is free and level, else less the more is in the way.
func _fits(reach: TargetReach, x: Transform3D) -> float:
	var around: Rect2 = GROUND.grow(1.2)  # with a way round it: no corner to be shut in
	var all_: int = 0
	var free: int = 0
	var low: float = INF
	var high: float = -INF
	for step: float in [4.6, 1.0]:  # a rough look first
		all_ = 0
		free = 0
		for i: int in int(around.size.x / step) + 1:
			for j: int in int(around.size.y / step) + 1:
				var p: Vector3 = x * Vector3(around.position.x + i * step, 0, around.position.y + j * step)
				var h: float = _ground_h(x, p)
				low = minf(low, h)
				high = maxf(high, h)
				all_ += 1
				free += 1 if reach.why(p.normalized()) == "" else 0
		if free < all_ or high - low > LEVEL_M:
			break
	return float(free) / all_ - maxf(0.0, high - low - LEVEL_M) * 2.0


## How high the ground lies over the garden's plane: a base has rolling ground of its own over the globe's.
func _ground_h(x: Transform3D, p: Vector3) -> float:
	var up: Vector3 = x.basis.y
	var at: Vector3 = field().terrain.ground(p.normalized())
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + up * 2.0, at - up * 0.5, PhysLayers.WORLD))
	return ((hit["position"] if not hit.is_empty() else at) as Vector3 - x.origin).dot(up)


## A place in the garden, brought down (or up) to the ground there.
func _on_ground(p: Vector3) -> Vector3:
	return p if world == null else Vector3(p.x, p.y + _ground_h(_x, _x * p), p.z)


func _level(x: Transform3D) -> Transform3D:
	var high: float = -INF
	for i: int in 10:
		for j: int in 6:
			high = maxf(high, _ground_h(x, x * Vector3(GROUND.position.x + GROUND.size.x * i / 9.0, 0, GROUND.position.y + GROUND.size.y * j / 5.0)))
	x.origin += x.basis.y * (high - 0.03)
	return x


## No trash in it, and nothing gets put there: the pool and the spring count as built, the rest as a path.
func _clear_ground() -> void:
	var keep: YardKeepOut = TargetReach.for_world(world).keep_out
	if keep != null:
		keep.add_world("rime_moss", [[_x, Rect2(Vector2(POOL.x, POOL.z) - HALF, HALF * 2.0).grow(-0.4)], [_x, Rect2(SPRING.x - 0.6, -0.6, 1.2, 1.2)]])
		keep.add_world("rime_moss_path", [[_x, GROUND]], true)
	var view: Object = world.get("view")
	for p: Vector3 in [Vector3(-3.5, 0, 1.5), Vector3(1.5, 0, 1.5), POOL + Vector3(-1, 0, 0), POOL + Vector3(2, 0, 0)]:
		var changed: PackedInt32Array = field().clear_piles_near(field().terrain.ground((_x * p).normalized()), 5.5)
		if view != null and view.has_method("piles_changed"):
			for c: int in changed:
				view.call("piles_changed", c)
	OrbitSites.of(world).sweep_ground(_x * Vector3(3, 0, 1.5), 14.0)
