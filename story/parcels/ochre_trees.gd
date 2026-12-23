extends ParcelWork
## Trees for Ochre: six young trees from Verdance become a windbreak at Bench Cut. The dust that blows over
## the yard gets thinner with each tree and is gone with the last; the trees grow up over GROW_S.
## own: {"row": the windbreak's side of the yard, "set": [[x, y, z, kind, WorldParcels.clock()]..]}.

const ROW_M: float = 30.0           # the windbreak's middle, from the pad
const ROW_LONG: float = 17.0        # half its length
const LOOK_A := Vector3(ROW_LONG + 7.0, 2.0, 5.0)   # the last look goes from here, seen from the row's middle,
const LOOK_B := Vector3(ROW_LONG + 9.0, 4.6, 13.0)  # to here
const ROW_WIDE: float = 7.0
const TREE_GAP: float = 3.2
const GROW_S: float = 10800.0       # from a young tree to a grown one
const STREAKS: int = 46
const STREAK_BOX := Vector3(64.0, 7.0, 64.0)
const STREAK_SPEED: float = 15.0

var _ghost: Node3D
var _row: Array[Node3D] = []
var _streaks: MultiMeshInstance3D
var _streak_at := PackedVector3Array()
var _air: Transform3D
var _gust: float = 0.0


func _process(delta: float) -> void:
	super(delta)
	_blow(delta)
	_aim()


func close() -> void:
	free_thing(_ghost)
	_ghost = null
	for n: Node3D in _row:
		free_thing(n)
	_row.clear()
	free_thing(_streaks)
	_streaks = null
	super()


static func trees(d: Dictionary) -> int:
	return int(d["picks"]) + (d["packed"] as Array).size()


## The kinds in the hold, in the order they are planted: Lumi's own first.
static func cargo(d: Dictionary) -> Array:
	return WorldParcels.taken(d).map(func(i: int) -> String: return d["offers"][i]) + d["packed"]


static func planted(d: Dictionary) -> Array:
	return WorldParcels.own(d).get_or_add("set", [])


func piece(i: int, where: String) -> Node3D:
	var out: Node3D = _tree(str(def["offers"][i]), 0, {"field": 0.9, "arms": 0.7, "box": 0.8}[where])
	if where == "box":
		out.position.y = 0.4
	elif where == "arms":
		var both := Node3D.new()
		both.add_child(out)
		_ball(both)
		return both
	return out


func places_in(cell: int) -> PackedVector3Array:
	return soil_in(cell)


func new_card() -> Dictionary:
	return {"text": tr(str(def["plant"])) % planted(def).size(), "desc": tr(str(def["plant_why"]))}


func new_target() -> Variant:
	return _next_place()


# --- The windbreak -----------------------------------------------------------------------------------

func _row_frame() -> Transform3D:
	var mid: Vector3 = pad()
	var up: Vector3 = mid.normalized()
	var s: Dictionary = WorldParcels.own(def)
	if not s.get("row") is Array:
		var out: Vector3 = _clear_row(mid)
		s["row"] = [out.x, out.y, out.z]
	var at: Vector3 = mid + Vector3(s["row"][0], s["row"][1], s["row"][2]).slide(up).normalized() * ROW_M
	return upright(at, mid)


func _clear_row(mid: Vector3) -> Vector3:
	var frame: Basis = SphereGrid.frame(mid.normalized())
	var reach: TargetReach = TargetReach.for_world(world, true)
	var best: Vector3 = frame.x
	var best_n: int = -1
	for i: int in 12:
		var dir: Vector3 = frame.x.rotated(frame.y, TAU * i / 12.0)
		var along: Vector3 = frame.y.cross(dir).normalized()
		var n: int = 0
		for k: int in range(-4, 5):
			if reach.reach(field().terrain.ground((mid + dir * ROW_M + along * k * ROW_LONG / 4.0).normalized())) == "":
				n += 1
		if n > best_n:
			best_n = n
			best = dir
	return best


func set_up() -> void:
	if _ghost != null:
		return
	_air = _row_frame()
	parcels.keep()
	# No heap where trees should stand.
	var view: Object = world.get("view")
	for k: int in range(-3, 4):
		var changed: PackedInt32Array = field().clear_piles_near(field().terrain.ground((_air * Vector3(k * ROW_LONG / 3.0, 0, 0)).normalized()), 4.5)
		if view != null and view.has_method("piles_changed"):
			for c: int in changed:
				view.call("piles_changed", c)
	_ghost = Node3D.new()
	_ghost.name = "Ghost"
	add_child(_ghost)
	_dress_ghost()
	own_thing(_ghost, 3.5, func() -> String: return "E   " + tr(str(def["plant_prompt"])), _plant, func() -> bool: return _ghost.visible and not busy)


func _dress_ghost() -> void:
	for old: Node in _ghost.get_children():
		old.queue_free()
	var n: int = planted(def).size()
	if n < trees(def):
		var look: Node3D = _tree(str(cargo(def)[n]), 0, 1.0)
		for g: Node in look.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).transparency = 0.45
		_ghost.add_child(look)


func _aim() -> void:
	if _ghost == null or def.is_empty():
		return
	var patch: Node3D = world.get("patch") as Node3D
	var up: Vector3 = patch.global_position.normalized()
	var ahead: Vector3 = patch.global_basis.z.slide(up)
	if world.get("cam") != null and world.get("cam") is Node3D:
		ahead = (patch.global_position - (world.get("cam") as Node3D).global_position).slide(up)
	var p: Vector3 = field().terrain.ground((patch.global_position + ahead.normalized() * 1.7).normalized())
	_ghost.visible = fits(p) and not busy
	if _ghost.visible:
		_ghost.global_transform = upright(p, _air.origin)


func fits(p: Vector3, gap: float = TREE_GAP) -> bool:
	var l: Vector3 = _air.affine_inverse() * p
	if absf(l.x) > ROW_LONG or absf(l.z) > ROW_WIDE:
		return false
	for e: Array in planted(def):
		if Vector3(e[0], e[1], e[2]).distance_to(p) < gap:
			return false
	return true


func _next_place() -> Variant:
	if _ghost == null:
		return null
	var n: int = trees(def)
	for gap: float in [TREE_GAP + 1.8, TREE_GAP]:  # with room to stand beside it first
		for k: int in n:
			var p: Vector3 = field().terrain.ground((_air * Vector3(lerpf(-ROW_LONG + 2.0, ROW_LONG - 2.0, float(k) / (n - 1)), 0, 0)).normalized())
			if fits(p, gap):
				return p
	return _air.origin


func _plant() -> void:
	if _ghost == null or not _ghost.visible or busy:
		return
	var row: Array = planted(def)
	var p: Vector3 = _ghost.global_position
	row.append([p.x, p.y, p.z, cargo(def)[row.size()], WorldParcels.clock()])
	Audio.play("chime", 0.8 + 0.07 * row.size(), -7.0)
	Vfx.burst("dust", p + p.normalized() * 0.3, FxPalette.dust(0.5), 0.9)
	_ghost.visible = false
	_dress_ghost()
	parcels.keep()
	stand()
	var tree: Node3D = _row[_row.size() - 1]
	var full: Vector3 = tree.scale
	tree.scale = full * 0.05
	tree.create_tween().tween_property(tree, "scale", full, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if row.size() >= trees(def):
		var side: Vector3 = _open_side()
		await finish(_air * (LOOK_A * side), _air * (LOOK_B * side), _air * (Vector3(0.0, 1.6, 2.0) * side))
		free_thing(_ghost)
		_ghost = null


## The corner of the row the last look is taken from: the one with the fewest walls and wrecks in the way.
func _open_side() -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var best := Vector3.ONE
	var least: int = 1 << 20
	for side: Vector3 in [Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]:
		var shut: int = 0
		for eye: Vector3 in [LOOK_A, LOOK_A.lerp(LOOK_B, 0.5), LOOK_B]:
			for k: int in range(-2, 3):
				# From the row to the eye: a ray that starts inside a solid does not see it.
				var rq := PhysicsRayQueryParameters3D.create(_air * Vector3(k * ROW_LONG / 3.0, 2.4, 0.0), _air * (eye * side), PhysLayers.SOLID | PhysLayers.WORLD | PhysLayers.MOUND)
				if not space.intersect_ray(rq).is_empty():
					shut += 1
		if shut < least:
			least = shut
			best = side
	return best


## The windbreak, grown as far as its time.
func stand() -> void:
	while _row.size() < planted(def).size():
		var e: Array = planted(def)[_row.size()]
		var k: float = grown(float(e[4]))
		var tree: Node3D = _tree(str(e[3]), 0 if k < 0.34 else (1 if k < 0.8 else 2), lerpf(1.0, 1.15, k))
		add_child(tree)
		var up: Transform3D = upright(Vector3(e[0], e[1], e[2]), pad())
		var size: Vector3 = tree.scale
		tree.global_transform = Transform3D(up.basis.rotated(up.basis.y, _row.size() * 2.1), up.origin)
		tree.scale = size
		_row.append(tree)


static func grown(since: float) -> float:
	return clampf((WorldParcels.clock() - since) / GROW_S, 0.0, 1.0)


static func wind(d: Dictionary) -> float:
	return 1.0 - clampf(float(planted(d).size()) / trees(d), 0.0, 1.0)


func _blow(delta: float) -> void:
	var on: bool = _ghost != null and not def.is_empty() and wind(def) > 0.0
	if not on:
		if _streaks != null:
			_streaks.queue_free()
			_streaks = null
		return
	if _streaks == null:
		_streaks = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var quad := QuadMesh.new()
		quad.size = Vector2(3.4, 0.045)
		quad.orientation = PlaneMesh.FACE_Y
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(1.0, 0.86, 0.66, 0.34)
		quad.material = mat
		mm.mesh = quad
		mm.instance_count = STREAKS
		_streaks.multimesh = mm
		_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_streaks.custom_aabb = AABB(-STREAK_BOX, STREAK_BOX * 2.0)
		add_child(_streaks)
		_streaks.global_transform = Transform3D(_air.basis, _air.origin + _air.basis.z * STREAK_BOX.z * 0.3)
		_streak_at.resize(STREAKS)
		for i: int in STREAKS:
			_streak_at[i] = Vector3(randf_range(-0.5, 0.5), randf_range(0.05, 1.0), randf_range(-0.5, 0.5)) * STREAK_BOX
	_gust += delta
	var speed: float = STREAK_SPEED * (0.75 + 0.25 * sin(_gust * 0.9))
	_streaks.multimesh.visible_instance_count = ceili(STREAKS * wind(def))
	for i: int in STREAKS:
		var v: Vector3 = _streak_at[i]
		v.z += speed * delta * (0.8 + 0.4 * float(i % 5) / 4.0)
		if v.z > STREAK_BOX.z * 0.5:
			v = Vector3(randf_range(-0.5, 0.5) * STREAK_BOX.x, randf_range(0.05, 1.0) * STREAK_BOX.y, -STREAK_BOX.z * 0.5)
		_streak_at[i] = v
		_streaks.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -PI * 0.5), v + Vector3.UP * sin(_gust * 2.0 + i) * 0.2))


func _tree(kind: String, age: int, size: float) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = FloraKit.mesh(FloraKit.tree(FloraKit.TREES.find(kind), age, false))
	mi.material_override = FloraKit.material()
	mi.scale = Vector3.ONE * size
	return mi


func _ball(on: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.26
	m.height = 0.42
	mi.mesh = m
	mi.material_override = paint(Color(0.24, 0.16, 0.1))
	on.add_child(mi)
