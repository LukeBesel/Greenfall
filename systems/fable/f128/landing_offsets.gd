extends RefCounted
## [F128] Where the ship can land when something stands in its usual place.
##
## Everything is flat geometry in the site's own frame (x, z in metres).
## The ship is a convex outline round its pad pose. An obstacle is a turned
## box (a machine's footprint), a disc (a bale, a post) or a convex outline (a
## model's real extent). A landing is safe when
##   1. the ship's outline, grown by `margin_m`, touches no obstacle,
##   2. the spot Lumi steps off to (pad * step_off, a disc of `land_r`) is free,
##   3. from that spot a straight lane `lane_m` wide and `exit_m` long leaves in
##      at least one direction without crossing an obstacle or the ship,
##   4. if he carries a bale, a disc of `bale_r` is free somewhere within
##      `drop_reach_m` of him, so the bale can be put down,
##   5. the pad stays inside `allowed` (a Callable(Vector2) -> bool, e.g.
##      SiteReach's walkable grid); no Callable means everywhere.
## plan() keeps the pad's heading and returns the nearest safe offset.
##
## Use (no class_name: preload this file):
##   const LandingOffsets := preload("res://systems/fable/f128/landing_offsets.gd")
##   var lo := LandingOffsets.new()
##   lo.outline = LandingOffsets.outline_of(HubHop.solid_shape(ship).get_faces())
##   var res := lo.plan(pad_pos, pad_yaw, obstacles, carrying)

const BOX: int = 0
const DISC: int = 1
const POLY: int = 2

var outline: PackedVector2Array = PackedVector2Array()  # convex, ship-local (x, z)
var step_off := Vector2(4.5, 3.0)   # HubHop.STEP_OFF
var margin_m: float = 0.3
var land_r: float = 0.6             # Lumi and a little room to turn
var lane_m: float = 1.2             # SiteReach.LANE_M
var exit_m: float = 4.0
var exit_dirs: int = 16
var bale_r: float = 0.45            # half the diagonal of the largest bale (0.6 m cube), rounded up
var drop_reach_m: float = 1.6
var ring_m: float = 0.5
var ring_points: int = 16
var max_offset_m: float = 8.0
var allowed: Callable = Callable()


static func box(center: Vector2, size: Vector2, yaw: float = 0.0) -> Dictionary:
	return {"kind": BOX, "at": center, "half": size * 0.5, "yaw": yaw}


static func disc(center: Vector2, radius: float) -> Dictionary:
	return {"kind": DISC, "at": center, "r": radius}


static func poly(points: PackedVector2Array) -> Dictionary:
	return {"kind": POLY, "points": Geometry2D.convex_hull(points)}


## Convex outline (x, z) of a set of 3D points, e.g. the faces of the ship's solid.
static func outline_of(points: PackedVector3Array) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for p: Vector3 in points:
		flat.append(Vector2(p.x, p.z))
	return Geometry2D.convex_hull(flat)


## Site-local (x, z) of a ship-local point for a pad at `pos` turned `yaw` round up
## (Basis(Vector3.UP, yaw) seen from above).
static func to_site(pos: Vector2, yaw: float, local: Vector2) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	return pos + Vector2(local.x * c + local.y * s, -local.x * s + local.y * c)


func ship_at(pos: Vector2, yaw: float, grow: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in outline:
		out.append(to_site(pos, yaw, p))
	if grow > 0.0 and out.size() >= 3:
		var grown: Array = Geometry2D.offset_polygon(out, grow, Geometry2D.JOIN_MITER)
		if not grown.is_empty():
			return Geometry2D.convex_hull(grown[0])
	return out


static func _box_points(o: Dictionary) -> PackedVector2Array:
	var h: Vector2 = o["half"]
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
		out.append(to_site(o["at"], float(o["yaw"]), corner))
	return out


static func _disc_points(at: Vector2, r: float, n: int = 16) -> PackedVector2Array:
	# Circumscribed, so the polygon never under-reports a touch.
	var out := PackedVector2Array()
	var rr := r / cos(PI / float(n))
	for k: int in n:
		out.append(at + Vector2(cos(TAU * k / n), sin(TAU * k / n)) * rr)
	return out


static func shape_of(o: Dictionary) -> PackedVector2Array:
	match int(o["kind"]):
		BOX:
			return _box_points(o)
		DISC:
			return _disc_points(o["at"], float(o["r"]))
	return o["points"]


static func _touch(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	if a.size() < 3 or b.size() < 3:
		return false
	return not Geometry2D.intersect_polygons(a, b).is_empty()


static func _lane(from: Vector2, dir: Vector2, length: float, width: float) -> PackedVector2Array:
	var side := Vector2(-dir.y, dir.x) * width * 0.5
	return PackedVector2Array([from - side, from + dir * length - side, from + dir * length + side, from + side])


## Why a pad pose is not safe: "" when it is, else the first rule it breaks
## ("ship", "step", "exit", "bale" or "ground") and what it hit.
func fault(pos: Vector2, yaw: float, obstacles: Array, carrying: bool = false) -> String:
	if allowed.is_valid() and not bool(allowed.call(pos)):
		return "ground"
	var hull := ship_at(pos, yaw, margin_m)
	var shapes: Array[PackedVector2Array] = []
	for o: Dictionary in obstacles:
		shapes.append(shape_of(o))
	for i: int in shapes.size():
		if _touch(hull, shapes[i]):
			return "ship:%d" % i
	var step := to_site(pos, yaw, step_off)
	if allowed.is_valid() and not bool(allowed.call(step)):
		return "ground"
	var feet := _disc_points(step, land_r)
	for i: int in shapes.size():
		if _touch(feet, shapes[i]):
			return "step:%d" % i
	var bare := ship_at(pos, yaw)
	var out_ok := false
	for k: int in exit_dirs:
		var dir := Vector2(cos(TAU * k / exit_dirs), sin(TAU * k / exit_dirs))
		var lane := _lane(step, dir, exit_m, lane_m)
		var blocked := _touch(lane, bare)
		for i: int in shapes.size():
			if blocked:
				break
			blocked = _touch(lane, shapes[i])
		if not blocked and allowed.is_valid():
			blocked = not bool(allowed.call(step + dir * exit_m))
		if not blocked:
			out_ok = true
			break
	if not out_ok:
		return "exit"
	if carrying and not _bale_spot(step, bare, shapes):
		return "bale"
	return ""


func _bale_spot(step: Vector2, bare: PackedVector2Array, shapes: Array[PackedVector2Array]) -> bool:
	for k: int in exit_dirs:
		var at := step + Vector2(cos(TAU * k / exit_dirs), sin(TAU * k / exit_dirs)) * drop_reach_m
		var b := _disc_points(at, bale_r)
		var hit := _touch(b, bare)
		for s: PackedVector2Array in shapes:
			if hit:
				break
			hit = _touch(b, s)
		if not hit and (not allowed.is_valid() or bool(allowed.call(at))):
			return true
	return false


## The nearest safe pad to `pos` with the same heading.
## {found, offset (Vector2, site x/z), pos, moved_m, tried, fault (of the usual place)}.
func plan(pos: Vector2, yaw: float, obstacles: Array, carrying: bool = false) -> Dictionary:
	var first := fault(pos, yaw, obstacles, carrying)
	var out := {"found": first == "", "offset": Vector2.ZERO, "pos": pos, "moved_m": 0.0, "tried": 1, "fault": first}
	if first == "":
		return out
	var r := ring_m
	while r <= max_offset_m + 0.0001:
		# More points on the wider rings keeps neighbours about ring_m apart.
		var n := maxi(ring_points, int(ceil(TAU * r / ring_m)))
		for k: int in n:
			var off := Vector2(cos(TAU * k / n), sin(TAU * k / n)) * r
			out["tried"] += 1
			if fault(pos + off, yaw, obstacles, carrying) == "":
				out["found"] = true
				out["offset"] = off
				out["pos"] = pos + off
				out["moved_m"] = r
				return out
		r += ring_m
	return out
