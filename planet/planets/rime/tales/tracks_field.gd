extends "res://planet/planets/rime/tales/ice.gd"
## A round field of packed snow for The last tracks (tracks.gd): ice.gd's flat floor, bank, colliders and
## sweeping, with trodden snow for a surface. `yard` is its own frame: a field's plan is turned and
## perhaps mirrored so that its right way out points at the next field.

const Ground := preload("res://planet/planets/rime/tales/ice.gd")
const Plan := preload("res://planet/planets/rime/tales/tracks_plan.gd")
const Props := preload("res://planet/planets/rime/tales/tracks_props.gd")
const NEAR_HUB_M: float = 105.0
const FAR_HUB_M: float = 285.0    # tale.gd NEAR_BASE_M: further off, the card would send him back to the base
const BEAM: int = 10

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
	sheet.material_override = Props.snow()  # greyer than the bank: the prints on it are pale ice


## A place of the plan in the yard, and back from the world.
func q(p: Vector2) -> Vector2:
	return Vector2(-p.x if mirror else p.x, p.y)


func from_plan(p: Vector2, y: float = 0.0) -> Vector3:
	var l: Vector2 = q(p)
	return yard.global_transform * Vector3(l.x, y, l.y)


func to_plan(p: Vector3) -> Vector2:
	var l: Vector3 = yard.global_transform.affine_inverse() * p
	return q(Vector2(l.x, l.z))


## Looks for places for all fields, strung out from the base: each lies about where the way out of the one
## before points. A little a call (step()), because each place asks the ground at thirty points. The same
## for the same ground. specs: [[name, radius, turn of its way out in radians, to the right]].
class Search:
	var _tale: Node3D
	var _site: int
	var _specs: Array
	var _taken: Dictionary
	var _hub: Vector3
	var _beam: Array = []   # [cost, places, headings one comes in with, mirrored or not]
	var _next: Array = []
	var _i: int = 0         # the field that is being placed
	var _k: int = 0

	func _init(tale: Node3D, site: int, specs: Array, taken: Dictionary) -> void:
		_tale = tale
		_site = site
		_specs = specs
		_taken = taken
		_hub = tale.hubs[site]

	## True when every field has its place: result().
	func step() -> bool:
		if _i >= _specs.size():
			return true
		if _i == 0:
			_first(_k)
			_k += 1
			if _k < 16:
				return false
		else:
			if _k < _beam.size():
				_go_on(_beam[_k])
				_k += 1
				return false
			if _next.is_empty():  # no way on: the rest lie wherever there is room (result())
				_i = _specs.size()
				return true
		_next.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_beam = _next.slice(0, BEAM * (4 if _i == 0 else 1))
		_next = []
		_k = 0
		_i += 1
		return _i >= _specs.size()

	func _first(k: int) -> void:
		var f: Basis = SphereGrid.frame(_hub)
		for ring: int in 3:
			var a: float = TAU * (k + 0.33 * ring) / 16.0
			var out: Vector3 = f.x * cos(a) + f.z * sin(a)
			var dir: Vector3 = (_hub + out * (NEAR_HUB_M + 5.0 + 28.0 * ring) / float(_tale.terrain.R)).normalized()
			var c: float = _spot(dir, [])
			if c < INF:
				for side: float in [-1.0, 0.0, 1.0]:  # which way one comes to the first field
					_next.append([c + ring * 0.4, [dir], [out.rotated(_hub, side * 1.1).slide(dir).normalized()], []])

	func _go_on(b: Array) -> void:
		var at: Vector3 = b[1][-1]
		for m: int in 2:
			var ahead: Vector3 = _out(b[2][-1], at, _i - 1, m)
			for off: int in [0, -1, 1, -2, 2, -3, 3]:
				var go: Vector3 = ahead.rotated(at, off * 0.33)
				for far: float in [14.0, 26.0, 42.0]:
					var dir: Vector3 = (at + go * (float(_specs[_i - 1][1]) + float(_specs[_i][1]) + far) / float(_tale.terrain.R)).normalized()
					var c: float = _spot(dir, b[1])
					if c < INF:
						_next.append([b[0] + c + absi(off) * 0.5 + far * 0.02, b[1] + [dir], b[2] + [go.slide(dir).normalized()], b[3] + [m]])

	## Where the way out of field i points when one comes in with this heading.
	func _out(heading: Vector3, at: Vector3, i: int, mirrored: int) -> Vector3:
		return heading.rotated(at, -float(_specs[i][2]) * (-1.0 if mirrored else 1.0))

	func _spot(dir: Vector3, mine: Array) -> float:
		var R: float = _tale.terrain.R
		var r: float = _specs[_i][1]
		var m: float = _hub.angle_to(dir) * R
		if m < NEAR_HUB_M - 1.0 or m > FAR_HUB_M:
			return INF
		for i: int in mine.size():
			if (mine[i] as Vector3).angle_to(dir) * R < r + float(_specs[i][1]) + Ground.APART_M:
				return INF
		return Ground._cost(_tale, dir, r, _taken)

	## {"ice": {name: [x, y, z, radius]}, "turn": {name: [yaw, mirrored]}}
	func result() -> Dictionary:
		var got: Array = _beam[0] if not _beam.is_empty() else [0.0, [], [], []]
		var out: Dictionary = {"ice": {}, "turn": {}}
		for i: int in _specs.size():
			var id: String = _specs[i][0]
			if i >= (got[1] as Array).size():
				var all: Dictionary = _taken.duplicate()
				all.merge(out["ice"])
				var lone: Vector3 = Ground.find_place(_tale, _site, _specs[i][1], all)
				out["ice"][id] = [lone.x, lone.y, lone.z, _specs[i][1]]
				out["turn"][id] = [0.0, 0]
				continue
			var dir: Vector3 = got[1][i]
			var ahead: Vector3 = got[2][i]
			var m: int = got[3][i] if i < (got[3] as Array).size() else 0
			if i + 1 < (got[1] as Array).size():  # half of what the way in and the way out do not agree on
				var there: Vector3 = ((got[1][i + 1] as Vector3) - dir).slide(dir).normalized()
				ahead = ahead.rotated(dir, _out(ahead, dir, i, m).signed_angle_to(there, dir) * 0.5)
			var fr: Basis = SphereGrid.frame(dir)
			out["ice"][id] = [dir.x, dir.y, dir.z, _specs[i][1]]
			out["turn"][id] = [atan2(-ahead.dot(fr.x), -ahead.dot(fr.z)), m]  # the yard's far side (-z) lies ahead
		return out


## The way from one field to the next is free of trash.
static func clear_way(tale: Node3D, key: String, from: Vector3, to: Vector3) -> void:
	const WIDE: float = 6.0
	var n: int = ceili(from.distance_to(to) / WIDE)
	for i: int in range(1, n):
		var dir: Vector3 = from.lerp(to, float(i) / n).normalized()
		sweep_disc(tale, "%s/%d" % [key, i], Transform3D(SphereGrid.frame(dir), tale.terrain.ground(dir)), WIDE)
