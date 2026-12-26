extends ParcelWork
## Clean ice for Anvil: three blocks from Rime become a cold spring for the numbered flower pots at Slagback
## Quarry. On Rime Lumi knocks on a block before he takes it. At the quarry he pushes the ice along a swept
## path into a dry stone basin; it melts, and the water runs down a channel from one pot to the next.
## Whoever keeps the pots is never seen: at the end one more pot stands there, its number just painted.
## own: {"ice": [metres along the path, metres beside it], "in": it lies in the basin, "since": WorldParcels.clock() of
## that, "pots": how many are in flower, "met": WREN has said what to do}.

const Props := preload("res://story/parcels/anvil_ice_props.gd")

const SNOW := Color(0.8, 0.86, 0.94)

## The quarry turns on its site, so its places are given as its own builder has them (anvil_hubs.gd).
const SPRING_AT := Vector3(30.5, 0.0, 0.0)
const SPRING_TO := Vector3(-0.995, 0.0, 0.0995)     # from the basin down the ramp, to the yard
const PATH: Array[Vector3] = [Vector3(9.6, 0, 5.0), Vector3(13.8, 0, 4.7), Vector3(17.6, 0, 2.5)]
const APRON := Rect2(-12, -8, 24, 20)               # its plates lie APRON_Y over the ground
const APRON_Y: float = 0.08

const PUSH_SPEED: float = 2.3
const PUSH_GAIN: float = 4.5
const PUSH_DRAG: float = 0.4                        # how much of a push goes along the face he leans on
const GLIDE: float = 1.5                            # the higher, the sooner it comes to rest
const PUSH_REACH: float = 0.35                      # further from its face than this he does not touch it
const ICE_HALF := Vector2(0.86, 0.76)               # to its side, and along the path
const ICE_ROUND: float = 1.0                        # for what has to keep clear of it
const WIDE: float = 1.9                             # the ice may stray this far from the middle of the path
const MIDDLE_FROM: float = 0.45
const KEEP_S: float = 4.0

const GRAVEL_Y: float = 0.06    # the site's own gravel paths lie this high
const TRAIL_S: float = 40.0
const TRAIL_STEP: float = 0.22

const FILL_S: float = 5.0
const RUN_SPEED: float = 0.62
const BLOOM_S: float = 3.4
const MELT_S: float = 21600.0
const MELT_TO: float = 0.66

var _knocked: Dictionary = {}       # the blocks Lumi has knocked on: offer -> true

var _spring: Node3D                 # what stays; its own frame is the spring's (anvil_ice_props.gd)
var _pots: Array[Node3D] = []
var _threads: Array[MeshInstance3D] = []
var _pool: MeshInstance3D
var _stream: MeshInstance3D
var _puddle: MeshInstance3D
var _moss: MeshInstance3D
var _grass: MultiMeshInstance3D
var _sound: AudioStreamPlayer3D
var _new_pot: Node3D
var _hide_new: bool = false

var _ice: Node3D
var _path: MeshInstance3D
var _way: Curve3D
var _long: float = 0.0
var _speed := Vector2.ZERO          # along the path, and to its side
var _centring: bool = false
var _unkept: float = 0.0
var _wet: Array[Dictionary] = []    # the trail: {"p": place, "t": since}
var _trail: MeshInstance3D
var _trail_t: float = 0.0
var _filled: float = 0.0            # how full the basin is, 0..1
var _run: float = 0.0               # how far the water has come down the channel
var _floor: TriangleMesh
var _swept_for: int = 0


func _process(delta: float) -> void:
	super(delta)
	_dry_trail(delta)
	_pour(delta)


func _physics_process(delta: float) -> void:
	if _ice != null and not busy and not _in():
		_slide(delta)


func close() -> void:
	if _ice != null and _unkept > 0.0:
		parcels.keep()
	for n: Variant in [_ice, _spring]:
		free_thing(n)
	_ice = null
	_spring = null
	_hide_new = false
	_pots.clear()
	_threads.clear()
	_new_pot = null
	_wet.clear()
	_floor = null
	_knocked.clear()
	_speed = Vector2.ZERO
	_centring = false
	_unkept = 0.0
	busy = false
	super()


# --- Rime: knock, and choose --------------------------------------------------------------------------

func note(i: int) -> float:
	return float(def["offers"][i])


func piece(i: int, where: String) -> Node3D:
	var out := Node3D.new()
	var ice: MeshInstance3D = Props.block(5 + i, clarity(i))
	out.add_child(ice)
	match where:
		"field":
			out.rotation.y = i * 1.3
			ice.name = "Ice"
			var cap: MeshInstance3D = Props.snow_cap(3 + i)
			cap.name = "Cap"
			out.add_child(cap)
			out.add_child(Props.snow_heap(0.95, 0.17, 11 + i))
		"arms":
			out.scale = Vector3.ONE * 0.8
		"box":
			ice.scale = Vector3.ONE * 0.86
			ice.position.y = 0.6
			ice.rotation = Vector3(0.05, 0.35 + i, -0.04)
			var bed: MeshInstance3D = Props.snow_heap(0.52, 0.16, 21 + i)
			bed.position.y = 0.42
			out.add_child(bed)
	return out


func clarity(i: int) -> float:
	return 1.0 if note(i) > 0.0 else 0.0


func places_in(cell: int) -> PackedVector3Array:
	return soil_in(cell)


func open_box(fill: Color = SNOW) -> Node3D:
	return super(fill)


## What the robots carry: boxes of snow.
func crate() -> Node3D:
	var out: Node3D = open_box()
	var top: MeshInstance3D = Props.snow_heap(0.5, 0.26, 9)
	top.position.y = 0.4
	out.add_child(top)
	return out


func set_out() -> void:
	var before: bool = _box != null
	super()
	if before:
		return
	var use: Interactables = world.get("interactables") as Interactables
	for i: int in _offers.size():
		if _offers[i] != null:
			use.unregister(_offers[i])
			own_thing(_offers[i], 2.8, _block_prompt.bind(i), _lift.bind(i), func() -> bool: return _held < 0 and not busy)


func _block_prompt(i: int) -> String:
	return "E   " + tr(str(def["knock_prompt" if not _knocked.has(i) else ("clear_prompt" if note(i) > 0.0 else "cloudy_prompt")]))


## The first press knocks, the next one takes the block. Every block is good enough.
func _lift(i: int) -> void:
	if _knocked.has(i) or _offers[i] == null:
		super(i)
		return
	_knocked[i] = true
	var at: Vector3 = _offers[i].global_position + _offers[i].global_basis.y * 0.8
	Vfx.burst("puff", at, Color(0.93, 0.96, 1.0, 0.8), 1.0)
	var cap: Node3D = _offers[i].find_child("Cap", true, false) as Node3D
	var fall: Tween = cap.create_tween().set_parallel()
	fall.tween_property(cap, "position", Vector3(0.62, 0.02, 0.1), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(cap, "rotation:z", -0.5, 0.55)
	fall.tween_property(cap, "scale", Vector3(0.8, 0.45, 0.9), 0.55)
	if note(i) <= 0.0:
		Audio.play("thunk", 0.8, -3.0, 0.0)
		return
	Audio.play("ding", note(i), -2.0, 0.0)
	var glow := (_offers[i].find_child("Ice", true, false) as MeshInstance3D).material_override as ShaderMaterial
	var ring: Tween = _offers[i].create_tween()
	ring.tween_method(func(k: float) -> void: glow.set_shader_parameter("glow", k), 0.0, 0.5, 0.25)
	ring.tween_method(func(k: float) -> void: glow.set_shader_parameter("glow", k), 0.5, 0.0, 1.8).set_trans(Tween.TRANS_SINE)


# --- The quarry: what is there, and what stays ----------------------------------------------------------

func _own() -> Dictionary:
	return WorldParcels.own(def)


func _in() -> bool:
	return bool(_own().get("in", false))


func pots_open() -> int:
	return int(_own().get("pots", 0))


## The quarry's own frame, as its builder has it.
func _quarry() -> Transform3D:
	var site_: SitePrefab = OrbitSites.of(world).sm.prefab(site)
	var works: Node3D = site_.content.find_child("Quarry", true, false) as Node3D
	return works.global_transform if works != null else site_.global_transform


func stand() -> void:
	if _spring == null:
		_build()
	_sweep()
	_set_new_pot()


## The empty pot with the fresh number, once the water runs.
func _set_new_pot() -> void:
	if _new_pot == null and WorldParcels.at(def) == "done" and not _hide_new:
		_new_pot = Props.pot(Props.POTS + 1, true)
		_spring.add_child(_new_pot)
		_new_pot.position = Props.NEW_POT + Vector3.UP * Props.POT_FOOT
		_spring.add_child(Props.new_pot_body())


func _build() -> void:
	var patch: MeshInstance3D = OrbitSites.of(world).sm.prefab(site).content.find_child("Ground", true, false) as MeshInstance3D
	if patch != null:
		_floor = patch.mesh.generate_triangle_mesh()  # once, here: never while Lumi pushes
	_spring = Node3D.new()
	_spring.name = "Spring"
	add_child(_spring)
	var side: Vector3 = Vector3.UP.cross(SPRING_TO).normalized()
	_spring.global_transform = _quarry() * Transform3D(Basis(side, Vector3.UP, SPRING_TO.normalized()), SPRING_AT)
	_spring.add_child(Props.masonry())
	_spring.add_child(Props.bodies())
	for i: int in Props.POTS:
		var pot: Node3D = Props.pot(i + 1, false)
		pot.position = Props.pot_at(i)
		_spring.add_child(pot)
		pot.add_child(Props.plant(i))
		_pots.append(pot)
		_threads.append(Props.thread(i))
		_spring.add_child(_threads[i])
	_pool = Props.pool()
	_spring.add_child(_pool)
	_stream = Props.stream()
	_spring.add_child(_stream)
	_puddle = Props.puddle()
	_spring.add_child(_puddle)
	_moss = Props.moss(2.1)
	_spring.add_child(_moss)
	_moss.position = Props.BOWL + Vector3.UP * (low(Props.BOWL.x, Props.BOWL.z) + 0.05)
	_grass = Props.tufts(low)
	_spring.add_child(_grass)
	_lay_way()
	var n: int = pots_open()
	for i: int in Props.POTS:
		_bloom(1.0 if i < n else 0.0, _pots[i])
		_threads[i].material_override.set_shader_parameter("reach", 9.0 if i < n else 0.0)
	_filled = 1.0 if n > 0 else 0.0
	_run = Props.stream_long() if n >= Props.POTS else (Props.pot_x(n - 1) - Props.RUN_X.x if n > 0 else 0.0)
	_show_water()
	if _in():
		_make_ice()
		_melt()


func _bloom(k: float, pot: Node3D) -> void:
	((pot.get_child(-1) as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("bloom", k)


func _show_water() -> void:
	_pool.visible = _filled > 0.0
	_pool.position.y = lerpf(0.62, Props.POOL_Y, _filled)
	_pool.scale = Vector3.ONE * lerpf(0.86, 1.0, _filled)
	_pool.scale.y = 1.0
	_stream.material_override.set_shader_parameter("reach", _run)
	var end: float = clampf((_run - Props.stream_long() + 0.4) / 0.4, 0.0, 1.0)
	_puddle.visible = end > 0.0
	_grow(clampf(end if pots_open() < Props.POTS else 1.0, 0.0, 1.0))
	if _filled > 0.0 and _sound == null and Audio.has_sound("ochre_stream"):
		_sound = AudioStreamPlayer3D.new()
		_sound.stream = Audio.streams_of("ochre_stream")[0]
		_sound.bus = "Ambience"
		_sound.unit_size = 5.0
		_sound.max_distance = 34.0
		_sound.volume_db = -9.0
		_spring.add_child(_sound)
		_sound.position = Props.run_at(4.0)
		_sound.finished.connect(_sound.play)
		_sound.play()


func _grow(k: float) -> void:
	_moss.visible = k > 0.0
	_moss.material_override.set_shader_parameter("grow", k)
	_grass.visible = k >= 1.0


## The ground as it is seen, in the spring's frame: the quarry's own patch has low bumps without a body.
func low(x: float, z: float) -> float:
	var q: Vector3 = _quarry().affine_inverse() * (_spring.global_transform * Vector3(x, 0, z))
	var hit: Dictionary = _floor.intersect_ray(Vector3(q.x, 5.0, q.z), Vector3.DOWN) if _floor != null else {}
	var y: float = maxf((hit["position"] as Vector3).y, 0.0) if not hit.is_empty() else 0.0
	return maxf(y, APRON_Y) if APRON.has_point(Vector2(q.x, q.z)) else y


## No litter and no tuft on the path or among the pots. The site is dressed anew with each level.
func _sweep() -> void:
	var content: Node3D = OrbitSites.of(world).sm.prefab(site).content
	if content == null or content.get_instance_id() == _swept_for:
		return
	_swept_for = content.get_instance_id()
	var into: Transform3D = _spring.global_transform.affine_inverse()
	for n: Node in content.find_children("*", "MultiMeshInstance3D", true, false):
		var mi := n as MultiMeshInstance3D
		if mi.multimesh == null or mi.get_parent().name == "KitGroundPatch":
			continue
		var own_one: bool = false
		for k: int in mi.multimesh.instance_count:
			var x: Transform3D = mi.multimesh.get_instance_transform(k)
			if not _is_kept_free(into * (mi.global_transform * x.origin)):
				continue
			if not own_one:
				own_one = true
				mi.multimesh = mi.multimesh.duplicate()
			mi.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), x.origin - Vector3.UP * 3.0))


func _is_kept_free(p: Vector3) -> bool:
	if absf(p.y) > 4.0:
		return false
	if p.x > -3.4 and p.x < 14.4 and p.z > -1.6 and p.z < 4.6 or absf(p.x) < 3.4 and p.z > 0.0 and p.z < Props.RAMP_Z + 1.0:
		return true
	return p.z > 0.0 and _way.get_closest_point(Vector3(p.x, 0, p.z)).distance_to(Vector3(p.x, 0, p.z)) < WIDE + 1.6


# --- The path and the ice on it -------------------------------------------------------------------------

## From the edge of the yard to the rim of the basin, level (y = 0), in the spring's frame.
func _lay_way() -> void:
	var into: Transform3D = _spring.global_transform.affine_inverse() * _quarry()
	_way = Curve3D.new()
	_way.bake_interval = 0.1
	var at: Array[Vector3] = []
	for p: Vector3 in PATH:
		at.append(into * p)
	at.append(Vector3(0, 0, Props.RAMP_Z - 0.6))
	at.append(Vector3(0, 0, 2.3))
	for k: int in at.size():
		var d: Vector3 = (at[mini(k + 1, at.size() - 1)] - at[maxi(k - 1, 0)]) / 6.0
		_way.add_point(at[k], -d, d)
	_long = _way.get_baked_length()
	var pts := PackedVector3Array()
	var s: float = -1.6
	while s < _long - (Props.RAMP_Z - 2.3) + 0.3:
		var p: Vector3 = way_at(s)
		p.y = _strip_y(p, WIDE + 0.7)
		pts.append(p)
		s += 0.5
	_path = Props.strip(pts, WIDE + 0.7, Color(0.6, 0.44, 0.33), 0.95)
	_path.material_override.set_shader_parameter("strength", 0.85)
	_spring.add_child(_path)


## High enough over the bumps and the site's gravel for a flat strip this wide.
func _strip_y(p: Vector3, half: float) -> float:
	var y: float = GRAVEL_Y
	for o: Vector3 in [Vector3.ZERO, Vector3(half, 0, 0), Vector3(-half, 0, 0), Vector3(half * 0.5, 0, 0), Vector3(-half * 0.5, 0, 0), Vector3(0, 0, half * 0.5), Vector3(0, 0, -half * 0.5)]:
		y = maxf(y, low(p.x + o.x, p.z + o.z))
	return y + 0.03


func way_at(s: float) -> Vector3:
	return _way.sample_baked(clampf(s, 0.0, _long)) + way_dir(s) * (minf(s, 0.0) + maxf(s - _long, 0.0))


func way_dir(s: float) -> Vector3:
	return (_way.sample_baked(clampf(s + 0.2, 0.2, _long)) - _way.sample_baked(clampf(s - 0.2, 0.0, _long - 0.2))).normalized()


## How far the ice may stray to the side: less and less up the ramp.
func room(s: float) -> float:
	return lerpf(0.3, WIDE, smoothstep(0.0, Props.RAMP_Z + 1.5, way_at(s).z - 1.5))


func ice_at() -> Vector2:
	var v: Array = _own().get("ice", [0.0, 0.0])
	return Vector2(float(v[0]), float(v[1]))


func _ice_y(p: Vector3) -> float:
	return maxf(low(p.x, p.z), Props.ramp_y(p.z) if absf(p.x) < Props.ramp_half(p.z) + 0.5 else 0.0)


func ice_place(v: Vector2) -> Transform3D:
	var d: Vector3 = way_dir(v.x)
	var side: Vector3 = d.cross(Vector3.UP)
	var p: Vector3 = way_at(v.x) + side * v.y
	var ahead: float = _ice_y(p + d * 0.7)
	var behind: float = _ice_y(p - d * 0.7)
	p.y = maxf(_ice_y(p), (ahead + behind) * 0.5) + 0.01
	var up: Vector3 = Vector3.UP.slide((d * 1.4 + Vector3.UP * (ahead - behind)).normalized()).normalized()
	return Transform3D(Basis(up.cross(-d).normalized(), up, -d).orthonormalized(), p)


func _make_ice() -> void:
	_ice = Node3D.new()
	_ice.name = "CleanIce"
	_ice.add_child(Props.big_block(WorldParcels.taken(def).map(clarity)))
	_spring.add_child(_ice)


func set_up() -> void:
	if _ice != null or _in():
		return
	var own_: Dictionary = _own()
	_make_ice()
	_ice.transform = ice_place(ice_at())
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ICE_HALF.x * 2.0, 2.4, ICE_HALF.y * 2.0)
	shape.shape = box
	shape.position.y = 1.2
	body.add_child(shape)
	_ice.add_child(body)
	_trail = MeshInstance3D.new()
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.material_override = Props.material(Props.GROUND, {"tint": Color(0.1, 0.06, 0.045), "rough": 0.12, "strength": 0.85})
	_trail.material_override.render_priority = 1
	_spring.add_child(_trail)
	own_thing(_ice, ICE_ROUND + 1.9, func() -> String: return "E   " + tr(str(def["middle_prompt"])), func() -> void: _centring = true,
		func() -> bool: return not busy and not _in() and not _centring and absf(ice_at().y) > MIDDLE_FROM)
	if not own_.get("met", false):
		own_["met"] = true
		own_["ice"] = [0.0, 0.0]
		parcels.keep()
		say(def["land"])


func new_card() -> Dictionary:
	var what: String = "run" if _in() else "push"
	return {"text": tr(str(def[what])), "desc": tr(str(def[what + "_why"]))}


## The ice; the basin once Lumi stands by the ice; then the pot the water comes to next.
func new_target() -> Variant:
	if _spring == null:
		return null
	if _in():
		return _spring.global_transform * Props.pot_at(mini(pots_open(), Props.POTS - 1))
	if _ice == null:
		return null
	return _ice.global_position if _ice.global_position.distance_to(lumi()) > 4.5 else _spring.global_transform * Vector3(0, Props.RIM_Y, 0)


## Where Lumi wants to go, in the spring's frame (none: he stands).
func _wish() -> Vector3:
	var patch: Patch = world.get("patch") as Patch
	if patch == null or patch.input == null or patch.cine_hold:
		return Vector3.ZERO
	var mv: Vector3 = patch.input.get_world_move(0.0)
	if patch.input.get("world_space") != true and patch.sphere_cam != null and "frame" in patch.sphere_cam:
		var f: Basis = patch.sphere_cam.get("frame")
		mv = f.x * mv.x + f.z * mv.z
	mv = _spring.global_basis.inverse() * mv
	mv.y = 0.0
	return mv.limit_length(1.0)


## From the nearest point of the ice to Lumi, seen from above (`him` in the ice's own frame; y ahead).
static func _face(him: Vector3) -> Vector2:
	var p := Vector2(him.x, -him.z)
	return p - p.clamp(-ICE_HALF, ICE_HALF)


func _slide(delta: float) -> void:
	var v: Vector2 = ice_at()
	var him: Vector3 = _ice.transform.affine_inverse() * (_spring.global_transform.affine_inverse() * lumi())
	var level: bool = absf(him.y) < 1.2
	var face: Vector2 = _face(him)
	# In the ice's own frame: x to its right as it goes, y ahead.
	var wish: Vector3 = _ice.basis.inverse() * _wish()
	var way: Vector2 = Vector2(wish.x, -wish.z).limit_length(1.0)
	var into: float = -way.dot(face.normalized())
	if level and face.length() < Patch.BODY_R + PUSH_REACH and into > 0.35:
		_centring = false
		var to: Vector2 = -face.normalized() * into + (way + face.normalized() * into) * PUSH_DRAG
		_speed = _speed.move_toward(Vector2(to.y, to.x) * PUSH_SPEED, PUSH_GAIN * delta)
	else:
		_speed *= exp(-GLIDE * delta)
		if _speed.length() < 0.06:
			_speed = Vector2.ZERO
	if _centring:
		_speed = Vector2(0.0, clampf(-v.y * 2.5, -1.3, 1.3))
		_centring = absf(v.y) > 0.04
	if _speed == Vector2.ZERO:
		if _unkept > 0.0:
			_unkept = 0.0
			parcels.keep()
		return
	var next: Vector2 = v + _speed * delta
	var wide: float = room(next.x)
	if absf(next.y) > wide:
		next.y = move_toward(v.y, signf(next.y) * wide, 1.2 * delta) if absf(v.y) > wide else signf(next.y) * wide
		_speed.y = 0.0
	if next.x < 0.0:
		next.x = 0.0
		_speed.x = 0.0
	var place: Transform3D = ice_place(next)
	var near: Vector2 = _face(place.affine_inverse() * (_ice.transform * him))
	if level and near.length() < Patch.BODY_R - 0.08 and near.length() < face.length():
		_speed = Vector2.ZERO  # Lumi stands before it: it waits
		return
	_own()["ice"] = [next.x, next.y]
	_ice.transform = place
	_drip(place.origin)
	_unkept += delta
	if _unkept > KEEP_S:
		_unkept = 0.001
		parcels.keep()
	if next.x >= _long - 0.02:
		_drop()


## Over the rim: it slides to the middle and settles.
func _drop() -> void:
	busy = true
	_speed = Vector2.ZERO
	var own_: Dictionary = _own()
	own_["in"] = true
	own_["since"] = WorldParcels.clock()
	parcels.keep()
	for b: Node in _ice.find_children("*", "StaticBody3D", true, false):
		b.queue_free()
	var over: Tween = _ice.create_tween()
	over.tween_property(_ice, "transform", Transform3D(_ice.basis, Vector3(_ice.position.x * 0.5, Props.RIM_Y + 0.02, 1.0)), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	over.tween_property(_ice, "transform", _in_basin(), 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	over.parallel().tween_callback(func() -> void:
		Audio.play_at("thud", _ice.global_position, 0.8, -3.0)
		Vfx.burst("puff", _spring.global_transform * Vector3(0, 0.9, 0), Color(0.8, 0.92, 1.0, 0.7), 1.2)).set_delay(0.35)
	over.tween_interval(0.6)
	over.tween_callback(func() -> void: busy = false)


func _in_basin() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 2.6), Vector3(0, 0.57, 0))


## Clean ice takes years: it is a little smaller each time Lumi comes by, and never gone.
func _melt() -> void:
	var k: float = clampf((WorldParcels.clock() - float(_own().get("since", 0.0))) / MELT_S, 0.0, 1.0)
	_ice.transform = _in_basin().scaled_local(Vector3.ONE * lerpf(1.0, MELT_TO, k))


# --- The wet trail ----------------------------------------------------------------------------------------

func _drip(p: Vector3) -> void:
	p.y = maxf(_ice_y(p) + 0.035, _strip_y(way_at(ice_at().x), WIDE + 0.7) + 0.02)
	if _wet.is_empty() or (_wet[-1]["p"] as Vector3).distance_to(p) > TRAIL_STEP:
		_wet.append({"p": p, "t": 0.0})


func _dry_trail(delta: float) -> void:
	if _trail == null or not is_instance_valid(_trail) or _wet.is_empty():
		return
	for w: Dictionary in _wet:
		w["t"] = float(w["t"]) + delta
	while not _wet.is_empty() and float(_wet[0]["t"]) > TRAIL_S:
		_wet.pop_front()
	_trail_t -= delta
	if _trail_t > 0.0:
		return
	_trail_t = 0.1
	var pts := PackedVector3Array()
	var seen := PackedFloat32Array()
	for k: int in _wet.size():
		pts.append(_wet[k]["p"])
		seen.append((1.0 - float(_wet[k]["t"]) / TRAIL_S) * clampf(k / 3.0, 0.0, 1.0))
	_trail.mesh = Props.strip_mesh(pts, seen, 0.78)


# --- The water --------------------------------------------------------------------------------------------

func _pour(delta: float) -> void:
	if _spring == null or not open or busy or not _in() or WorldParcels.at(def) != "back":
		return
	if _filled < 1.0:
		_filled = minf(1.0, _filled + delta / FILL_S)
	else:
		_run = minf(Props.stream_long(), _run + RUN_SPEED * delta)
	_show_water()
	var n: int = pots_open()
	if n < Props.POTS and _run >= Props.pot_x(n) - Props.RUN_X.x:
		_own()["pots"] = n + 1
		parcels.keep()
		_water_pot(n)
	elif n >= Props.POTS and _run >= Props.stream_long() and is_free():  # the water comes down also while he takes the rocket: then this is for his next visit
		_close_up()


func _water_pot(i: int) -> void:
	var fall := _threads[i].material_override as ShaderMaterial
	create_tween().tween_method(func(k: float) -> void: fall.set_shader_parameter("reach", k), 0.0, 1.0, 0.7)
	_pots[i].create_tween().tween_method(_bloom.bind(_pots[i]), 0.0, 1.0, BLOOM_S).set_trans(Tween.TRANS_SINE).set_delay(0.5)
	Audio.play_scale("ding", i, -9.0)


## The last look. While it is dark, somebody has been there.
func _close_up() -> void:
	var spring := _spring
	var host: int = world.get_instance_id()
	var flags: Dictionary = GameState.flags
	var pid: String = PlanetCfg.current
	busy = true
	await StoryScene.wait(self, BLOOM_S)
	# close() resets busy. A new spring may already have started its own wait.
	if not is_instance_valid(_spring):
		busy = false
		return
	if not is_instance_valid(spring) or spring != _spring:
		return
	if not _same_visit(host, flags, pid) or not spring.is_inside_tree() or spring.is_queued_for_deletion() or not is_here():
		busy = false
		return
	_hide_new = true
	var trail := _trail
	var x: Transform3D = spring.global_transform
	await finish(x * Vector3(4.6, 2.5, 8.0), x * Vector3(12.6, 1.9, 7.2), x * Vector3(10.6, 0.7, 1.5))
	if is_instance_valid(trail) and trail == _trail and is_instance_valid(spring) and spring == _spring:
		_wet.clear()
		trail.mesh = null


func in_the_dark() -> void:
	_hide_new = false
	if is_instance_valid(_spring):
		_set_new_pot()
