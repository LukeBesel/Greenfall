class_name SitePrefab
extends Node3D
## [orbD] One hub (or landmark) site on a walkable globe: the node PlanetEnvs.build_site returns.
## It sits at the site's transform (origin on the level pad, +Y = surface normal, x east, z south)
## and holds the planet's own prefab built in site-local metres, plus:
## - anchors: Marker3D children under "Anchors" named depot, bench, rocket_pad, door (and any extra
##   ones a builder adds). anchor(name) / anchor_xf(name) find them; the defaults keep to the
##   prefab's clear core, so the hub's own machines never land inside a building.
## - collision: one StaticBody3D (layer 1, which SphereMotor's ground ray reads) with trimesh
##   shapes of the prefab's solid meshes, unless the builder made its own bodies.
## - set_stage(level 1..5) / set_restoration(0..1): live re-dress. Builders that can re-dress in
##   place (TideSite / RimeHubSite.set_state, VerdanceSite.set_level) do;
##   the rest are rebuilt.

signal rebuilt
## Anchors moved out of the prefab's geometry (SiteReach.fix_anchors): re-read them.
signal anchors_moved(names: PackedStringArray)

const ANCHORS: Array[String] = ["depot", "bench", "rocket_pad", "door"]
## Meshes lower than this (m) get no collider: decals, puddles, ground patches and thin litter.
const MIN_COLLIDE_H: float = 0.9

var planet_id: String = ""
var site_id: String = ""
var kind: String = "hub"
var stage: int = 1
var restoration: float = 0.0
var size_m: float = 90.0
var clear_core_m: float = 12.0
## Site-local frame of the clear work area. A landmark can fill the site centre.
var yard_frame: Transform3D = Transform3D.IDENTITY
## The globe site this stands on (SphereTerrain.reserve_site), {} in a preview.
var site: Dictionary = {}
## Builds the content under the given parent: func(parent: Node3D, stage: int, restoration: float) -> Node3D.
var builder: Callable
## Re-dresses in place: func(content: Node3D, stage: int, restoration: float) -> bool (false: rebuild).
var restyler: Callable
var content: Node3D
var anchors_root: Node3D
var body: StaticBody3D
var build_ms: int = 0
var is_built: bool = false
## [orbD] A start site: the yard's anchors (VerdanceSite.START_YARD_ANCHORS) fill in where the
## planet's own prefab has none.
var start_yard: bool = false
## Anchors the planet's own builder laid out (anchors()): fix_anchors leaves them where they are.
var designed := PackedStringArray()


func _init() -> void:
	anchors_root = Node3D.new()
	anchors_root.name = "Anchors"
	add_child(anchors_root)


var _build_gen: int = 0  # [perf] a newer build() while an older one still waits on its colliders


## Builds (or rebuilds) the content and its collision.
func build() -> void:
	var t0: int = Time.get_ticks_msec()
	_build_gen += 1
	var gen: int = _build_gen
	is_built = false
	designed = PackedStringArray()
	# Ochre rebuilds its entire yard on each level. Keep cooked geometry for
	# just this swap, including buildings that move but keep the same mesh.
	var previous: Dictionary = {}
	if planet_id == "ochre" and body:
		for child: Node in body.get_children():
			var cs := child as CollisionShape3D
			if cs and cs.shape is ConcavePolygonShape3D:
				var shape := cs.shape as ConcavePolygonShape3D
				previous[shape.get_faces()] = shape
	if content:
		content.free()
		content = null
	if body:
		body.free()
		body = null
	var holder := Node3D.new()
	holder.name = "Content"
	add_child(holder)
	if builder.is_valid():
		var made: Variant = await builder.call(holder, stage, restoration)
		if made is Node and is_instance_valid(made) and (made as Node).has_signal("made") and not bool((made as Node).get("_made")):
			await (made as Node).made  # [v6qa] the site's own signal: dropped cleanly if the town is freed mid-build
	content = holder
	if not _has_own_bodies(holder):
		if BuildBudget.active() and is_inside_tree():
			var sb: StaticBody3D = await collision_for_async(holder, self, previous)  # [perf] a few shapes a slice (Ochre: 80-180 ms, Anvil: 200-390 ms in one frame)
			if gen != _build_gen or not is_instance_valid(holder) or not is_inside_tree():
				if is_instance_valid(sb):
					sb.queue_free()  # a newer build() took over meanwhile
				return
			body = sb
		else:
			body = collision_for(holder, self, previous)
	_default_anchors()
	build_ms = Time.get_ticks_msec() - t0
	is_built = true
	rebuilt.emit()


func set_stage(l: int) -> void:
	l = clampi(l, 1, 5)
	if l == stage:
		return
	stage = l
	_restyle()


func set_restoration(r: float) -> void:
	r = clampf(r, 0.0, 1.0)
	if absf(r - restoration) < 0.001:
		return
	restoration = r
	_restyle()


func set_state(l: int, r: float) -> void:
	stage = clampi(l, 1, 5)
	restoration = clampf(r, 0.0, 1.0)
	_restyle()


func _restyle() -> void:
	if content and restyler.is_valid() and bool(restyler.call(content, stage, restoration)):
		return
	build()


# --- Anchors ----------------------------------------------------------------------------------

## Adds (or moves) a named anchor at a site-local position facing yaw (radians, 0 = -Z north).
func set_anchor(nm: String, pos: Vector3, yaw: float = 0.0) -> Marker3D:
	var m: Marker3D = anchors_root.get_node_or_null(nm) as Marker3D
	if m == null:
		m = Marker3D.new()
		m.name = nm
		anchors_root.add_child(m)
	m.position = pos
	m.rotation = Vector3(0, yaw, 0)
	return m


func anchor(nm: String) -> Marker3D:
	return anchors_root.get_node_or_null(nm) as Marker3D


## Global transform of an anchor (the site origin if it is missing).
func anchor_xf(nm: String) -> Transform3D:
	var m: Marker3D = anchor(nm)
	return m.global_transform if m and m.is_inside_tree() else (global_transform * m.transform if m else global_transform)


## Site-local anchor transform (works before the node is in the tree).
func anchor_local(nm: String) -> Transform3D:
	var m: Marker3D = anchor(nm)
	return m.transform if m else Transform3D.IDENTITY


func anchor_names() -> PackedStringArray:
	var out := PackedStringArray()
	for c: Node in anchors_root.get_children():
		out.append(String(c.name))
	return out


static func yard_for(definition: Dictionary) -> Transform3D:
	var spec: Dictionary = definition.get("yard_frame", {})
	if spec.is_empty():
		return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(spec["yaw_deg"]))), Vector3(spec["x"], 0.0, spec["z"]))


static func default_pad(core_m: float) -> Vector3:
	return Vector3(0, 0, -maxf(core_m, 9.0) * 0.65)


## Fills the standard anchors a builder did not set, inside the clear core: the depot east of
## the centre, the bench west, the pod door south and the rocket pad north.
func _default_anchors() -> void:
	var r: float = maxf(clear_core_m, 9.0)
	var defaults: Dictionary = {
		"depot": [Vector3(r * 0.5, 0, r * 0.3), -PI * 0.5],
		"bench": [Vector3(-r * 0.5, 0, r * 0.3), PI * 0.5],
		"door": [Vector3(0, 0, r * 0.7), 0.0],
		"rocket_pad": [default_pad(r), 0.0],
	}
	if content:  # a builder's own anchors win: func anchors() -> {name: [Vector3, yaw]}
		for c: Node in content.get_children():
			if c.has_method("anchors"):
				var own: Dictionary = c.call("anchors")
				for nm: String in own:
					set_anchor(nm, own[nm][0], own[nm][1])
					designed.append(nm)
	if start_yard:
		for nm: String in VerdanceSite.START_YARD_ANCHORS:
			if anchor(nm) == null:
				var e: Array = VerdanceSite.START_YARD_ANCHORS[nm]
				set_anchor(nm, e[0], e[1])
	for nm: String in defaults:
		if anchor(nm) == null:
			set_anchor(nm, yard_frame * (defaults[nm][0] as Vector3), defaults[nm][1] + yard_frame.basis.get_euler().y)


# --- Collision --------------------------------------------------------------------------------

static func _has_own_bodies(n: Node) -> bool:
	return not n.find_children("*", "StaticBody3D", true, false).is_empty()


## One StaticBody3D under `owner_node` with a trimesh shape per solid mesh of `root` (in the
## owner's space). MultiMeshes (junk, plants, litter) get none.
static func collision_for(root: Node3D, owner_node: Node3D, previous: Dictionary = {}) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "SiteBody"
	sb.collision_layer = 1
	sb.collision_mask = 0
	owner_node.add_child(sb)
	var inv: Transform3D = owner_node.global_transform.affine_inverse() if owner_node.is_inside_tree() else Transform3D.IDENTITY
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.visible:
			continue
		var ab: AABB = mi.mesh.get_aabb()
		if ab.size.y < MIN_COLLIDE_H or mi.has_meta("no_collide"):
			continue
		# Match the complete local triangle list, including winding. Names,
		# bounds and even stage labels can coincide across different layouts.
		var shape: Shape3D = previous.get(mi.mesh.get_faces()) if not previous.is_empty() else null
		if shape == null:
			shape = mi.mesh.create_trimesh_shape()
		if shape == null:
			continue
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = _rel_xf(mi, owner_node, inv)
		sb.add_child(cs)
	return sb


const CHUNK_FACES: int = 12000  # [perf] triangles per collider shape a slice (collision_for_async)


## [perf] collision_for spread over frames under a BuildBudget: the same triangles on the same
## body (big meshes as several shapes). The body is in the tree from the start (empty until the
## shapes come).
static func collision_for_async(root: Node3D, owner_node: Node3D, previous: Dictionary = {}) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "SiteBody"
	sb.collision_layer = 1
	sb.collision_mask = 0
	owner_node.add_child(sb)
	var inv: Transform3D = owner_node.global_transform.affine_inverse() if owner_node.is_inside_tree() else Transform3D.IDENTITY
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		await BuildBudget.check("site:colliders")
		if not is_instance_valid(n) or not is_instance_valid(sb) or not sb.is_inside_tree():
			return sb if is_instance_valid(sb) else null
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.visible:
			continue
		var ab: AABB = mi.mesh.get_aabb()
		if ab.size.y < MIN_COLLIDE_H or mi.has_meta("no_collide"):
			continue
		var tris: int = _tri_count(mi.mesh)
		if tris <= CHUNK_FACES:
			# Ochre's rebuild on a new level keeps the shapes of meshes that did not change (collision_for).
			var shape: Shape3D = previous.get(mi.mesh.get_faces()) if not previous.is_empty() else null
			if shape == null:
				shape = mi.mesh.create_trimesh_shape()
			if shape == null:
				continue
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.transform = _rel_xf(mi, owner_node, inv)
			sb.add_child(cs)
			continue
		# A merged kit batch (Tidewell's reef: ~200k triangles, 120-340 ms as one shape: the mesh
		# builds a triangle tree before the shape builds its own) becomes several shapes of the same
		# triangles, read straight from the surface arrays a slice at a time: the same ground.
		var xf: Transform3D = _rel_xf(mi, owner_node, inv)
		var am: Mesh = mi.mesh
		for si: int in am.get_surface_count():
			if am.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr: Array = am.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var cnt: int = ix.size() if ix.size() > 0 else v.size()
			cnt -= cnt % 3
			var at: int = 0
			while at < cnt:
				await BuildBudget.check("site:colliders chunk")
				if not is_instance_valid(sb) or not sb.is_inside_tree():
					return sb if is_instance_valid(sb) else null
				var e: int = mini(at + CHUNK_FACES * 3, cnt)
				var f := PackedVector3Array()
				if ix.size() > 0:
					f.resize(e - at)
					for k: int in range(at, e):
						f[k - at] = v[ix[k]]
				else:
					f = v.slice(at, e)
				var cp := ConcavePolygonShape3D.new()
				cp.set_faces(f)
				var cc := CollisionShape3D.new()
				cc.shape = cp
				cc.transform = xf
				sb.add_child(cc)
				at = e
	return sb


## Triangles in a mesh's triangle surfaces, from the counts alone (no arrays copied).
static func _tri_count(m: Mesh) -> int:
	var am: ArrayMesh = m as ArrayMesh
	if am == null:
		return 0
	var t: int = 0
	for si: int in am.get_surface_count():
		if am.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var ni: int = am.surface_get_array_index_len(si)
		t += (ni if ni > 0 else am.surface_get_array_len(si)) / 3
	return t


static func _rel_xf(n: Node3D, owner_node: Node3D, inv: Transform3D) -> Transform3D:
	if n.is_inside_tree() and owner_node.is_inside_tree():
		return inv * n.global_transform
	var xf: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p and p != owner_node:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf
