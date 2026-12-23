class_name MuseumModel
extends RefCounted
## The Museum's building and display furniture (systems/museum_hall.gd), made with tools/yard_build
## (machines/museum.py, docs/ART_PIPELINE.md). The hall's depth and its plinths come from
## data/museum.json, so the file holds modules: wall, floor and roof slices, a truss, one plinth, a
## slice of wall case. They are joined into two meshes, each with its Low and Far, and handed to
## YardModels under their own part names, so they range, drop to Low and light like any machine:
##   the hall   walls, floor, front, plinths, cases (hall-local: the front edge is z 0)
##   the top    roof, trusses, gables, name board, canopy, pendants: under the "Roof" node, which
##              Museum hides while Lumi is inside
## A slice has nothing that changes along the hall, so it is stretched (0.67 to 1.5) to fit any depth.

const GLB: String = "res://assets/yard/museum.glb"
const NEAR_M: float = 70.0
## The slices' lengths in the file (museum.py).
const SIDE_M: float = 2.7
const FLOOR_M: float = 2.2
const ROOF_M: float = 2.4
const CASE_M: float = 2.4
const SIDE_FROM: float = 0.4   # the side walls start behind the front piers
const EAVE_FRONT: float = 0.65  # the roof's overhang past the front edge
const EAVE_BACK: float = 0.45


## The hall under `hall` and everything overhead under `roof`. `plinths`: where each stands;
## `glass`: the ones under a show glass. Lit: the hall only stands once it is built.
static func mount(hall: Node3D, roof: Node3D, d: float, plinths: Array[Vector3], glass: Array[Vector3]) -> void:
	var key: String = "Hall %.3f %d" % [d, [plinths, glass].hash()]
	if YardModels.mesh(GLB, key) == null:
		_keep(key, hall_rows(d, plinths, glass))
	var top: String = "Top %.3f" % d
	if YardModels.mesh(GLB, top) == null:
		_keep(top, top_rows(d))
	var shell := YardModels.machine(hall, GLB, key, NEAR_M)
	shell.name = "Shell"
	var over := YardModels.machine(roof, GLB, top, NEAR_M)
	over.name = "Shell"
	YardArt.set_powered(shell, true)
	YardArt.set_powered(over, true)


static func side_bays(d: float) -> int:
	return maxi(3, roundi((d - SIDE_FROM) / SIDE_M))


## How many slices of `module` fill `length`, and the stretch that makes them fit: [n, scale].
static func fit(length: float, module: float) -> Array:
	var n: int = maxi(1, roundi(length / module))
	return [n, length / (n * module)]


static func _along(scale: float, z: float, turned: bool = false) -> Transform3D:
	var b := Basis.from_scale(Vector3(1.0, 1.0, scale))
	return Transform3D(Basis(Vector3.UP, PI) * b if turned else b, Vector3(0, 0, z))


## What the hall is made of: [part of the file, where].
static func hall_rows(d: float, plinths: Array[Vector3], glass: Array[Vector3]) -> Array:
	var rows: Array = [["Front", Transform3D.IDENTITY], ["Back", Transform3D(Basis.IDENTITY, Vector3(0, 0, -d))]]
	var bays: int = side_bays(d)
	var span: float = (d - SIDE_FROM) / bays
	for turned: bool in [false, true]:  # the right wall, then the left: the same parts turned half round
		for i: int in bays:
			rows.append(["Side", _along(span / SIDE_M, -SIDE_FROM - (i + 0.5) * span, turned)])
		for i: int in bays + 1:  # the last one stands just inside the back corner
			rows.append(["SidePost", _along(1.0, maxf(-SIDE_FROM - i * span, -d + 0.2), turned)])
		var c: Vector3 = MuseumHall.case_span(d, -1.0 if turned else 1.0)
		var f: Array = fit(c.y - c.z, CASE_M)
		var each: float = (c.y - c.z) / int(f[0])
		for i: int in f[0]:
			rows.append(["Case", _along(f[1], c.y - (i + 0.5) * each, turned)])
			if i > 0:
				rows.append(["CasePost", _along(1.0, c.y - i * each, turned)])
		rows.append(["CaseEnd", _along(1.0, c.y, turned)])
		rows.append(["CaseEnd", _along(1.0, c.z, turned)])
		rows.append(["CasePlate", _along(1.0, (c.y + c.z) * 0.5, turned)])
	var fl: Array = fit(d - MuseumHall.WALL_T, FLOOR_M)
	for i: int in fl[0]:
		rows.append(["Floor", _along(fl[1], -(i + 0.5) * (d - MuseumHall.WALL_T) / int(fl[0]))])
	for p: Vector3 in plinths:
		rows.append(["Plinth", Transform3D(Basis.IDENTITY, p)])
	for p: Vector3 in glass:
		rows.append(["PlinthGlass", Transform3D(Basis.IDENTITY, p)])
	return rows


## Everything over head height.
static func top_rows(d: float) -> Array:
	var rows: Array = [["FrontTop", Transform3D.IDENTITY], ["BackTop", Transform3D(Basis.IDENTITY, Vector3(0, 0, -d))]]
	var length: float = d + EAVE_FRONT + EAVE_BACK
	var f: Array = fit(length, ROOF_M)
	for i: int in f[0]:
		rows.append(["Roof", _along(f[1], EAVE_FRONT - (i + 0.5) * length / int(f[0]))])
	for z: float in truss_z(d):
		rows.append(["Truss", _along(1.0, z)])
	for z: float in pendant_z(d):
		rows.append(["Pendant", _along(1.0, z)])
	return rows


static func truss_z(d: float) -> Array[float]:
	var out: Array[float] = []
	var frames: int = maxi(2, roundi(d / 3.2))
	for i: int in frames:
		out.append(-(i + 0.75) * d / (frames + 0.5))
	return out


## Pendants hang down the aisle.
static func pendant_z(d: float) -> Array[float]:
	var out: Array[float] = []
	for i: int in maxi(2, roundi(d / 3.4)):
		var z: float = -MuseumHall.FIRST_ROW - i * 3.4
		if z < -d + 1.0:
			break
		out.append(z)
	return out


## Joins `rows` at each detail level and files the three meshes with the file's parts as `key`,
## `key`Low and `key`Far. A part without a mesh at a level (small things, far off) is left out.
static func _keep(key: String, rows: Array) -> void:
	var parts: Dictionary = YardModels._parts(GLB)
	for end: String in ["", "Low", "Far"]:
		var of: Array = []
		for r: Array in rows:
			if parts.has(str(r[0]) + end):
				of.append([str(r[0]) + end, r[1]])
		parts[key + end] = YardModels._join("museum %s%s" % [key, end], GLB, of)
