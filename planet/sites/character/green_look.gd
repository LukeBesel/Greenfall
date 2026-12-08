extends BaseLook
## Common ground for the green suburbs' builders (garden_row, tank_hill, lake_light): pieces go into
## four KitMesh builders per group: "s" structures (always shown; their materials take the state),
## "g" green (leaves, crops: repaired and restored), "d" dead (dry weeds, bare soil: broken only),
## "f" bloom (blossom, fruit, flowers, bunting: restored only). Warm lamps light at level 4.

const K = preload("res://planet/sites/character/green_kit.gd")

var mis: Array[MeshInstance3D] = []
var dead: Array[Node3D] = []
var green: Array[Node3D] = []
var bloom: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var stats: Dictionary = {}


func set_state(_c: BaseCharacter, state: String, level: int) -> void:
	for mi: MeshInstance3D in mis:
		if not (mi in green or mi in dead or mi in bloom):
			K.apply(mi, state, level >= 2)
	for n: Node3D in dead:
		n.visible = state == "broken"
	for n: Node3D in green:
		n.visible = state != "broken"
	for n: Node3D in bloom:
		n.visible = state == "restored"
	for l: OmniLight3D in lights:
		l.visible = level >= 4


func _builders(seed_v: int) -> Dictionary:
	return {"s": KitMesh.Builder.new(seed_v), "g": KitMesh.Builder.new(seed_v + 1),
		"d": KitMesh.Builder.new(seed_v + 2), "f": KitMesh.Builder.new(seed_v + 3)}


func _commit(c: BaseCharacter, bs: Dictionary, xf: Transform3D, tag: String = "Piece") -> void:
	var groups: Dictionary = {"s": mis, "g": green, "d": dead, "f": bloom}
	for k: String in ["s", "g", "d", "f"]:
		var b: KitMesh.Builder = bs[k]
		if b.surf.is_empty():
			continue
		# plant groups keep their own look (green is always green): only their visibility changes
		var st: String = c.state if k == "s" else ("broken" if k == "d" else "restored")
		var mi: MeshInstance3D = c.add_kit(b, xf, st)
		K.apply(mi, st, c.level >= 2 or k != "s")
		mi.name = "%s_%s" % [tag, k]
		mis.append(mi)
		if k != "s":
			(groups[k] as Array).append(mi)


func _bump(key: String, by: float = 1.0) -> void:
	stats[key] = float(stats.get(key, 0.0)) + by


## Site-space AABB of a local rect (centre, size) under a block transform.
static func _site_rect(tb: Transform3D, ctr: Vector2, size: Vector2) -> Rect2:
	var r := Rect2()
	var first: bool = true
	for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var p: Vector3 = tb * Vector3(ctr.x + q.x * size.x, 0, ctr.y + q.y * size.y)
		if first:
			r = Rect2(Vector2(p.x, p.z), Vector2.ZERO)
			first = false
		else:
			r = r.expand(Vector2(p.x, p.z))
	return r


func _solid(c: BaseCharacter, tb: Transform3D, ctr: Vector2, size: Vector3, local_yaw: float = 0.0) -> void:
	var p: Vector3 = tb * Vector3(ctr.x, 0, ctr.y)
	c.solid(p, size, tb.basis.get_euler().y + local_yaw)


## A block's frame: centre, +z towards the yard (the block's front), x along the front.
static func _block_xf(r: Rect2) -> Transform3D:
	var bc: Vector2 = r.get_center()
	var f: Vector2 = -bc
	f = Vector2(signf(f.x), 0.0) if absf(f.x) > absf(f.y) + 1.0 else Vector2(0.0, signf(f.y))
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), Vector3(bc.x, 0, bc.y))


func _bench(b: KitMesh.Builder, t: Transform3D) -> void:
	for x: float in [-0.75, 0.75]:
		K.bx(b, "dark_steel", Vector3(0.08, 0.45, 0.5), t * K.x(Vector3(x, 0.22, 0)))
	K.bx(b, K.TIMBER, Vector3(1.8, 0.06, 0.45), t * K.x(Vector3(0, 0.46, 0)))
	K.bx(b, K.TIMBER, Vector3(1.8, 0.35, 0.05), t * K.x(Vector3(0, 0.78, -0.22), Vector3(-12, 0, 0)))


## Clipped hedge round a block's local square of half-size h, a gate of `gate` m mid-side.
func _hedge_ring(b: KitMesh.Builder, h: float, gate: float = 3.4) -> void:
	for side: int in 4:
		var rot := Basis(Vector3.UP, side * PI * 0.5)
		var a: Vector3 = rot * Vector3(-h, 0, h)
		var e: Vector3 = rot * Vector3(h, 0, h)
		var m: Vector3 = (a + e) * 0.5
		var dir: Vector3 = (e - a).normalized()
		K.hedge(b, a, m - dir * gate * 0.5, 1.05, 0.75)
		K.hedge(b, m + dir * gate * 0.5, e, 1.05, 0.75)


## Triangles in this layer's meshes (for the [base-look] line).
func _tris() -> int:
	var n: int = 0
	var by: Dictionary = {}
	for mi: MeshInstance3D in mis:
		var am2: ArrayMesh = mi.mesh as ArrayMesh
		if am2:
			for i: int in am2.get_surface_count():
				var kk: String = mi.name.get_slice("_", 0) + "/" + mi.name.get_slice("_", 1) + "/" + am2.surface_get_name(i)
				by[kk] = int(by.get(kk, 0)) + am2.surface_get_array_index_len(i) / 3
	if OS.has_environment("GF_TRIS"):
		print(by)
	for mi: MeshInstance3D in mis:
		var am: ArrayMesh = mi.mesh as ArrayMesh
		if am:
			for i: int in am.get_surface_count():
				n += am.surface_get_array_index_len(i) / 3
	return n
