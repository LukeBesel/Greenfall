extends "res://planet/planets/rime/fun/piece.gd"
## Trash comes home. The first crew on Rime had no dump, so they shot their trash into orbit in blocks
## of ice. Now and then one comes down: a pale streak crosses the sky with a soft whistle and lands with
## a thump on open clean ground, some way off. It lies there half sunk in the snow, steaming, with
## something in it, and waits as long as it must. Three presses of E crack it, and what was inside
## (sky_finds.gd) stays standing there for good, a landmark of Lumi's own.
##
## state["list"]: every block that ever fell, [{"k": kind, "p": [x, y, z] unit direction, "yaw", "hits",
## "open"}]. It is in there from the moment it starts to fall, so a quit on the way finds it landed.
## Each kind falls once; when all twelve are down, no more come.

const Finds := preload("res://planet/planets/rime/fun/sky_finds.gd")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const ICE_SHADER := preload("res://planet/planets/rime/fun/rime_clear_ice.gdshader")
const TRAIL_SHADER := preload("res://planet/planets/rime/fun/rime_sky_trail.gdshader")

const NEAR_M: float = 40.0
const FAR_M: float = 88.0
const FREE_M: float = 4.0         # open ground wanted round it
const APART_M: float = 18.0       # from the others
const BOT_M: float = 9.0          # from a robot
const PUT_UP_M: float = 78.0      # what stands is built within this, and taken away beyond ICE_/FIND_GO
const ICE_GO_M: float = 125.0     # (it may land at 88 m and must be seen to lie there)
const FIND_GO_M: float = 92.0
const COLLIDE_M: float = 45.0
const FALL_S: float = 14.0
const FIX_S: float = 2.6          # from here on the landing place stays
const WAITING_MOST: int = 3
const WAITING_APART_M: float = 350.0
const HITS: int = 3
const SETTLE_S: float = 1.1
const SHARD_S: float = 9.0

# l10n:begin
const WREN_LINE: String = "No meteor, Lumi. The first crew shot their trash into orbit. Up was easier."
# l10n:end

var falling: Dictionary = {}       # {"i", "t", "node", "trail", "a", "b", "c", "shift", "want"}
var standing: Dictionary = {}      # index in the list -> Node3D
var _opening: Dictionary = {}      # {"i", "t", "find", "shards": [[node, from, to, turn]]}
var _shake: Dictionary = {}        # {"node", "t"}: a block that was just struck
var _walls_for: SphereCrew
var _walls_n: int = -1
var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()

static var _block: ArrayMesh
static var _shards: Array[ArrayMesh] = []
static var _mound: ArrayMesh
static var _puff_mat: StandardMaterial3D


func _init() -> void:
	event = true
	_rng.randomize()


func _wake() -> void:
	if not state.has("list"):
		state["list"] = []


func _list() -> Array:
	return state["list"]


func _dir(i: int) -> Vector3:
	var p: Array = _list()[i]["p"]
	return Vector3(p[0], p[1], p[2]).normalized()


## The kinds that have not fallen yet, in the order they come.
func left() -> Array[String]:
	var out: Array[String] = Finds.KINDS.duplicate()
	for e: Dictionary in _list():
		out.erase(str(e["k"]))
	return out


func can_start() -> bool:
	if not falling.is_empty() or left().is_empty() or not bool(land.call("is_settled")):
		return false
	var waiting: int = 0
	for i: int in _list().size():
		if not bool(_list()[i]["open"]):
			waiting += 1
			if ground(_dir(i)).distance_to(lumi().global_position) < WAITING_APART_M:
				return false  # one lies here already
	return waiting < WAITING_MOST


func start() -> bool:
	if not falling.is_empty() or left().is_empty():
		return false
	var at: Variant = _find_spot(NEAR_M, FAR_M)
	if at == null:
		at = _find_spot(26.0, NEAR_M)  # a small clean patch in the trash
	if at == null:
		return false
	_fall(at)
	return true


func dev_show() -> void:
	var at: Variant = _find_spot(14.0, 30.0)
	if at == null:
		at = _find_spot(NEAR_M, FAR_M)
	if at == null or DevHooks.has("rime-fun-near"):
		at = _dev_near(at)
	if at != null:
		var kinds: Array[String] = left()
		var want: String = DevHooks.get_s("rime-fun-kind", "")  # dev: --rime-fun-kind=bath
		_fall(at, want if kinds.has(want) else "")
	else:
		print("[rime-fun] sky_ice: no open ground here")


## Dev, for pictures (--rime-fun-near, or no open ground here): Lumi watches from 26 m off, then is put
## beside the block, on free ground with nothing between; ten seconds later it is cracked open.
func _dev_near(at: Variant) -> Variant:
	for far: float in [120.0, 250.0, 500.0, 900.0]:
		if at == null:
			at = _find_spot(far * 0.5, far)
	if at != null:
		_dev_put(at, 26.0)
		_dev_visit()
	return at


func _dev_put(at: Vector3, off_m: float) -> void:
	var up: Vector3 = up_at(at)
	var fwd: Vector3 = (at - lumi().global_position).slide(up).normalized()
	for k: int in 16:
		var way: Vector3 = fwd.rotated(up, TAU * k / 16.0)
		var ray := PhysicsRayQueryParameters3D.create(ground(at - way * (off_m + 8.0)) + up * 1.6, ground(at) - way * 4.0 + up * 1.6)
		if _ground_free(at - way * off_m) and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			fwd = way
			break
	lumi().call("place_on_sphere", ground(at - fwd * off_m), fwd)
	var cam: Node = get_viewport().get_camera_3d()
	while cam != null and not cam is SphereCam:
		cam = cam.get_parent()
	if cam != null:
		(cam as SphereCam).reset_frame(fwd)


func _dev_visit() -> void:
	await ended
	var i: int = _list().size() - 1
	_dev_put(ground(_dir(i)), 5.5)
	await get_tree().create_timer(10.0).timeout
	for k: int in HITS:
		_strike(i)


func stop() -> void:
	if not falling.is_empty():
		_clear_fall()
	if not _opening.is_empty():
		_opened()


func _exit_tree() -> void:
	if is_instance_valid(_walls_for):
		_walls_for.set_obstacles("rime_sky_ice", [])


# --- Where --------------------------------------------------------------------------------------------

func _view() -> Vector3:
	var up: Vector3 = up_at(lumi().global_position)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var fwd: Vector3 = (-cam.global_basis.z if cam != null else -lumi().global_basis.z).slide(up)
	return fwd.normalized() if fwd.length() > 0.1 else SphereMath.any_perpendicular(up)


## Open clean ground, first where Lumi looks, then to his sides, then anywhere.
func _find_spot(near_m: float, far_m: float, round_: Vector3 = Vector3.ZERO) -> Variant:
	var here: Vector3 = lumi().global_position if round_ == Vector3.ZERO else round_
	var up: Vector3 = up_at(here)
	var fwd: Vector3 = _view().slide(up).normalized()
	for k: int in 60:
		var wide: float = 0.55 if k < 24 else (1.3 if k < 40 else PI)
		var at: Vector3 = here + fwd.rotated(up, _rng.randf_range(-wide, wide)) * lerpf(near_m, far_m, _rng.randf())
		if ground(at).distance_to(lumi().global_position) > minf(near_m, 25.0) - 1.0 and _free(at):
			return ground(at)
	return null


## Clean, dry and level, off every trail. spot_free() refuses a base's whole site (150 m), and that is where
## the clean ground is; here only its building ground, footprints, pads and lanes are refused.
func _ground_free(at: Vector3) -> bool:
	var up: Vector3 = up_at(at)
	var side: Vector3 = SphereMath.any_perpendicular(up)
	var mid: Vector3 = ground(at)
	for k: int in 13:
		var p: Vector3 = at if k == 0 else at + side.rotated(up, TAU * k / 6.0) * (FREE_M if k < 7 else FREE_M * 0.5)
		var c: int = grid.cell_at(p.normalized())
		if c < 0 or cells.state[c] == 5 or cells.is_dirty(c) or cells.has_flag(c, SphereCells.F_HUB):
			return false
		if absf((ground(p) - mid).dot(up)) > 0.6 or (keep_out != null and keep_out.blocks(p.normalized())):
			return false
	return land == null or not bool(land.call("line_near", mid.normalized(), FREE_M + 3.0))


func _free(at: Vector3) -> bool:
	if not _ground_free(at):
		return false
	var dir: Vector3 = at.normalized()
	var p: Vector3 = ground(at)
	for i: int in _list().size():
		if (falling.is_empty() or int(falling["i"]) != i) and ground(_dir(i)).distance_to(p) < APART_M:
			return false
	if land != null and land.has_method("entries_near"):  # the ice spires and sledges that stand about
		for e: Array in land.call("entries_near", dir, FREE_M + 10.0):
			if (e[1] as Transform3D).origin.distance_to(p) < FREE_M + 1.5:
				return false
	for tales: Node in get_tree().get_nodes_in_group("planet_trail"):  # the story's sheets of ice
		if tales.get("tales") is Dictionary:
			for tale: Node in (tales.get("tales") as Dictionary).values():
				for q: Array in ((tale.get("state") as Dictionary).get("ice", {}) as Dictionary).values():
					if terrain.ground(Vector3(q[0], q[1], q[2]).normalized()).distance_to(p) < float(q[3]) + 8.0:
						return false
	for lake: Node in get_tree().get_nodes_in_group("rime_finish"):  # the opened water
		if (lake.get("_o") as Vector3).distance_to(p) < 80.0:
			return false
	if not _nobody_at(p, BOT_M):
		return false
	# Anything else solid that somebody put there.
	var shape := SphereShape3D.new()
	shape.radius = 2.4
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.transform.origin = p + dir * 3.2
	ask.collision_mask = PhysLayers.SOLID | PhysLayers.CUBE | PhysLayers.ROBOT
	return get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


func _nobody_at(p: Vector3, r_m: float) -> bool:
	var crew: SphereCrew = SphereCrew.active
	if is_instance_valid(crew):
		for u: Dictionary in crew.near_units():
			if (u["bot"] as SphereBot).global_position.distance_to(p) < r_m:
				return false
	return true


# --- The fall -----------------------------------------------------------------------------------------

func _fall(at: Vector3, kind: String = "") -> void:
	var dir: Vector3 = at.normalized()
	var i: int = _list().size()
	_list().append({"k": kind if kind != "" else left()[0], "p": [dir.x, dir.y, dir.z], "yaw": snappedf(_yaw_to_lumi(at) + _rng.randf_range(-0.5, 0.5), 0.01), "hits": 0, "open": false})
	keep()
	# It comes over from one side, high, crosses most of the sky ahead and bends down at the end.
	var up: Vector3 = dir
	var away: Vector3 = (at - lumi().global_position).slide(up).normalized()
	var side: Vector3 = away.cross(up) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var a: Vector3 = at + side * 480.0 + away * 560.0 + up * 200.0
	var b: Vector3 = at + side * 120.0 + away * 250.0 + up * 190.0
	var node: Node3D = _ice_node(i)
	add_child(node)
	(node.get_node("Mound") as Node3D).visible = false
	var trail := MeshInstance3D.new()
	trail.mesh = _way(a, b, at)
	var mat := ShaderMaterial.new()
	mat.shader = TRAIL_SHADER
	trail.material_override = mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.extra_cull_margin = 60.0
	add_child(trail)
	falling = {"i": i, "t": 0.0, "node": node, "trail": trail, "mat": mat, "a": a, "b": b, "c": at, "shift": Vector3.ZERO, "want": Vector3.ZERO, "home": node.global_transform}
	_fall_step(0.0)
	_set_walls()
	sound("ri_sky_whistle", "whoosh", 0.55, -15.0)


func _yaw_to_lumi(at: Vector3) -> float:
	var f: Basis = SphereGrid.frame(at.normalized())
	var to: Vector3 = lumi().global_position - at
	return atan2(to.dot(f.x), to.dot(f.z))


static func _on_way(a: Vector3, b: Vector3, c: Vector3, u: float) -> Vector3:
	return a.lerp(b, u).lerp(b.lerp(c, u), u)


## The streak's ribbon: one strip along the whole way (rime_sky_trail.gdshader turns it to the camera).
static func _way(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	const N := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k: int in N + 1:
		var u: float = float(k) / N
		var p: Vector3 = _on_way(a, b, c, u)
		st.set_normal((_on_way(a, b, c, minf(u + 0.01, 1.0)) - _on_way(a, b, c, maxf(u - 0.01, 0.0))).normalized())
		for v: float in [0.0, 1.0]:
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	return st.commit()


func _fall_step(delta: float) -> void:
	falling["t"] = float(falling["t"]) + delta
	var t: float = falling["t"]
	var mat: ShaderMaterial = falling["mat"]
	if t >= FALL_S:
		if falling["node"] != null:
			_land_now()
			mat.set_shader_parameter("head", 1.0)
		mat.set_shader_parameter("after", t - FALL_S)
		if t > FALL_S + 5.0:
			_clear_fall()
		return
	falling["shift"] = (falling["shift"] as Vector3).move_toward(falling["want"], delta * 14.0)
	var u: float = pow(t / FALL_S, 1.12)
	var p: Vector3 = _on_way(falling["a"], falling["b"], falling["c"], u) + (falling["shift"] as Vector3) * u * u * u
	var node: Node3D = falling["node"]
	var home: Transform3D = falling["home"]
	var turn: float = (1.0 - u) * 9.0
	node.global_transform = Transform3D(home.basis * Basis.from_euler(Vector3(turn * 0.7, turn * 0.3, turn)), p)
	mat.set_shader_parameter("head", u)
	mat.set_shader_parameter("shift", falling["shift"])
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	mat.set_shader_parameter("light", lerpf(0.55, 1.0, sky.daylight) if sky != null else 1.0)


## Somebody walks to where it will land: it comes down a little further on.
func _fall_look() -> void:
	var t: float = falling["t"]
	if t > FALL_S - FIX_S or falling["node"] == null or falling["want"] != falling["shift"]:
		return
	var to: Vector3 = ground(falling["c"] + falling["want"])
	if _nobody_at(to, BOT_M) and to.distance_to(lumi().global_position) > 24.0:
		return
	var other: Variant = _find_spot(12.0, 34.0, to)
	if other == null:
		return
	falling["want"] = (other as Vector3) - (falling["c"] as Vector3)
	var dir: Vector3 = (other as Vector3).normalized()
	_list()[int(falling["i"])]["p"] = [dir.x, dir.y, dir.z]
	keep()
	_set_walls()


func _land_now() -> void:
	var i: int = falling["i"]
	(falling["node"] as Node3D).free()
	falling["node"] = null
	var node: Node3D = _put_up(i)
	_burst(node, 34, 1.5, 4.2)
	sound("ri_ice_land", "thud", 0.6, -7.0)
	if not state.has("told"):
		state["told"] = true
		Subtitles.say(tr(WREN_LINE), "wren")
	keep()
	ended.emit(true)


func _clear_fall() -> void:
	var landed: bool = falling["node"] == null
	if not landed:
		(falling["node"] as Node3D).free()
	(falling["trail"] as Node3D).queue_free()
	falling = {}
	if not landed:
		ended.emit(false)


# --- What stands ---------------------------------------------------------------------------------------

func _tend() -> void:
	if state.is_empty() or not state.has("list"):
		return
	var here: Vector3 = lumi().global_position
	if not falling.is_empty():
		if _flying():
			_clear_fall()
		else:
			_fall_look()
	for i: int in _list().size():
		if not falling.is_empty() and int(falling["i"]) == i and falling["node"] != null:
			continue
		var m: float = (_dir(i) * terrain.R).distance_to(here)
		if standing.has(i):
			if m > (FIND_GO_M if bool(_list()[i]["open"]) else ICE_GO_M):
				_take_down(i)
			else:
				_solid(standing[i], m < COLLIDE_M)
		elif m < PUT_UP_M:
			_put_up(i)
			break  # one a turn
	if is_instance_valid(SphereCrew.active) and (SphereCrew.active != _walls_for or _walls_n != _list().size()):
		_set_walls()


func _flying() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	return sites != null and sites.hop != null and sites.hop.flying


func _place(i: int) -> Transform3D:
	var dir: Vector3 = _dir(i)
	return Transform3D(SphereGrid.frame(dir).rotated(dir, float(_list()[i]["yaw"])), terrain.ground(dir))


func _put_up(i: int) -> Node3D:
	var open: bool = bool(_list()[i]["open"])
	var node: Node3D
	if open:
		node = Node3D.new()
		node.global_transform = _place(i)
		_add_mound(node, 0.62)
		node.add_child(Finds.build(str(_list()[i]["k"])))
		node.get_child(1).name = "Find"
	else:
		node = _ice_node(i)
	node.name = "Sky%d" % i
	add_child(node)
	standing[i] = node
	_solid(node, node.global_position.distance_to(lumi().global_position) < COLLIDE_M)
	if not open:
		_add_steam(node)
		usable(node, 3.6, _words, _strike.bind(i))
	return node


func _take_down(i: int) -> void:
	var node: Node3D = standing[i]
	if not _opening.is_empty() and int(_opening["i"]) == i:
		_opened()
	unusable(node)
	if _shake.get("node") == node:
		_shake = {}
	node.queue_free()
	standing.erase(i)


## The block with its find in it, tipped a little as it froze, the snow it threw up round its foot.
func _ice_node(i: int) -> Node3D:
	var node := Node3D.new()
	node.transform = _place(i)
	_add_mound(node, 1.0)
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.rotation = _tilt(i)
	node.add_child(tip)
	var find: Node3D = Finds.build(str(_list()[i]["k"]))
	find.name = "Find"
	find.position.y = float(Finds.LIFT.get(str(_list()[i]["k"]), 0.4))
	tip.add_child(find)
	for cs: Node in find.find_children("*", "CollisionShape3D", true, false):
		(cs as CollisionShape3D).disabled = true  # the block is what is solid
	var ice := MeshInstance3D.new()
	ice.name = "Ice"
	ice.mesh = _block_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = ICE_SHADER
	mat.set_shader_parameter("crack", _crack_of(int(_list()[i]["hits"])))
	mat.set_shader_parameter("top_dir", tip.basis.inverse() * Vector3.UP)
	ice.material_override = mat
	ice.set_meta("no_collide", true)
	tip.add_child(ice)
	var body := StaticBody3D.new()
	body.name = "Block"
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.9, 2.5, 2.0)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 0)
	body.add_child(shape)
	tip.add_child(body)
	return node


func _tilt(i: int) -> Vector3:
	var s: float = 1.0 if i % 2 == 0 else -1.0
	return Vector3(-0.07, 0.0, 0.13 * s)


static func _crack_of(hits: int) -> float:
	return clampf(float(hits) / float(HITS), 0.0, 1.0)


## Walls only near Lumi, and never closed round him if he stands in the middle of it.
func _solid(node: Node3D, near: bool) -> void:
	var inside: bool = node.global_position.distance_to(lumi().global_position) < 2.2
	if bool(node.get_meta("solid", false)) == near or (near and inside):
		return
	node.set_meta("solid", near)
	var block: Node = node.get_node_or_null("Tip/Block")
	for cs: Node in (block if block != null else node).find_children("*", "CollisionShape3D", true, false):
		(cs as CollisionShape3D).set_deferred("disabled", not near)


## The crew's robots steer round everything that lies or stands there.
func _set_walls() -> void:
	var crew: SphereCrew = SphereCrew.active
	if not is_instance_valid(crew):
		return
	_walls_for = crew
	_walls_n = _list().size()
	var circles: Array = []
	for i: int in _list().size():
		circles.append([_dir(i), 1.1 if bool(_list()[i]["open"]) else 2.0])
	crew.set_obstacles("rime_sky_ice", circles, false)


# --- Opening it ----------------------------------------------------------------------------------------

func _words() -> String:
	return tr("Crack the ice")


func _strike(i: int) -> void:
	if not standing.has(i) or bool(_list()[i]["open"]) or not _opening.is_empty():
		return
	var e: Dictionary = _list()[i]
	e["hits"] = int(e["hits"]) + 1
	var node: Node3D = standing[i]
	if int(e["hits"]) < HITS:
		keep()
		var mat: ShaderMaterial = (node.get_node("Tip/Ice") as MeshInstance3D).material_override
		mat.set_shader_parameter("crack", _crack_of(int(e["hits"])))
		_shake = {"node": node, "t": 0.0}
		_burst(node, 7, 0.6, 1.6)
		sound("ri_ice_strike", "ice_crack", 1.1 + 0.15 * int(e["hits"]), -9.0)
		return
	e["open"] = true
	keep()
	_open(i)


## The block goes to pieces, they slide off into the snow, and the find settles on its feet.
func _open(i: int) -> void:
	var node: Node3D = standing[i]
	unusable(node)
	_shake = {}
	var tip: Node3D = node.get_node("Tip")
	tip.position = Vector3.ZERO
	var find: Node3D = tip.get_node("Find")
	var was: Transform3D = tip.transform * find.transform
	tip.remove_child(find)
	tip.free()
	var steam: Node = node.get_node_or_null("Steam")
	if steam != null:
		(steam as CPUParticles3D).emitting = false
	node.add_child(find)
	find.transform = was
	node.set_meta("solid", false)
	var shards: Array = []
	var mat := ShaderMaterial.new()
	mat.shader = ICE_SHADER
	mat.set_shader_parameter("clear", 0.42)
	mat.set_shader_parameter("crack", 1.0)
	for k: int in 9:
		var a: float = TAU * k / 9.0 + _rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var mi := MeshInstance3D.new()
		mi.mesh = _shard_mesh(k % 3)
		mi.material_override = mat
		mi.scale = Vector3.ONE * _rng.randf_range(0.75, 1.25)
		mi.set_meta("no_collide", true)
		node.add_child(mi)
		var from: Vector3 = out * Vector3(1.05, 0, 0.75) + Vector3.UP * (0.45 + 0.62 * (k % 3))
		var to: Vector3 = out * _rng.randf_range(1.75, 2.7) + Vector3.UP * 0.12
		shards.append([mi, from, to, Vector3(_rng.randf_range(-2.4, 2.4), _rng.randf_range(-1.5, 1.5), _rng.randf_range(-2.4, 2.4)), 0.12 * (2 - k % 3)])
	_opening = {"i": i, "t": 0.0, "find": find, "from": was, "shards": shards, "mat": mat}
	_burst(node, 26, 1.2, 2.6)
	_open_step(0.0)
	_set_walls()
	sound("ri_ice_open", "ice_crack", 0.8, -5.0)


func _open_step(delta: float) -> void:
	_opening["t"] = float(_opening["t"]) + delta
	var t: float = _opening["t"]
	# On its feet with one small rock back.
	var k: float = clampf((t - 0.25) / SETTLE_S, 0.0, 1.0)
	var left_: float = (1.0 - k) * cos(k * 7.0) if k > 0.0 else 1.0
	var was: Transform3D = _opening["from"]
	(_opening["find"] as Node3D).transform = Transform3D(Basis.from_euler(was.basis.get_euler() * left_), was.origin * maxf(0.0, 1.0 - k * k * 6.0))
	for s: Array in _opening["shards"]:
		var u: float = clampf((t - float(s[4])) / 0.8, 0.0, 1.0)
		var sink: float = smoothstep(2.5, SHARD_S, t)
		var mi: MeshInstance3D = s[0]
		var at: Vector3 = (s[1] as Vector3).lerp(s[2], 1.0 - (1.0 - u) * (1.0 - u))
		at.y = lerpf((s[1] as Vector3).y, (s[2] as Vector3).y, u * u) - 0.55 * sink
		mi.position = at
		mi.basis = Basis.from_euler((s[3] as Vector3) * (1.0 - (1.0 - u) * (1.0 - u))).scaled(Vector3.ONE * mi.basis.get_scale().x)
	(_opening["mat"] as ShaderMaterial).set_shader_parameter("fade", 1.0 - smoothstep(SHARD_S * 0.6, SHARD_S, t))
	if t > 1.6 and not _opening.has("said"):
		_opening["said"] = true
		_line(str(_list()[int(_opening["i"])]["k"]))
	if t >= SHARD_S:
		_opened()


func _opened() -> void:
	for s: Array in _opening["shards"]:
		if is_instance_valid(s[0]):
			(s[0] as Node).queue_free()
	if is_instance_valid(_opening["find"]):
		(_opening["find"] as Node3D).transform = Transform3D.IDENTITY
	_opening = {}


func _line(kind: String) -> void:
	var text: String = tr(str(Finds.LINES[kind]))
	if Glim.is_found() and GlimDirector.of(world) != null:
		Subtitles.say(text, "glim")
	else:
		say(text)


func _live(delta: float) -> void:
	if not falling.is_empty():
		_fall_step(delta)
	if not _opening.is_empty():
		_open_step(delta)
	if not _shake.is_empty():
		_shake["t"] = float(_shake["t"]) + delta
		var t: float = _shake["t"]
		var tip: Node3D = (_shake["node"] as Node3D).get_node("Tip")
		tip.position = Vector3(sin(t * 46.0) * 0.022 * maxf(0.0, 1.0 - t * 4.0), 0, 0)
		if t > 0.25:
			_shake = {}
	if standing.is_empty():
		return
	_clock += delta
	for i: int in standing:
		if str(_list()[i]["k"]) == "traffic" and bool(_list()[i]["open"]):
			var find: Node3D = (standing[i] as Node3D).get_node_or_null("Find") as Node3D
			if find != null:
				Finds.tick_traffic(find, _clock)


# --- Snow, steam, meshes -------------------------------------------------------------------------------

static func _soft() -> StandardMaterial3D:
	if _puff_mat == null:
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.8))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_puff_mat.albedo_texture = gt
	return _puff_mat


func _particles(amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.material = _soft()
	p.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	return p


## Snow thrown up round the block: it rises a little, hangs and is gone.
func _burst(node: Node3D, amount: int, size: float, speed: float) -> void:
	var p: CPUParticles3D = _particles(amount, 1.7)
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.1
	p.direction = Vector3.UP
	p.spread = 75.0
	p.gravity = Vector3(0, -2.4, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.3
	p.color = Color(0.95, 0.97, 1.0, 0.75)
	p.position = Vector3(0, 0.5, 0)
	p.finished.connect(p.queue_free)
	node.add_child(p)
	p.emitting = true


func _add_steam(node: Node3D) -> void:
	var p: CPUParticles3D = _particles(9, 4.5)
	p.name = "Steam"
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.0, 0.1, 0.6)
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.1, 0.1, 0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.8
	p.color = Color(0.96, 0.98, 1.0, 0.3)
	p.position = Vector3(0, 2.0, 0)
	p.preprocess = p.lifetime
	node.add_child(p)


func _add_mound(node: Node3D, wide: float) -> void:
	if _mound == null:
		_mound = _mound_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Mound"
	mi.mesh = _mound
	mi.material_override = Ice.snow()
	mi.scale = Vector3(wide, 1.0 if wide >= 1.0 else 0.4, wide)
	mi.set_meta("no_collide", true)
	node.add_child(mi)


## The ring of snow round the hole it made, its outer foot under the ground.
static func _mound_mesh() -> ArrayMesh:
	const AROUND := 64
	const RINGS: Array[Vector2] = [Vector2(0.0, 0.04), Vector2(1.0, 0.1), Vector2(1.5, 0.42), Vector2(1.95, 0.5), Vector2(2.3, 0.34), Vector2(2.75, 0.12), Vector2(3.15, -0.3)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Vector2 in RINGS:
		for k: int in AROUND + 1:
			var a: float = TAU * k / AROUND
			var lump: float = 1.0 + 0.16 * sin(a * 3.0 + 0.8) + 0.1 * sin(a * 7.0 + r.x) + 0.05 * sin(a * 13.0 - r.x * 3.0)
			# Thrown up unevenly: long tongues and bays, so on bare soil it is a heap and not a plate.
			var tongue: float = 1.0 + smoothstep(1.4, 2.8, r.x) * (0.17 * sin(a * 2.0 + 1.1) + 0.15 * sin(a * 5.0 + 0.4) + 0.1 * sin(a * 9.0 + 2.0) + 0.06 * sin(a * 17.0))
			var p := Vector3(cos(a) * r.x * tongue * (0.92 + 0.08 * lump), r.y * (lump if r.y > 0.0 else 1.0), sin(a) * r.x * tongue * (0.82 + 0.08 * lump))
			st.set_uv(Vector2(p.x, p.z) * 0.4)
			st.add_vertex(p)
	for j: int in RINGS.size() - 1:
		for k: int in AROUND:
			var q: int = j * (AROUND + 1) + k
			for c: int in [q, q + AROUND + 2, q + 1, q, q + AROUND + 1, q + AROUND + 2]:
				st.add_index(c)
	# Clods that flew a little further.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var from: int = RINGS.size() * (AROUND + 1)
	for n: int in 22:
		var a: float = TAU * n / 22.0 + rng.randf_range(-0.14, 0.14)
		var size: float = rng.randf_range(0.1, 0.36)
		var mid := Vector3(cos(a), 0, sin(a) * 0.9) * rng.randf_range(2.8, 4.3 - size)
		for j: int in 4:
			var high: float = [1.0, 0.8, 0.3, -0.5][j]
			for k: int in 9:
				var b: float = TAU * k / 8.0
				var q: Vector3 = mid + Vector3(cos(b), 0, sin(b)) * size * [0.02, 0.6, 1.0, 1.1][j] * (1.0 + 0.18 * sin(b * 3.0 + n)) + Vector3(0, high * size * 0.62, 0)
				st.set_uv(Vector2(q.x, q.z) * 0.4)
				st.add_vertex(q)
		for j: int in 3:
			for k: int in 8:
				var q: int = from + j * 9 + k
				for c: int in [q, q + 10, q + 1, q, q + 9, q + 10]:
					st.add_index(c)
		from += 36
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _block_mesh() -> ArrayMesh:
	if _block == null:
		_block = _hewn(5, Vector3(1.7, 1.55, 1.25), 26, Vector3(0, 0.98, 0), 0.74)
	return _block


static func _shard_mesh(n: int) -> ArrayMesh:
	while _shards.size() <= n:
		_shards.append(_hewn(40 + _shards.size(), Vector3(0.42, 0.55, 0.26), 9, Vector3.ZERO, 0.8))
	return _shards[n]


## A broken block of ice: a box of half size `half` with its edges and corners cut off at odd angles.
## Every facet is a flat polygon; UV.x is 0 on its rim and 1 in its middle.
static func _hewn(seed_: int, half: Vector3, cuts: int, at: Vector3, deep: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var planes: Array[Plane] = []
	for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var n: Vector3 = (axis + Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16))).normalized()
		planes.append(Plane(n, (axis * half).length()))
	for k: int in cuts:
		var corner := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).sign()
		var n: Vector3 = (corner * Vector3(rng.randf_range(0.15, 1.0), rng.randf_range(0.15, 1.0), rng.randf_range(0.15, 1.0)) / half).normalized()
		planes.append(Plane(n, (corner * half).dot(n) * rng.randf_range(deep, 0.93)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in planes.size():
		var pl: Plane = planes[i]
		var x: Vector3 = pl.normal.cross(Vector3.UP if absf(pl.normal.y) < 0.9 else Vector3.RIGHT).normalized()
		var y: Vector3 = pl.normal.cross(x)
		var mid: Vector3 = pl.normal * pl.d
		var poly := PackedVector3Array([mid - x * 9 - y * 9, mid + x * 9 - y * 9, mid + x * 9 + y * 9, mid - x * 9 + y * 9])
		for j: int in planes.size():
			if j != i and poly.size() >= 3:
				poly = Geometry3D.clip_polygon(poly, planes[j])
		if poly.size() < 3:
			continue
		var c := Vector3.ZERO
		for p: Vector3 in poly:
			c += p / poly.size()
		st.set_normal(pl.normal)
		for k: int in poly.size():
			var a: Vector3 = poly[k]
			var b: Vector3 = poly[(k + 1) % poly.size()]
			if (b - a).cross(c - a).dot(pl.normal) > 0.0:  # clockwise from outside is the front
				var swap: Vector3 = a
				a = b
				b = swap
			for e: Array in [[a, 0.0], [b, 0.0], [c, 1.0]]:
				st.set_uv(Vector2(e[1], 0.0))
				st.add_vertex(at + (e[0] as Vector3))
	return st.commit()
