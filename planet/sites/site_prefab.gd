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
var _busy: bool = false
var _again: bool = false
## [orbD] A start site: the yard's anchors (VerdanceSite.START_YARD_ANCHORS) fill in where the
## planet's own prefab has none.
var start_yard: bool = false
## Anchors the planet's own builder laid out (anchors()): fix_anchors leaves them where they are.
var designed := PackedStringArray()


func _init() -> void:
	anchors_root = Node3D.new()
	anchors_root.name = "Anchors"
	add_child(anchors_root)


## Builds (or rebuilds) the content and its collision.
func build() -> void:
	if _busy:  # still going up in slices: dressed once more when it stands, or two towns stood in one place
		_again = true
		return
	_busy = true
	var t0: int = Time.get_ticks_msec()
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
	# Ochre's yard stands round Lumi when it goes up a level: old out and new in within one frame.
	var budget: BuildBudget = BuildBudget.current
	var at_once: bool = planet_id == "ochre" and content != null
	if at_once:
		BuildBudget.current = null
	if content:
		content.free()
		content = null
	if body:
		body.free()
		body = null
	var holder := Node3D.new()
	holder.name = "Content"
	holder.visible = not BuildBudget.active() or BuildBudget.current.play_slice_us == 0  # in play it shows once it is whole
	add_child(holder)
	if builder.is_valid():
		var made: Variant = await builder.call(holder, stage, restoration)
		if made is Node and is_instance_valid(made) and (made as Node).has_signal("made") and not bool((made as Node).get("_made")):
			await (made as Node).made  # [v6qa] the site's own signal: dropped cleanly if the town is freed mid-build
	if BuildBudget.closing:
		return
	content = holder
	if not _dress_again():
		return
	if not _has_own_bodies(holder):
		if BuildBudget.active():
			body = await _collision_in_steps(holder)
			if BuildBudget.closing:
				return
			if _again:  # a new level came while the walls went up
				if not _dress_again():
					return
				body.free()
				body = collision_for(holder, self, {}, true)
		else:
			body = collision_for(holder, self, previous, true)
	_busy = false
	holder.visible = true
	if at_once:
		BuildBudget.current = budget
	_default_anchors()
	build_ms = Time.get_ticks_msec() - t0
	is_built = true
	rebuilt.emit()


## What was asked for while it went up. False: it is being built anew.
func _dress_again() -> bool:
	if not _again:
		return true
	_again = false
	if restyler.is_valid() and bool(restyler.call(content, stage, restoration)):
		return true
	_busy = false
	build()
	return false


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
	if _busy and content:  # its walls are still going up
		_again = true
		return
	if content and restyler.is_valid() and bool(restyler.call(content, stage, restoration)):
		# A re-dress shows and hides stage groups. A generated body must follow what is shown.
		if body and not _has_own_bodies(content):
			var previous: Dictionary = {}
			for child: Node in body.get_children():
				var cs := child as CollisionShape3D
				if cs and cs.shape is ConcavePolygonShape3D:
					previous[(cs.shape as ConcavePolygonShape3D).get_faces()] = cs.shape
			body.free()
			body = collision_for(content, self, previous, true)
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
		var plan: Dictionary = VerdanceSite.start_yard_plan(planet_id)
		for nm: String in plan:
			if anchor(nm) == null:
				var e: Array = plan[nm]
				set_anchor(nm, e[0], e[1])
		if "depot" in designed and plan.has("recycler"):  # a site with a scale spot of its own: the feeder and recycler go with it
			var frame: Transform3D = anchor_local("depot") * Transform3D(Basis(), -Stations.SCALE_POS)
			for nm: String in ["stations", "recycler"]:
				if not nm in designed:
					var at: Vector3 = frame * (Stations.HOPPER_POS if nm == "stations" else Stations.RECYCLER_POS)
					set_anchor(nm, at, frame.basis.get_euler().y)
	for nm: String in defaults:
		if anchor(nm) == null:
			set_anchor(nm, yard_frame * (defaults[nm][0] as Vector3), defaults[nm][1] + yard_frame.basis.get_euler().y)


# --- Collision --------------------------------------------------------------------------------

static func _has_own_bodies(n: Node) -> bool:
	return not n.find_children("*", "StaticBody3D", true, false).is_empty()


## One StaticBody3D under `owner_node` with a trimesh shape per solid mesh of `root` (in the
## owner's space). MultiMeshes (junk, plants, litter) get none.
static func collision_for(root: Node3D, owner_node: Node3D, previous: Dictionary = {}, shown_only: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "SiteBody"
	sb.collision_layer = 1
	sb.collision_mask = 0
	owner_node.add_child(sb)
	var inv: Transform3D = owner_node.global_transform.affine_inverse() if owner_node.is_inside_tree() else Transform3D.IDENTITY
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var cs: CollisionShape3D = _solid(n as MeshInstance3D, root, owner_node, inv, previous, shown_only)
		if cs != null:
			sb.add_child(cs)
	return sb


## collision_for() for a base that goes up in play or behind the loading screen, a few ms a frame.
func _collision_in_steps(root: Node3D) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "SiteBody"
	sb.collision_layer = 1
	sb.collision_mask = 0
	add_child(sb)
	var inv: Transform3D = global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	# The physics engine builds a shape only at its next step, where no clock here sees it (about 1.5 ms
	# for 1000 triangles): so many triangles a frame, and no more.
	var most: int = SHAPE_TRIS if BuildBudget.active() and BuildBudget.current.play_slice_us > 0 else SHAPE_TRIS * 6
	var laid: int = 0
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if not is_instance_valid(n) or (n as MeshInstance3D).mesh == null:
			continue
		var mi: MeshInstance3D = n
		var tris: int = _triangles(mi.mesh)
		if tris <= SHAPE_TRIS:
			if laid > 0 and laid + tris > most:
				if not await BuildBudget.breath("site collision"):
					return sb
				laid = 0
				if not is_instance_valid(mi):
					continue
			var cs: CollisionShape3D = _solid(mi, root, self, inv, {}, true)
			if cs != null:
				sb.add_child(cs)
				laid += tris
		elif _collides(mi, root, true):
			# A whole building in one shape is up to a tenth of a second of work: in pieces.
			var xf: Transform3D = _rel_xf(mi, self, inv)
			var pieces: Array[PackedVector3Array] = []
			for k: int in mi.mesh.get_surface_count():
				var arrays: Array = mi.mesh.surface_get_arrays(k)
				if not await BuildBudget.done(BuildBudget.add_task(_cut_faces.bind(arrays, pieces), "site collision"), "site collision"):
					return sb
			for piece: PackedVector3Array in pieces:
				@warning_ignore("integer_division")
				var n_tris: int = piece.size() / 3
				if laid > 0 and laid + n_tris > most:
					if not await BuildBudget.breath("site collision"):
						return sb
					laid = 0
				var shape := ConcavePolygonShape3D.new()
				shape.set_faces(piece)
				var part := CollisionShape3D.new()
				part.shape = shape
				part.transform = xf
				sb.add_child(part)
				laid += n_tris
		if BuildBudget.due() and not await BuildBudget.breath("site collision"):
			return sb
	return sb


const SHAPE_TRIS: int = 5000


static func _triangles(mesh: Mesh) -> int:
	var am := mesh as ArrayMesh
	if am == null:
		return 0
	var n: int = 0
	for k: int in am.get_surface_count():
		var c: int = am.surface_get_array_index_len(k)
		n += c if c > 0 else am.surface_get_array_len(k)
	@warning_ignore("integer_division")
	return n / 3


## On a worker: a surface's triangles in pieces of about SHAPE_TRIS. Cut where one part of the model ends
## (the next triangle shares no corner with the last), so no flat face gets a seam in the middle.
static func _cut_faces(arrays: Array, out: Array[PackedVector3Array]) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		idx.resize(v.size())
		for i: int in v.size():
			idx[i] = i
	var piece := PackedVector3Array()
	var top: int = -1  # the highest corner used so far: parts are added one after the other
	for i: int in range(0, idx.size() - 2, 3):
		var low: int = mini(idx[i], mini(idx[i + 1], idx[i + 2]))
		if piece.size() >= SHAPE_TRIS * 3 and low > top:
			out.append(piece)
			piece = PackedVector3Array()
		top = maxi(top, maxi(idx[i], maxi(idx[i + 1], idx[i + 2])))
		piece.append(v[idx[i]])
		piece.append(v[idx[i + 1]])
		piece.append(v[idx[i + 2]])
	if not piece.is_empty():
		out.append(piece)


static func _collides(mi: MeshInstance3D, root: Node3D, shown_only: bool) -> bool:
	if mi.mesh == null or not mi.visible or shown_only and not _shown(mi, root):
		return false  # hidden itself or by a stage group (TideSite Ruin / Green / Future)
	return mi.mesh.get_aabb().size.y >= MIN_COLLIDE_H and not mi.has_meta("no_collide")


static func _solid(mi: MeshInstance3D, root: Node3D, owner_node: Node3D, inv: Transform3D, previous: Dictionary, shown_only: bool) -> CollisionShape3D:
	if not _collides(mi, root, shown_only):
		return null
	# Match the complete local triangle list, including winding. Names,
	# bounds and even stage labels can coincide across different layouts.
	var shape: Shape3D = previous.get(mi.mesh.get_faces()) if not previous.is_empty() else null
	if shape == null:
		shape = mi.mesh.create_trimesh_shape()
	if shape == null:
		return null
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = _rel_xf(mi, owner_node, inv)
	return cs


static func _shown(n: Node, root: Node) -> bool:
	while n != null and n != root:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true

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
