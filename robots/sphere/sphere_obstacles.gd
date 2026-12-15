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
	var sliced: StaticBody3D = yard.body if yard and yard.planet_id == "ochre" else null
	var walls: Dictionary = {}
	for b: StaticBody3D in bodies:
		if b.collision_layer == 0 and b.has_meta("layer_on"):
			continue  # PropColliders.set_active switches the whole layer off before it fades.
		for c: Node in b.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			if b == sliced and cs.shape is ConcavePolygonShape3D:
				# SiteBody is at the prefab origin. Cut in its local upright frame,
				# even for the digger's tilted bucket wheel.
				_wall_tiles(cs.transform * (cs.shape as ConcavePolygonShape3D).get_faces(), walls)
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


## Ochre batches the silo, railings and crates across the yard into one mesh.
## The sand alone undulates by a metre. A box around either seals the street.
## Find the edges at robot height once per build, sharing tiles across meshes.
const TILE_M: float = 1.25


static func _wall_tiles(faces: PackedVector3Array, walls: Dictionary) -> void:
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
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
	if _standing_height(xf, ab, vert, up) < MIN_H:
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


## [f031] How tall a shape stands (m). A machine built in play rises from a flat disc (the
## Telescope's model starts at scale (1, 0.02, 1)), and the home obstacles are measured on the
## next frame, once: read then, its 1.6 m drum was 3 cm tall, "a kerb", and the crew drove through
## the finished telescope until the next reload. A shape squashed along its up axis alone to under
## a tenth is a model still rising: it counts at its full height.
const RISING_SQUASH: float = 0.1


static func _standing_height(xf: Transform3D, ab: AABB, vert: int, up: Vector3) -> float:
	var axis: Vector3 = xf.basis[vert]
	var tall: float = absf((axis * ab.size[vert]).dot(up))
	var along: float = axis.length()
	var across: float = maxf(xf.basis[(vert + 1) % 3].length(), xf.basis[(vert + 2) % 3].length())
	if along > 1e-6 and along < across * RISING_SQUASH:
		tall *= across / along
	return tall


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


# --- [f031] True footprints and swept tests ---------------------------------------------------
# circles() covers each box with discs for steering: a thin wall 3 m long becomes a 3 m disc, so
# two machines a robot's width apart read as one lump. footprints() keeps the walls themselves
# (an oriented rectangle, or a disc for a round prop), and the swept tests below measure a whole
# drive between two points against them instead of only its two ends. Pure geometry: no node is
# changed, and circles() / for_bodies() above give the same lists as before.

## Footprint kinds (index 3 of a footprint).
const FP_RECT: int = 0
const FP_DISC: int = 1


## [[centre dir, half axis a (m, tangent), half axis b (m, tangent), kind], ...] for the same
## solid shapes circles() reads under `root`, with the same filters.
static func footprints(root: Node3D, surface: SphereSurface) -> Array:
	return footprints_for_bodies(root, surface, root.find_children("*", "StaticBody3D", true, false))


static func footprints_for_bodies(root: Node3D, surface: SphereSurface, bodies: Array[Node]) -> Array:
	var out: Array = []
	var yard := root as SitePrefab
	var sliced: StaticBody3D = yard.body if yard and yard.planet_id == "ochre" else null
	var walls: Dictionary = {}
	for b: StaticBody3D in bodies:
		if b.collision_layer == 0 and b.has_meta("layer_on"):
			continue
		for c: Node in b.get_children():
			var cs: CollisionShape3D = c as CollisionShape3D
			if cs == null or cs.shape == null or cs.disabled:
				continue
			if b == sliced and cs.shape is ConcavePolygonShape3D:
				_wall_tiles(cs.transform * (cs.shape as ConcavePolygonShape3D).get_faces(), walls)
				continue
			var ab: AABB = _shape_aabb(cs.shape)
			if ab.size == Vector3.ZERO:
				continue
			var fp: Array = _footprint_of(cs.global_transform, ab, surface, cs.shape is CylinderShape3D or cs.shape is SphereShape3D)
			if not fp.is_empty():
				out.append(fp)
	for tile: Vector2i in walls:
		var at: Vector3 = root.to_global(Vector3(tile.x, 0.0, tile.y) * TILE_M)
		var up: Vector3 = surface.up_at(at)
		var ax: Vector3 = SphereMath.tangent(root.global_basis.x, up).normalized() * TILE_M * 0.5
		out.append([up, ax, up.cross(ax), FP_RECT])
	var half: float = float(root.get("size_m")) * 0.75 if root.get("size_m") != null else 80.0
	var origin: Vector3 = surface.up_at(root.global_position)
	var kept: Array = []
	for fp: Array in out:
		if origin.angle_to(fp[0]) * surface.radius <= half and footprint_reach(fp) <= half:
			kept.append(fp)
	return kept


## The radius of the smallest disc round a footprint's centre that holds all of it (m).
static func footprint_reach(fp: Array) -> float:
	var a: float = (fp[1] as Vector3).length()
	return a if int(fp[3]) == FP_DISC else sqrt(a * a + (fp[2] as Vector3).length_squared())


static func _footprint_of(xf: Transform3D, ab: AABB, surface: SphereSurface, round_prop: bool) -> Array:
	var ctr: Vector3 = xf * ab.get_center()
	var up: Vector3 = surface.up_at(ctr)
	var axes: Array[Vector3] = [xf.basis.x * ab.size.x, xf.basis.y * ab.size.y, xf.basis.z * ab.size.z]
	var vert: int = 0
	for i: int in 3:
		if absf(axes[i].normalized().dot(up)) > absf(axes[vert].normalized().dot(up)):
			vert = i
	if _standing_height(xf, ab, vert, up) < MIN_H:
		return []
	var h: Array[Vector3] = []
	for i: int in 3:
		if i != vert:
			h.append(SphereMath.tangent(axes[i], up) * 0.5)
	var a: Vector3 = h[0] if h[0].length() >= h[1].length() else h[1]
	var b: Vector3 = h[1] if h[0].length() >= h[1].length() else h[0]
	if a.length() < 0.025:
		return []
	# An upright cylinder or a ball is round on the ground; a tipped one keeps its box.
	if round_prop and absf(a.length() - b.length()) < 0.02:
		return [up, a, b, FP_DISC]
	return [up, a, b, FP_RECT]


## Metres from ground point `p` (unit dir) to the nearest footprint edge: negative inside one.
static func footprint_clearance(p: Vector3, fps: Array, radius: float) -> float:
	var best: float = INF
	for fp: Array in fps:
		var c: Vector3 = fp[0]
		var a: Vector3 = fp[1]
		var b: Vector3 = fp[2]
		# Gnomonic step into the footprint's own tangent plane: exact at its centre.
		var rel: Vector3 = (p / maxf(p.dot(c), 1e-6) - c) * radius
		if int(fp[3]) == FP_DISC:
			best = minf(best, rel.length() - a.length())
			continue
		var ha: float = a.length()
		var hb: float = b.length()
		var u: float = absf(rel.dot(a / ha)) - ha
		var v: float = absf(rel.dot(b / hb)) - hb if hb > 1e-6 else absf(rel.dot(c.cross(a / ha)))
		best = minf(best, Vector2(maxf(u, 0.0), maxf(v, 0.0)).length() + minf(maxf(u, v), 0.0))
	return best


## The least clearance (m) a point has while it drives the great arc a -> b past obstacle circles
## ([[dir, radius_m], ...]): the arc's distance to each circle's centre less its radius. Negative
## when the drive cuts into one. Endpoints alone miss a post standing mid-run.
static func swept_clearance(a: Vector3, b: Vector3, list: Array, radius: float) -> float:
	var best: float = INF
	var normal: Vector3 = a.cross(b)
	var flat: bool = normal.length_squared() < 1e-18
	if not flat:
		normal = normal.normalized()
	for ob: Array in list:
		var p: Vector3 = ob[0]
		var d: float
		if flat or a.cross(p).dot(normal) <= 0.0 or p.cross(b).dot(normal) <= 0.0:
			d = minf(a.angle_to(p), b.angle_to(p)) * radius
		else:
			d = asin(minf(1.0, absf(p.dot(normal)))) * radius
		best = minf(best, d - float(ob[1]))
	return best


## The same for a whole drive: `from`, then each waypoint of `path` in turn.
static func path_clearance(from: Vector3, path: Array, list: Array, radius: float) -> float:
	var best: float = INF
	var at: Vector3 = from
	for wp: Vector3 in path:
		best = minf(best, swept_clearance(at, wp, list, radius))
		at = wp
	return best
