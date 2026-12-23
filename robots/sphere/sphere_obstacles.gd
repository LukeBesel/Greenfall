class_name SphereObstacles
extends RefCounted
## [orbC] Buildings and big props of a hub site, for globe robots (which are kinematic and never
## touch physics): every collision shape of a SitePrefab (its SiteBody, or a builder's own bodies)
## becomes ground circles. Circles go to SphereSwarm.obstacles (local keep-right avoidance) and the
## cells under them are blocked for SpherePath routes and job claims, so crews drive round the
## kit buildings instead of through them. Any planet's site works (it reads colliders, not
## builder data).

## Shapes lower than this (m) are walked over (kerbs, slabs).
const MIN_H: float = 0.9
## Long shapes are split into circles about this far apart (m).
const STEP_M: float = 3.0


## [[dir, radius_m], ...] for the solid shapes under `root` (a SitePrefab), in world space.
static func circles(root: Node3D, surface: SphereSurface, step_m: float = STEP_M) -> Array:
	return for_bodies(root, surface, root.find_children("*", "StaticBody3D", true, false), step_m)


## Keep the same site frame and extent when only the yard's movable props change.
static func for_bodies(root: Node3D, surface: SphereSurface, bodies: Array[Node], step_m: float = STEP_M) -> Array:
	var out: Array = []
	var yard := root as SitePrefab
	var sliced: bool = yard != null and not PlanetCfg.uses_towns(yard.planet_id)
	var to_yard: Transform3D = root.global_transform.affine_inverse()
	var walls: Dictionary = {}
	var grounds: Dictionary = _ground_sizes(root) if sliced else {}
	for b: StaticBody3D in bodies:
		if b.collision_layer == 0 and b.has_meta("layer_on"):
			continue  # PropColliders.set_active switches the whole layer off before it fades.
		for c: Node in b.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			if sliced and cs.shape is ConcavePolygonShape3D:
				# Cut in the prefab's upright frame, even for the digger's tilted
				# bucket wheel and for a site that brings its own bodies (Rime's snow).
				var faces := (cs.shape as ConcavePolygonShape3D).get_faces()
				_wall_tiles(to_yard * cs.global_transform * faces, walls, grounds.has(faces.size()))
				continue
			var ab: AABB = _shape_aabb(cs.shape)
			if ab.size == Vector3.ZERO:
				continue
			out.append_array(_circles_of(cs.global_transform, ab, surface, step_m))
	for tile: Vector2i in walls:
		var pt := Vector3(tile.x, 0.0, tile.y) * TILE_M
		out.append([surface.up_at(root.to_global(pt)), TILE_M * 0.8])
	# Only the site's own ground: shapes far off the pad (sky props, beacons) are not buildings.
	var half: float = float(root.get("size_m")) * 0.75 if root.get("size_m") != null else 80.0
	var at: Vector3 = surface.up_at(root.global_position)
	var kept: Array = []
	for ob: Array in out:
		if at.angle_to(ob[0]) * surface.radius <= half and float(ob[1]) <= half:
			kept.append(ob)
	return kept


## The prefab planets batch the silo, railings and crates across the yard into one mesh (Ochre,
## Anvil), and the sand and the snow undulate by a metre and more. A box around either seals the
## street: on Rime and Anvil the whole crew stood walled in at home.
## Find the edges at robot height once per build, sharing tiles across meshes.
const TILE_M: float = 1.25
## The base's own ground is no wall where a robot can drive up it: Rime's snow lies up to 2.5 m high,
## and every gentle drift that passed MIN_H ran round the yard as a wall. Robots stood before it with
## their wheels turning. Only its steep faces (over 45 degrees) are still driven round.
const CLIMB_Y: float = 0.707


## How many corners the drawn ground of a site has (RobotVisual.FLOOR_NAMES): its collider is made of
## the same triangles, and that tells it from the buildings. The triangle mesh asked for here is kept
## by the mesh; the robots stand on it later, so it is made while the base goes up.
static func _ground_sizes(root: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for k: String in RobotVisual.FLOOR_NAMES:
		for m: MeshInstance3D in root.find_children(k, "MeshInstance3D", true, false):
			var tm: TriangleMesh = m.mesh.generate_triangle_mesh() if m.mesh != null else null
			if tm != null:
				out[tm.get_faces().size()] = true
	return out


static func _wall_tiles(faces: PackedVector3Array, walls: Dictionary, ground: bool = false) -> void:
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		if ground:
			var n: Vector3 = (b - a).cross(c - a)
			if absf(n.y) >= n.length() * CLIMB_Y:  # (a face without area too)
				continue
		# Put the vertex on the opposite side of the cut in a.
		if (a.y >= MIN_H) == (b.y >= MIN_H):
			if (a.y >= MIN_H) == (c.y >= MIN_H):
				continue
			a = c
			c = faces[i]
		elif (a.y >= MIN_H) == (c.y >= MIN_H):
			a = b
			b = faces[i]
		var from := a.lerp(b, (MIN_H - a.y) / (b.y - a.y))
		var to := a.lerp(c, (MIN_H - a.y) / (c.y - a.y))
		var steps := maxi(1, ceili(from.distance_to(to) / TILE_M))
		for j: int in steps + 1:
			var p := from.lerp(to, float(j) / steps)
			walls[Vector2i(roundi(p.x / TILE_M), roundi(p.z / TILE_M))] = true


static func _shape_aabb(sh: Shape3D) -> AABB:
	if sh is BoxShape3D:
		var s: Vector3 = (sh as BoxShape3D).size
		return AABB(-s * 0.5, s)
	if sh is ConcavePolygonShape3D:
		var f: PackedVector3Array = (sh as ConcavePolygonShape3D).get_faces()
		if f.is_empty():
			return AABB()
		var ab := AABB(f[0], Vector3.ZERO)
		for p: Vector3 in f:
			ab = ab.expand(p)
		return ab
	if sh is ConvexPolygonShape3D:
		var pts: PackedVector3Array = (sh as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		var ab2 := AABB(pts[0], Vector3.ZERO)
		for p: Vector3 in pts:
			ab2 = ab2.expand(p)
		return ab2
	if sh is CylinderShape3D:
		var cy: CylinderShape3D = sh
		return AABB(Vector3(-cy.radius, -cy.height * 0.5, -cy.radius), Vector3(cy.radius * 2.0, cy.height, cy.radius * 2.0))
	if sh is SphereShape3D:
		var r: float = (sh as SphereShape3D).radius
		return AABB(-Vector3.ONE * r, Vector3.ONE * r * 2.0)
	return AABB()


## Circles covering an oriented box's ground footprint (local up = the radial direction there).
static func _circles_of(xf: Transform3D, ab: AABB, surface: SphereSurface, step_m: float = STEP_M) -> Array:
	var ctr: Vector3 = xf * ab.get_center()
	var up: Vector3 = surface.up_at(ctr)
	# The box's three axes in world space; the two most horizontal span the footprint.
	var axes: Array[Vector3] = [xf.basis.x * ab.size.x, xf.basis.y * ab.size.y, xf.basis.z * ab.size.z]
	var vert: int = 0
	for i: int in 3:
		if absf(axes[i].normalized().dot(up)) > absf(axes[vert].normalized().dot(up)):
			vert = i
	if absf(axes[vert].dot(up)) < MIN_H:
		return []
	var h: Array[Vector3] = []
	for i: int in 3:
		if i != vert:
			h.append(SphereMath.tangent(axes[i], up))
	var a: Vector3 = h[0] if h[0].length() >= h[1].length() else h[1]
	var b: Vector3 = h[1] if h[0].length() >= h[1].length() else h[0]
	var long_m: float = a.length()
	var short_m: float = b.length()
	if long_m < 0.05:
		return []
	# Tile the footprint with circles at most step_m apart: a tight fit, so robots can work right
	# up to a wall instead of keeping off a building's whole bounding circle.
	var na: int = maxi(1, ceili(long_m / step_m))
	var nb: int = maxi(1, ceili(short_m / step_m))
	var r: float = sqrt(pow(long_m / na * 0.5, 2.0) + pow(short_m / nb * 0.5, 2.0))
	var out: Array = []
	for i: int in na:
		for j: int in nb:
			var p: Vector3 = ctr + a * ((float(i) + 0.5) / na - 0.5) + b * ((float(j) + 0.5) / nb - 0.5)
			out.append([surface.up_at(p), r])
	return out


## Cells whose centre lies inside any circle (shrunk by `margin_m`, so a cell only half under a
## wall stays usable).
static func blocked_cells(grid: SphereGrid, list: Array, margin_m: float = 2.0) -> PackedInt32Array:
	var seen: Dictionary = {}
	for ob: Array in list:
		var d: Vector3 = ob[0]
		var r: float = float(ob[1]) - margin_m
		if r <= 0.0:
			continue
		for c: int in grid.cells_within(d, r):
			if grid.centers[c].angle_to(d) * grid.radius_m <= r:  # cells_within always returns its start cell
				seen[c] = true
	var out := PackedInt32Array()
	for c: int in seen:
		out.append(c)
	return out
