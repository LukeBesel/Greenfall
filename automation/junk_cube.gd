class_name JunkCube
extends RigidBody3D
## A compacted junk cube. Physical, stackable, wobbly. Its value is cashed at a Depot.

static var _mesh: ArrayMesh
static var _strap_mesh: ArrayMesh
static var _band_mat: StandardMaterial3D

## Pressed loose bales and restored cargo share the same palette. The save
## records the top three swatches, and only names the dominant material.
const SCRAP := ["metal", "plastic", "glass", "rubber", "electronics", "paper"]

var value: BigNum = BigNum.zero()
var info: Dictionary = {}
var size: float = 0.55
var carried: bool = false:
	set(v):
		carried = v
		_stir()
var claimed: bool = false:  # being sucked into a depot
	set(v):
		claimed = v
		_stir()
		if v:
			_wake_touching()
## [orbit] Radius of the round planet the cubes live on (0 = a flat district). Gravity there is
## radial (a point-gravity Area3D set up by the planet scene).
static var planet_radius: float = 0.0

var odd: OddBales  # what is odd about it (story/odd_bales.gd), or null; only looks and sounds
var _visual: MeshInstance3D
var _mat: ShaderMaterial
var _shape: CollisionShape3D
var _land_cooldown: float = 0.0
var _spawn_time: float = 0.0
var _unstick_frames: int = 0  # [world2] check for a spawn/drop inside the ground for this many ticks
## [world2] What a loose bale must never be found inside.
const STICK_MASK: int = PhysLayers.WORLD | PhysLayers.PROP | PhysLayers.MOUND


static func create(p_value: BigNum, p_info: Dictionary) -> JunkCube:
	var c := JunkCube.new()
	c.value = p_value
	c.info = p_info
	var fill: float = clampf(float(p_info.get("fill", 1.0)), 0.25, 1.15)
	c.size = lerpf(0.36, 0.6, clampf(fill, 0.0, 1.0)) * (1.06 if p_info.get("lumpy", false) else 1.0)
	return c


static func pressed_material(contents: Dictionary, pattern: float = -1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/cube.gdshader")
	var cols: Array = contents.get("colors", [])
	var dom := str(contents.get("dominant", ""))
	var jt: Dictionary = Economy.junk_types.get(dom, {})
	var base: Color = cols[0] if not cols.is_empty() else Color.html(str(jt.get("cube_color", "#8c857f")))
	mat.set_shader_parameter("color_a", base)
	mat.set_shader_parameter("color_b", cols[1] if cols.size() > 1 else base.darkened(0.2))
	mat.set_shader_parameter("color_c", cols[2] if cols.size() > 2 else base.lightened(0.15))
	var kinds := Vector3(SCRAP.find(dom), -1, -1)
	for i: int in range(1 if kinds.x >= 0.0 else 0, mini(cols.size(), 3)):
		var swatch: Color = cols[i]
		for j: int in SCRAP.size():
			var cfg: Dictionary = Economy.junk_types.get(SCRAP[j], {})
			if cfg.has("cube_color") and Color.html(str(cfg.cube_color)).to_rgba32() == swatch.to_rgba32():
				kinds[i] = j
				break
	mat.set_shader_parameter("kinds", kinds)
	mat.set_shader_parameter("mix_b", 0.0 if contents.get("pure", false) else 0.35)
	mat.set_shader_parameter("mix_c", 0.0 if contents.get("pure", false) else 0.18)
	mat.set_shader_parameter("perfect", 1.0 if contents.get("perfect", false) else 0.0)
	if jt.has("flecks"):
		mat.set_shader_parameter("fleck", Color.html(str(jt["flecks"])))
	if pattern < 0.0:
		# The same grain on the ground and on a fork. Use the same precision
		# as saved_info(), including when the colours were mixed by Lumi.
		var palette := dom
		for tint: Color in cols:
			palette += tint.to_html()
		pattern = float(palette.hash() % 10000) * 0.01
	mat.set_shader_parameter("seed", pattern)
	mat.set_shader_parameter("detail_nrm", AssetLib.tex("rubble", "nor_gl"))
	return mat


static func strap_material() -> StandardMaterial3D:
	if _band_mat == null:
		_band_mat = StandardMaterial3D.new()
		_band_mat.vertex_color_use_as_albedo = true
		_band_mat.vertex_color_is_srgb = true
		_band_mat.metallic = 0.36
		_band_mat.metallic_specular = 0.34
		_band_mat.roughness = 0.56
	return _band_mat


func _ready() -> void:
	add_to_group("junk_cube")
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | PhysLayers.PROP | PhysLayers.MOUND  # [world2] props and junk mounds
	mass = 20.0 + 25.0 * float(info.get("fill", 1.0))
	contact_monitor = true
	max_contacts_reported = 2
	continuous_cd = true  # [world2] small and heavy: never tunnel through a curb or a slab when dropped
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.04
	pm.friction = 0.9
	physics_material_override = pm
	if _mesh == null:
		_mesh = bale_mesh()  # [world2] chunky pressed block (was a smooth rounded box)
	_visual = MeshInstance3D.new()
	_visual.mesh = _mesh
	_mat = pressed_material(info)
	_visual.material_override = _mat
	_visual.scale = Vector3.ONE * size
	if info.get("lumpy", false):
		_visual.scale = Vector3(size * 1.08, size * 0.9, size * 1.02)
		_visual.rotation_degrees = Vector3(0, 7, 0)  # [world2] no pitch/roll: a tilted mesh poked through the floor
	add_child(_visual)
	# Folded steel bands with crimp seals.
	if _strap_mesh == null:
		_strap_mesh = strap_mesh()
	var straps := MeshInstance3D.new()
	straps.mesh = _strap_mesh
	straps.material_override = strap_material()
	_visual.add_child(straps)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	# [world2] The box matches what is drawn (the rounded cube plus its straps) so a bale rests ON
	# the ground instead of a strap's width inside it; overstuffed bales get their wider, flatter box.
	box.size = (_visual.scale if info.get("lumpy", false) else Vector3.ONE * size) * Vector3(1.03, 1.045, 1.03)
	_shape.shape = box
	_shape.rotation = _visual.rotation
	add_child(_shape)
	_unstick_frames = 2
	body_entered.connect(_on_body_entered)
	sleeping_state_changed.connect(func() -> void:
		if not sleeping:
			_stir())
	_spawn_time = Time.get_ticks_msec() / 1000.0
	if info.has("odd"):
		OddBales.dress(self)


func _physics_process(delta: float) -> void:
	_land_cooldown = maxf(0.0, _land_cooldown - delta)
	if _unstick_frames > 0 and not carried and not freeze:
		_unstick_frames -= 1
		unstick()
	if planet_radius > 0.0:  # [orbit] round planet (radial gravity, planet/orbit/)
		if not carried and not claimed:
			_park_tick()
		# Fell into the planet all the same (a collider that came late): back onto the ground at its
		# OWN spot. [v10base] It used to be put 2 m over Lumi, wherever he was: after a flight or a
		# Continue every unsold bale in the world had no ground under it, fell, and rained onto him
		# (the start yard under a hundred bales, 6 m high).
		if not carried and not parked and global_position.length() < planet_radius - 40.0:
			seat()
			_park(true)
			GameState.inc_stat("cubes_fell")
		if _park_n == 0 and _at_rest():
			_rest()
	elif global_position.y < -20.0 and not carried:
		# Fell out of the world: put it back near the hub.
		global_position = Vector3(randf_range(-1, 1), 2.0, randf_range(2, 4))
		linear_velocity = Vector3.ZERO
		GameState.inc_stat("cubes_fell")  # [beat] counted so long autoplay runs report it


# --- [v10base] Left behind on the round planet: asleep until its ground is there ----------------
## The globe's ground and collision are only loaded round Lumi and the robots (SphereStreamer).
## A loose bale anywhere else does not simulate: it is frozen where it lies and keeps its place on
## the globe; when a body comes near and the ground under it has its collider again, it is seated
## on the ground at its own spot and wakes. Set by the planet (OrbitPlanet._build_gravity):
static var ground_fn: Callable  # (dir: Vector3) -> Vector3, the ground point
static var near_fn: Callable    # (pos: Vector3) -> bool, a body with loaded ground is near
const PARK_EVERY: int = 12      # physics frames between checks (staggered per bale)

var parked: bool = false
var _park_n: int = PARK_EVERY  # the first tick checks at once (a loaded save: no ground yet)


# --- [grow] At rest -----------------------------------------------------------------------------
## An hour of play leaves a hundred and more bales lying about, and each ran its script on every
## physics tick: a cost that grew all session, several times a frame on a slow computer (more ticks to
## a frame). A bale asleep or frozen has nothing to do between park checks, so it switches its own tick
## off and one RestWatch looks at each every REST_EVERY ticks. Anything that moves, takes or claims it
## switches the tick on again at once (_stir).
const REST_EVERY: int = 48  # under a second; a parked bale has BODY_NEAR_M (48 m) in hand
static var _watch: RestWatch
var _rest_i: int = -1  # its place in _watch.bales; -1: its own tick runs


class RestWatch:
	extends Node
	var bales: Array[JunkCube] = []
	var _n: int = 0

	func _physics_process(_delta: float) -> void:
		_n = (_n + 1) % REST_EVERY
		var i: int = _n
		while i < bales.size():
			var b: JunkCube = bales[i]
			b._rest_check()
			if i < bales.size() and bales[i] == b:  # else it woke and the last bale took its place
				i += REST_EVERY


func _at_rest() -> bool:
	# A frozen bale's _unstick_frames wait for it to wake (_park_tick sets them again then).
	return (freeze or (sleeping and _unstick_frames <= 0)) and not carried and not claimed and _land_cooldown <= 0.0


func _rest() -> void:
	if _rest_i >= 0:
		return
	if not is_instance_valid(_watch):
		_watch = RestWatch.new()
		_watch.name = "BaleRestWatch"
		get_tree().root.add_child(_watch)
	_rest_i = _watch.bales.size()
	_watch.bales.append(self)
	set_physics_process(false)


func _stir() -> void:
	if _rest_i < 0:
		return
	if is_instance_valid(_watch):
		var last: JunkCube = _watch.bales.pop_back()
		if last != self:
			_watch.bales[_rest_i] = last
			last._rest_i = _rest_i
	_rest_i = -1
	_park_n = PARK_EVERY  # its next tick checks its ground
	set_physics_process(true)


func _rest_check() -> void:
	if planet_radius > 0.0 and _at_rest():
		_park_n = PARK_EVERY
		_park_tick()
	if planet_radius <= 0.0 or not _at_rest():
		_stir()


func _exit_tree() -> void:
	_stir()


func _park_tick() -> void:
	_park_n += 1
	if _park_n < PARK_EVERY and not (parked and not freeze):
		return
	_park_n = 0
	var near: bool = not near_fn.is_valid() or bool(near_fn.call(global_position))
	if not parked:
		# Far from every body, or its ground's collider not there (yet: a Continue, a landing):
		# asleep where it lies, before it can fall.
		if not near or not _ground_loaded():
			_park(false)
	elif not freeze or (near and _ground_loaded()):
		seat()
		parked = false
		freeze = false
		sleeping = false
		_unstick_frames = 2


func _park(keep_place: bool) -> void:
	parked = true
	var flying: bool = linear_velocity.length() > 1.5
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	if not keep_place:
		seat(flying)


## Puts a bale that is under the ground, or falling with nothing under it, on the ground at its own
## latitude and longitude. One that rests on something (a stack, a slab) is left as it lies.
## `flying`: it was on its way through the air when it was put to sleep (a ship taking off had knocked
## it up): it hung there until somebody came back.
func seat(flying: bool = false) -> void:
	if not ground_fn.is_valid():
		return
	var up: Vector3 = global_position.normalized()
	var g: Vector3 = ground_fn.call(up)
	var h: float = global_position.length() - g.length()
	if h < size * 0.4 or (h > size * 0.6 and (flying or linear_velocity.dot(up) < -1.5)):
		global_position = g + up * size * 0.55
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


## Whether the terrain's collider is loaded under this bale.
func _ground_loaded() -> bool:
	if not is_inside_tree():
		return false
	var up: Vector3 = global_position.normalized()
	var q := PhysicsRayQueryParameters3D.create(global_position + up * 30.0, global_position - up * 30.0)
	q.collision_mask = PhysLayers.WORLD
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _on_body_entered(_body: Node) -> void:
	if carried or _land_cooldown > 0.0:
		return
	var speed: float = linear_velocity.length()
	if speed > 1.2:
		_land_cooldown = 0.15
		Audio.play("clunk", clampf(1.3 - size, 0.7, 1.2), linear_to_db(clampf(speed / 5.0, 0.15, 1.0)) - 8.0)
		Vfx.burst("dust", global_position - Vector3(0, size * 0.45, 0), Color(0.6, 0.55, 0.5, 0.5), 0.6)


## [world2] Lifts the bale out of anything solid it was spawned or put down inside (the ground,
## a curb, a junk heap, a prop), in 5 cm steps up to 1.5 m. Returns how far it moved.
func unstick() -> float:
	if not is_inside_tree() or _shape == null:
		return 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var probe := BoxShape3D.new()  # a hair smaller: resting contact is not "inside"
	probe.size = ((_shape.shape as BoxShape3D).size - Vector3.ONE * 0.05).max(Vector3.ONE * 0.05)
	q.shape = probe
	q.collision_mask = STICK_MASK
	q.exclude = [get_rid()]
	var start: Vector3 = global_position
	var up_v: Vector3 = global_position.normalized() if planet_radius > 0.0 else Vector3.UP  # [orbit] local up on a planet
	for k: int in 31:
		q.transform = Transform3D(global_basis * _shape.basis, start + up_v * (k * 0.05))
		if space.intersect_shape(q, 1).is_empty():
			if k > 0:
				global_position = start + up_v * (k * 0.05 + 0.01)
				var vu: float = linear_velocity.dot(up_v)
				if vu < 0.0:
					linear_velocity -= up_v * vu
			return k * 0.05
	return 0.0


## [world2] Where to put a bale down in front of `from` (facing `fwd`): 1.25 m ahead, or closer if
## a wall, prop or building is there; at worst right where the carrier stands. Ground-level point.
static func free_spot(space: PhysicsDirectSpaceState3D, from: Vector3, fwd: Vector3, size: float) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	var probe := BoxShape3D.new()
	probe.size = Vector3.ONE * size * 0.95
	q.shape = probe
	q.collision_mask = PhysLayers.WORLD | PhysLayers.PROP  # PROP includes junk heaps: never into a heap
	var f := Vector3(fwd.x, 0, fwd.z).normalized()
	for d: float in [1.25, 0.95, 0.7]:
		var p: Vector3 = from + f * d
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, from.y + size * 0.5 + 0.2, p.z))
		if space.intersect_shape(q, 1).is_empty():
			return Vector3(p.x, from.y, p.z)
	return Vector3(from.x, from.y, from.z)


## Unit block. Keep the folds in face space so the contents stay put as
## the bale turns or squashes. The eight steps land on all three straps.
static func bale_mesh(corner: float = 0.056) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 8
	var normals := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for face: int in normals.size():
		var normal: Vector3 = normals[face]
		var v := Vector3.UP if normal.y == 0.0 else Vector3.BACK
		var u := normal.cross(v)
		for j: int in N + 1:
			for i: int in N + 1:
				var uv := Vector2(i, j) / float(N)
				var p := normal * 0.5 + u * (uv.x - 0.5) + v * (uv.y - 0.5)
				st.set_uv(uv)
				st.set_uv2(Vector2(face, 0))
				st.add_vertex(_bale_point(p, corner))
				if i > 0 and j > 0:
					var c := face * (N + 1) * (N + 1) + j * (N + 1) + i
					for idx: int in [c - N - 2, c - N - 1, c, c - N - 2, c, c - 1]:
						st.add_index(idx)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _bale_point(p: Vector3, corner: float = 0.056) -> Vector3:
	# Slightly crushed corners, compressed directly below the bands.
	var core := p.clampf(corner - 0.5, 0.5 - corner)
	var roll := (p - core).normalized()
	var free := smoothstep(0.0, 0.1, minf(absf(absf(p.x) - 0.25), absf(p.z)))
	var dent := fposmod(sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)
	var relief := (0.003 + 0.016 * (dent - 0.22)) * free if p.y > -0.499 else 0.0
	return core + roll * (corner + relief)


## Each galvanised band folds over the compressed corners. A narrow worn
## edge and two crimps in the copper seal still share one draw.
static func strap_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts: Array = []
	for band: int in 3:
		var crosswise := band == 2
		var axis := Basis(Vector3.UP, PI * 0.5) if crosswise else Basis.IDENTITY
		var x := 0.0 if crosswise else (-0.25 if band == 0 else 0.25)
		var radius := Vector2(0.5225 if crosswise else 0.511, 0.511)
		var rim := [Vector2(-1, -0.92), Vector2(-0.92, -1), Vector2(0.92, -1), Vector2(1, -0.92),
			Vector2(1, 0.92), Vector2(0.92, 1), Vector2(-0.92, 1), Vector2(-1, 0.92)]
		var edge := [Vector2(-0.024, -0.026), Vector2(-0.024, -0.005), Vector2(-0.018, 0),
			Vector2(0.018, 0), Vector2(0.024, -0.005), Vector2(0.024, -0.026)]
		var tones := ["3e4441", "919282", "495b5f", "868a7c", "343d3a"]
		for i: int in rim.size():
			for k: int in edge.size() - 1:
				for idx: int in [0, 1, 3, 0, 3, 2]:
					var e: Vector2 = edge[k + (idx & 1)]
					var r: Vector2 = rim[(i + (idx >> 1)) % rim.size()] * (radius + Vector2.ONE * e.y)
					st.set_color(Color(tones[k]))
					st.add_vertex(axis * Vector3(x + e.x, r.x, r.y))
		for side: float in [-1.0, 1.0]:
			var seal := Vector3(x, [0.21, -0.12, 0.05][band] * side, 0.505 * side)
			parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.08, 0.113, 0.016)), Transform3D(axis, axis * seal), Color("c78a48")))
			for offset: float in [-0.028, 0.028]:
				var crimp := seal + Vector3(0, offset, 0.007 * side)
				parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.084, 0.013, 0.005)), Transform3D(axis, axis * crimp), Color("78472c")))
	st.generate_normals()
	parts.append({"mesh": st.commit(), "keep_colors": true})
	return ProcMesh.merge(parts)


func squish(_amount: float) -> void:
	pass  # Realism pass: bales don't squash; impacts are told by sound and dust.


func flash() -> void:
	_mat.set_shader_parameter("flash", 1.0)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("flash", v), 1.0, 0.0, 0.3)


## Switches between physical and carried (kinematic, no collision).
func set_carried(on: bool) -> void:
	carried = on
	parked = false  # [v10base] picked up or put down: awake (a left-behind check parks it again)
	if on:
		# Off the ground: a hauler's reservation no longer applies (Patch may grab a bale a
		# Haul Bug was heading for, and put it down somewhere else).
		set_meta("reserved", false)
	freeze = on
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_shape.disabled = on
	if on:
		_wake_touching()
	else:
		sleeping = false
		_unstick_frames = 2  # [world2] put down inside a slab or a heap: lift it out
	if odd:
		odd.handled(on)


## This bale is being taken away: the ones asleep on it wake and fall. The physics engine leaves them
## hanging in the air, and E takes the lowest bale of a stack first. Only those that lie higher: the
## ones beside it, in a big heap of bales, have nothing to fall from.
func _wake_touching() -> void:
	if not is_inside_tree():
		return
	var up: Vector3 = global_position.normalized() if planet_radius > 0.0 else Vector3.UP
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c := n as JunkCube
		if c != null and c != self and c.sleeping and not c.freeze \
				and c.global_position.distance_to(global_position) < size + c.size \
				and (c.global_position - global_position).dot(up) > size * 0.25:
			c.sleeping = false
			c._stir()


func to_dict() -> Dictionary:
	var data := saved_info(info)
	data.merge({
		"value": value.serialize(),
		# An unpaid crew delivery can be saved loose or anywhere on the belt.
		# Keep its receipt attribution. Pickup claims belong to the current run.
		"crew_delivery": has_meta("crew_delivery"),
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot": [rotation.x, rotation.y, rotation.z],
	})
	return data


## A bale can change carriers before it is sold or recycled. Its grade,
## composition and size travel together even without a physical cube.
static func saved_info(source: Dictionary) -> Dictionary:
	var cols: Array = []
	for c: Color in source.get("colors", []):
		cols.append(c.to_html())
	var out: Dictionary = {
		"pure": source.get("pure", false), "perfect": source.get("perfect", false),
		"lumpy": source.get("lumpy", false), "fill": source.get("fill", 1.0), "colors": cols,
		"dominant": str(source.get("dominant", "")), "volume": float(source.get("volume", 0.0)),
	}
	if source.has("odd"):  # a few of Lumi's own (story/odd_bales.gd)
		out["odd"] = str(source["odd"])
	return out


static func restored_info(d: Dictionary) -> Dictionary:
	var cols: Array[Color] = []
	for h: Variant in d.get("colors", []):
		cols.append(Color.html(str(h)))
	var info_d: Dictionary = {
		"pure": d.get("pure", false), "perfect": d.get("perfect", false),
		"lumpy": d.get("lumpy", false), "fill": float(d.get("fill", 1.0)), "colors": cols,
		"dominant": str(d.get("dominant", "")),
	}
	# Only when saved: pre-fix saves fall back to fill * 12 in the recycler (0.0 would pay nothing).
	if d.has("volume") and float(d["volume"]) > 0.0:
		info_d["volume"] = float(d["volume"])
	if d.has("odd"):
		info_d["odd"] = str(d["odd"])
	return info_d


static func from_dict(d: Dictionary) -> JunkCube:
	var cube := JunkCube.create(BigNum.from_serialized(d.get("value", [0.0, 0])), restored_info(d))
	if d.get("crew_delivery",false) == true:
		cube.set_meta("crew_delivery",true)
	return cube
