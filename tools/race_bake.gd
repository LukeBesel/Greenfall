extends Node
## Dev: lays out the races' courses (planet/races/) on the real planet and writes them to
## data/race_courses/<planet>.json. The planets' seeds are fixed, so every player has the same courses.
## Run it again when a base, the arches or a planet's seed change:
##   godot --headless --path . -- --fresh --save-dir=race_bake --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --hop-skip --rocket-tier=9 --race-bake
## `--race-bake=ID` lays out one race only. `--race-site=N --race-chart=150` prints a chart of base N, 150 m
## to each side: . free, b building, s something solid, w water; a row every 6 m, a letter every 3 m.
## What to lay out: "course" of each race in data/races.json.

const Way := preload("res://planet/races/race_way.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")
const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")

var world: Node
var so: SliceOrbit
var grid: SphereGrid
var terrain: SphereTerrain
var _r: float


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	world = get_parent()
	so = world.get("orbit")
	await Loader.wait_done()
	await get_tree().create_timer(3.0).timeout
	grid = so.globe.grid
	terrain = so.globe.terrain
	_r = terrain.R
	var planet: String = PlanetCfg.current_or("verdance")
	var path: String = "res://data/race_courses/%s.json" % planet
	DirAccess.make_dir_recursive_absolute("res://data/race_courses")
	var out: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	out["seed"] = so.globe.seed_value
	out["courses"] = out.get("courses", {})
	var only: String = DevHooks.get_s("race-bake", "")
	if DevHooks.has("race-site"):  # only a chart of a base, to lay a new course on
		await _land({"course": {"site": int(DevHooks.get_f("race-site", 0.0))}})
		get_tree().quit()
		return
	for def: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/races.json"))["races"]:
		if def["planet"] != planet or (only not in ["", "1", "true"] and only != def["id"]):
			continue
		var made: Dictionary = await _sea(def) if def["ride"] == "boat" else await _land(def)
		if made.is_empty():
			print("[race-bake] FAIL %s: no course" % def["id"])
			continue
		out["courses"][def["id"]] = made
		print("[race-bake] ok %s: %d gates, %.0f m" % [def["id"], (made["gates"] as Array).size(), float(made["length_m"])])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", true).replace("},\"", "},\n\"") + "\n")
	f.close()
	get_tree().quit()


# --- The way: through points given in metres round a base --------------------------------------------

## A place `x` metres to the right of and `z` metres behind the middle of the course's own frame.
func _spot(f: Transform3D, x: float, z: float) -> Vector3:
	return (f.origin + f.basis.x.normalized() * x + f.basis.z.normalized() * z).normalized()


## Smooth through all points and back to the first one.
func _curve(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = pts.size()
	for i: int in n:
		var a: Vector3 = pts[(i + n - 1) % n]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[(i + 1) % n]
		var d: Vector3 = pts[(i + 2) % n]
		var steps: int = maxi(2, int(b.angle_to(c) * _r / 5.0))
		for k: int in steps:
			out.append(b.cubic_interpolate_in_time(c, a, d, float(k) / steps, sqrt(b.distance_to(c)), -sqrt(a.distance_to(b)), sqrt(b.distance_to(c)) + sqrt(c.distance_to(d))).normalized())
	out.append(pts[0])
	return out


# --- At sea: round trips through the stone arches ---------------------------------------------------

func _sea(def: Dictionary) -> Dictionary:
	var c: Dictionary = def["course"]
	var field: Node = world.find_child("TideOutskirts", true, false)
	var lane := Lane.new()
	lane.setup(grid, so.globe.cells, _r)
	var hub: Vector3 = (so.globe.site_manager.sites[int(c.get("site", 0))]["transform"] as Transform3D).origin.normalized()
	var dock: Vector3 = grid.centers[lane.moorings(hub, 420.0, 1)[0]]
	var f := Transform3D(SphereGrid.frame(dock), dock * _r)
	var real: Array[Transform3D] = []
	for cell: int in grid.cells_within(dock, 1000.0):
		if not lane.open(cell):
			continue
		field.ensure_decided(cell)
		for e: Array in field.decided(cell):
			if int(e[0]) == Plan.K_STACK and int(e[3]) == Plan.ARCH:
				real.append(e[1])
	for t: Transform3D in real:
		var v: Vector3 = f.affine_inverse() * t.origin
		var z: Vector3 = f.basis.inverse() * t.basis.z.normalized()
		print("[race-bake] arch at %.0f, %.0f, open to %.2f, %.2f" % [v.x, v.z, z.x, z.z])
	var blocked := func(p: Vector3, room: float) -> String:
		var cell: int = grid.cell_at_exact(p)
		if not lane.open(cell):
			return "shore"
		for s: Array in field.solid_circles_near(p, 26.0):
			if p.angle_to(s[0]) * _r < float(s[1]) + room:
				return "rock"
		return ""
	if DevHooks.has("race-chart"):
		var box: PackedStringArray = DevHooks.get_s("race-chart", "-120,-300,660,700").split(",")
		for z: int in range(int(box[1]), int(box[3]), 20):
			var row: String = ""
			for x: int in range(int(box[0]), int(box[2]), 10):
				var why: String = blocked.call(_spot(f, x, z), 6.0)
				row += "." if why == "" else "#" if why == "shore" else "s"
			print("[race-bake] %5d %s" % [z, row])
	if not c.has("points"):
		return {}
	var pts := PackedVector3Array()
	var marks: Array = []   # [place, along, look]
	var points: Array = c["points"]
	for i: int in points.size():
		var p: Array = points[i]
		var d: Vector3 = _spot(f, p[0], p[1])
		var look: String = p[2] if p.size() > 2 else ""
		if look != "arch":
			pts.append(d)
			if look != "":
				marks.append([d, Vector3.ZERO, look])
			continue
		var before: Vector3 = _spot(f, points[i - 1][0], points[i - 1][1])
		var after: Array = points[(i + 1) % points.size()]
		var on: Vector3 = ((d - before).normalized() + (_spot(f, after[0], after[1]) - d).normalized()).slide(d).normalized()
		var own: bool = true
		for t: Transform3D in real:
			if t.origin.normalized().angle_to(d) * _r < 40.0:
				d = t.origin.normalized()
				on = t.basis.z.normalized() * signf(t.basis.z.dot(on))
				own = false
		for m: float in [-16.0, 0.0, 16.0]:
			pts.append((d * _r + on * m).normalized())
		marks.append([d, on, "new_arch" if own else "arch"])
		if own and blocked.call(d, 17.0) != "":
			print("[race-bake] no room for a new arch at %s: %s" % [str(p), blocked.call(d, 17.0)])
	var way := Way.new(_curve(pts), _r)
	for m: int in range(0, int(way.length_m()), 3):
		var why: String = blocked.call(way.at(m), 2.6)
		if why != "":
			var v: Vector3 = f.affine_inverse() * (way.at(m) * _r)
			print("[race-bake] at %d m (%.0f, %.0f) the way is blocked: %s" % [m, v.x, v.z, why])
	var gates: Array = []
	var from: float = 4.0
	for a: Array in marks:
		var m: float = way.nearest_m(a[0], from, from + way.length_m() * 0.6)
		var arch: bool = str(a[2]).ends_with("arch")
		gates.append(_gate(a[0], way.ahead(m) if a[1] == Vector3.ZERO else a[1], a[2], 5.4 if arch else float(c.get("buoy_half_m", 7.0)), m))
		from = m + 10.0
	return _course(way, gates, float(c.get("pads_m", 0.0)), 4.5)


# --- On land: a round through the streets or past a base's places --------------------------------------

func _land(def: Dictionary) -> Dictionary:
	var c: Dictionary = def["course"]
	var sm: SiteManager = so.globe.site_manager
	var site: int = int(c["site"])
	if site > 0:
		await so.sites.hop_to(site)
		while so.sites.hop.flying or sm.prefab(site) == null:
			await get_tree().process_frame
		await get_tree().create_timer(6.0).timeout
	var f: Transform3D = sm.sites[site]["transform"]
	var reach: TargetReach = TargetReach.for_world(world, true)
	if DevHooks.has("race-chart"):
		var far: int = int(DevHooks.get_f("race-chart", 150.0))
		for z: int in range(-far, far + 1, 6):
			var row: String = ""
			for x: int in range(-far, far + 1, 3):
				var why: String = reach.why(_spot(f, x, z))
				row += "." if why == "" else why[0]
			print("[race-bake] %5d %s" % [z, row])
	if not c.has("points"):
		return {}
	var pts := PackedVector3Array()
	for p: Array in c["points"]:
		pts.append(_spot(f, p[0], p[1]))
	if c.get("smooth", false):  # open land: one flowing line
		var lap: PackedVector3Array = pts.duplicate()
		for k: int in int(c.get("laps", 1)) - 1:
			pts.append_array(lap)
		return _gates_on_land(c, f, reach, Way.new(_curve(pts), _r))
	pts.append(pts[0])
	pts = _walk(reach, f, pts, float(c.get("clear_m", 1.6)))
	if pts.is_empty():
		return {}
	return _gates_on_land(c, f, reach, Way.new(Way.round_off(pts, 2), _r))


func _gates_on_land(c: Dictionary, f: Transform3D, reach: TargetReach, way: Way) -> Dictionary:
	var bad: int = 0
	for m: int in range(0, int(way.length_m()), 2):
		var why: String = _tight(reach, way, m, float(c.get("clear_m", 1.6)) - 0.5)
		if why != "":
			bad += 1
			var v: Vector3 = f.affine_inverse() * (way.at(m) * _r)
			print("[race-bake] at %d m (%.0f, %.0f) the way is blocked: %s" % [m, v.x, v.z, why])
	var wide: float = float(c.get("half_m", 3.0))
	var gates: Array = []
	if c.get("flags", false):  # to fetch in any order: they stand on the points themselves
		var from: float = 5.0
		for p: Array in (c["points"] as Array).slice(1):
			var at: Vector3 = _spot(f, p[0], p[1]).normalized()
			var near: float = from   # the first time the way comes by, not a later one
			while near < way.length_m() and way.at(near).angle_to(at) * _r > 9.0:
				near += 1.0
			var m: float = way.nearest_m(at, near, near + 14.0) if near < way.length_m() else way.nearest_m(at)
			gates.append(_gate(way.at(m), way.ahead(m), "flag", wide, m))
			from = m + 5.0
		return _course(way, gates, float(c.get("pads_m", 0.0)), wide * 0.5)
	var laps: int = int(c.get("laps", 1))
	var n: int = maxi(3, roundi(way.length_m() / laps / float(c["gates_m"]))) * laps
	for k: int in range(1, n):
		var m: float = way.length_m() * k / n
		for off: float in [0.0] if laps > 1 else [0.0, 2.0, -2.0, 4.0, -4.0, 6.0, -6.0, 8.0, -8.0]:  # its posts stand on free ground
			if _tight(reach, way, m + off, wide + 0.4) == "":
				m += off
				break
		gates.append(_gate(way.at(m), way.ahead(m), "flags", wide, m))
	return _course(way, gates, float(c.get("pads_m", 0.0)), wide * 0.5)


const FINE_M: float = 1.5


## On foot from point to point, on a fine square grid: with room on both sides, away from walls.
func _walk(reach: TargetReach, f: Transform3D, pts: PackedVector3Array, clear: float) -> PackedVector3Array:
	var inv: Transform3D = f.affine_inverse()
	var flat: Array[Vector2i] = []
	var box := Rect2i()
	for i: int in pts.size():
		var v: Vector3 = inv * (pts[i] * _r)
		var p := Vector2i(roundi(v.x / FINE_M), roundi(v.z / FINE_M))
		flat.append(p)
		box = Rect2i(p, Vector2i.ONE) if i == 0 else box.expand(p)
	box = box.grow(20)
	box.size += Vector2i.ONE
	var near := PackedFloat32Array()   # metres to the nearest thing in the way
	near.resize(box.size.x * box.size.y)
	near.fill(99.0)
	for z: int in box.size.y:
		for x: int in box.size.x:
			if reach.why(_spot(f, (x + box.position.x) * FINE_M, (z + box.position.y) * FINE_M)) == "":
				continue
			for dz: int in range(-3, 4):
				for dx: int in range(-3, 4):
					var q := Vector2i(x + dx, z + dz)
					if q.x >= 0 and q.y >= 0 and q.x < box.size.x and q.y < box.size.y:
						near[q.y * box.size.x + q.x] = minf(near[q.y * box.size.x + q.x], Vector2(dx, dz).length() * FINE_M)
	var star := AStarGrid2D.new()
	star.region = box
	star.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	star.update()
	for z: int in box.size.y:
		for x: int in box.size.x:
			var m: float = near[z * box.size.x + x]
			var id: Vector2i = box.position + Vector2i(x, z)
			if m < clear:
				star.set_point_solid(id)
			elif m < 4.0:
				star.set_point_weight_scale(id, 1.0 + (4.0 - m) * 0.5)
	for i: int in flat.size():  # a point in a wall moves to the nearest free place
		if star.is_point_solid(flat[i]):
			var best := Vector2i(1 << 20, 0)
			for z: int in range(-12, 13):
				for x: int in range(-12, 13):
					var q := flat[i] + Vector2i(x, z)
					if box.has_point(q) and not star.is_point_solid(q) and (q - flat[i]).length_squared() < (best - flat[i]).length_squared():
						best = q
			print("[race-bake] point %d moved from %s to %s m" % [i, Vector2(flat[i]) * FINE_M, Vector2(best) * FINE_M])
			flat[i] = best
	var cells: Array[Vector2i] = [flat[0]]
	for i: int in flat.size() - 1:
		var part: Array[Vector2i] = star.get_id_path(flat[i], flat[i + 1])
		if part.is_empty():
			print("[race-bake] no way from point %d to %d" % [i, i + 1])
			return PackedVector3Array()
		cells.append_array(part.slice(1))
	# Straight where nothing is in the way.
	var out := PackedVector3Array([_spot(f, cells[0].x * FINE_M, cells[0].y * FINE_M)])
	var i: int = 0
	while i < cells.size() - 1:
		var j: int = i + 1
		for k: int in range(i + 2, mini(i + 40, cells.size())):
			var fine: bool = true
			var n: int = int(Vector2(cells[k] - cells[i]).length() * 1.5)
			for step: int in n:
				var q := Vector2i((Vector2(cells[i]).lerp(Vector2(cells[k]), float(step) / n)).round())
				fine = fine and not star.is_point_solid(q)
			if not fine:
				break
			j = k
		var a: Vector2 = Vector2(cells[i]) * FINE_M
		var b: Vector2 = Vector2(cells[j]) * FINE_M
		var parts: int = maxi(1, int(a.distance_to(b) / 7.0))
		for step: int in parts:
			var q: Vector2 = a.lerp(b, float(step + 1) / parts)
			out.append(_spot(f, q.x, q.y))
		i = j
	return out


func _tight(reach: TargetReach, way: Way, m: float, side: float) -> String:
	var up: Vector3 = way.at(m)
	var right: Vector3 = way.ahead(m).cross(up).normalized() * side
	for o: Vector3 in [Vector3.ZERO, right, -right]:
		var why: String = reach.why((up * _r + o).normalized())
		if why != "":
			return why
	return ""


# --- Both ---------------------------------------------------------------------------------------------

func _gate(at: Vector3, on: Vector3, look: String, half: float, m: float) -> Dictionary:
	return {"at": _v(at.normalized()), "on": _v(on.slide(at.normalized()).normalized()), "look": look, "half": half, "m": snappedf(m, 0.1)}


## Boost mats lie beside the straightest line, now left, now right.
func _course(way: Way, gates: Array, pads_m: float, side_m: float) -> Dictionary:
	var pads: Array = []
	if pads_m > 0.0:
		var n: int = int(way.length_m() / pads_m)
		for k: int in n:
			var m: float = way.length_m() * (k + 0.6) / n
			for g: Dictionary in gates:
				if absf(float(g["m"]) - m) < 14.0:
					m = float(g["m"]) + 14.0
			var up: Vector3 = way.at(m)
			var side: Vector3 = way.ahead(m).cross(up).normalized() * side_m * (1.0 if k % 2 == 0 else -1.0)
			pads.append({"at": _v((up * _r + side).normalized()), "on": _v(way.ahead(m)), "m": snappedf(m, 0.1)})
	return {"way": Array(way.pts).map(_v), "gates": gates, "pads": pads, "length_m": snappedf(way.length_m(), 0.1)}


func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.0000001), snappedf(p.y, 0.0000001), snappedf(p.z, 0.0000001)]
