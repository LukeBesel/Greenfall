extends "res://planet/planets/rime/tales/ice.gd"
## A round field of packed snow for The last tracks (tracks.gd): ice.gd's flat floor, bank, colliders and
## sweeping, with trodden snow for a surface. `yard` is its own frame: a field's plan is turned and
## perhaps mirrored so that its right way out points at the next field.

const Plan := preload("res://planet/planets/rime/tales/tracks_plan.gd")
const NEAR_HUB_M: float = 105.0
const FAR_HUB_M: float = 285.0    # tale.gd NEAR_BASE_M: further off, the card would send him back to the base
const BEAM: int = 5
static var _packed: StandardMaterial3D

var yard: Node3D
var mirror: bool = false


func lay(tale: Node3D, dir: Vector3, r_m: float) -> void:
	super(tale, dir, r_m)
	var turn: Array = (tale.state["turn"] as Dictionary).get(str(name).trim_prefix("Ice_"), [0.0, 0])
	yard = Node3D.new()
	yard.name = "Yard"
	yard.rotation.y = float(turn[0])
	mirror = int(turn[1]) != 0
	add_child(yard)
	if _packed == null:
		_packed = trodden()
	sheet.material_override = _packed.duplicate()
	(sheet.material_override as StandardMaterial3D).uv1_scale = Vector3(r_m * 2.0, 1.0, r_m * 2.0) * 0.22


## Greyer than the banks: the prints on it are pale ice.
static func trodden() -> StandardMaterial3D:
	var m: StandardMaterial3D = snow().duplicate()
	m.albedo_color = Color(0.66, 0.74, 0.85)
	m.uv1_triplanar = true
	return m


## A place of the plan in the yard, and back from the world.
func q(p: Vector2) -> Vector2:
	return Vector2(-p.x if mirror else p.x, p.y)


func from_plan(p: Vector2, y: float = 0.0) -> Vector3:
	var l: Vector2 = q(p)
	return yard.global_transform * Vector3(l.x, y, l.y)


func to_plan(p: Vector3) -> Vector2:
	var l: Vector3 = yard.global_transform.affine_inverse() * p
	return q(Vector2(l.x, l.z))


## Places for all fields, strung out from the base: each lies about where the way out of the one before
## points. specs: [[name, radius, turn of its way out in radians, to the right]]. Returns {"ice": {name:
## [x, y, z, radius]}, "turn": {name: [yaw, mirrored]}}. The same for the same ground.
static func string_out(tale: Node3D, site: int, specs: Array, taken: Dictionary) -> Dictionary:
	var hub: Vector3 = tale.hubs[site]
	var R: float = tale.terrain.R
	var f: Basis = SphereGrid.frame(hub)
	var beam: Array = []  # [cost, dirs, headings in (tangent), mirrors]
	for ring: int in 3:
		for k: int in 16:
			var a: float = TAU * (k + 0.33 * ring) / 16.0
			var out: Vector3 = f.x * cos(a) + f.z * sin(a)
			var dir: Vector3 = (hub + out * (NEAR_HUB_M + 5.0 + 28.0 * ring) / R).normalized()
			var c: float = _spot(tale, hub, dir, specs[0][1], taken, [], [])
			if c < INF:
				for side: float in [-1.0, 0.0, 1.0]:  # which way one comes to the first field
					beam.append([c + ring * 0.4, [dir], [out.rotated(hub, side * 1.1).slide(dir).normalized()], []])
	beam = _best(beam, BEAM * 4)
	for i: int in range(1, specs.size()):
		var next: Array = []
		for b: Array in beam:
			var at: Vector3 = b[1][-1]
			for m: int in 2:
				var ahead: Vector3 = (b[2][-1] as Vector3).rotated(at, -float(specs[i - 1][2]) * (-1.0 if m else 1.0))
				for off: int in [0, -1, 1, -2, 2]:
					for far: float in [16.0, 32.0]:
						var go: Vector3 = ahead.rotated(at, off * 0.33)
						var dir: Vector3 = (at + go * (float(specs[i - 1][1]) + float(specs[i][1]) + far) / R).normalized()
						var c: float = _spot(tale, hub, dir, specs[i][1], taken, b[1], specs)
						if c < INF:
							next.append([b[0] + c + absi(off) * 0.5 + far * 0.02, b[1] + [dir], b[2] + [go.slide(dir).normalized()], b[3] + [m]])
		if next.is_empty():
			break
		beam = _best(next, BEAM)
	var got: Array = beam[0] if not beam.is_empty() else [0.0, [], [], []]
	var out: Dictionary = {"ice": {}, "turn": {}}
	for i: int in specs.size():
		if i >= (got[1] as Array).size():  # no line of free ground: the rest wherever ice.gd finds some
			var all: Dictionary = taken.duplicate()
			all.merge(out["ice"])
			var lone: Vector3 = find_place(tale, site, specs[i][1], all)
			out["ice"][specs[i][0]] = [lone.x, lone.y, lone.z, specs[i][1]]
			out["turn"][specs[i][0]] = [0.0, 0]
			continue
		var dir: Vector3 = got[1][i]
		var ahead: Vector3 = got[2][i]
		var m: int = got[3][i] if i < (got[3] as Array).size() else 0
		if i + 1 < (got[1] as Array).size():  # half of what the way in and the way out do not agree on
			var want: Vector3 = ahead.rotated(dir, -float(specs[i][2]) * (-1.0 if m else 1.0))
			var there: Vector3 = ((got[1][i + 1] as Vector3) - dir).slide(dir).normalized()
			ahead = ahead.rotated(dir, want.signed_angle_to(there, dir) * 0.5)
		var fr: Basis = SphereGrid.frame(dir)
		out["ice"][specs[i][0]] = [dir.x, dir.y, dir.z, specs[i][1]]
		out["turn"][specs[i][0]] = [atan2(-ahead.dot(fr.x), -ahead.dot(fr.z)), m]  # the yard's far side (-z) lies ahead
	return out


static func _best(list: Array, n: int) -> Array:
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return list.slice(0, n)


static func _spot(tale: Node3D, hub: Vector3, dir: Vector3, r: float, taken: Dictionary, mine: Array, specs: Array) -> float:
	var R: float = tale.terrain.R
	var m: float = hub.angle_to(dir) * R
	if m < NEAR_HUB_M - 1.0 or m > FAR_HUB_M:
		return INF
	for i: int in mine.size():
		if (mine[i] as Vector3).angle_to(dir) * R < r + float(specs[i][1]) + APART_M:
			return INF
	return _cost(tale, dir, r, taken)
