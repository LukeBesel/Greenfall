extends Node
## Dev: can Lumi get over the trash? (Lucas, 23 Dec 2026: "make sure you cant walk through trash. If
## you jump on it you can walk on it and stuff and get higher".) SphereJunkView adds it with
##   -- --fresh --orbit --no-intro --pile-walk[=HEAPS] [--pile-walk-hub=N] [--pile-walk-at=x,y,z;...]
##      [--pile-walk-trace] [--time-scale=8]
## It plays with the real keys (W held, Space tapped when something stops him) and prints [walk]:
##   over    every heap near him from four sides: does he get across, and how long it takes
##   shut in spots between and beside heaps: is there a way out of each
##   cross   dirty hexes from edge to edge, with the trash solid and with it switched off

const TRY_S: float = 7.0
const OUT_M: float = 3.0

var _so: SliceOrbit
var _lumi: Patch
var _f: SphereField
var _view: SphereJunkView
var _hops: int = 0


func _ready() -> void:
	_view = get_parent() as SphereJunkView
	await get_tree().create_timer(1.0).timeout
	while Loader.active:
		await get_tree().create_timer(0.5).timeout
	_so = get_tree().current_scene.get("orbit") as SliceOrbit
	_lumi = _so.w.get("patch")
	_f = _so.globe.field
	while not _lumi.can_process():
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(2.0).timeout
	var hub: int = int(DevHooks.get_f("pile-walk-hub", 0.0))
	if hub > 0:  # as if he had just landed there
		await _so.sites.hop_to(hub)
		await get_tree().create_timer(6.0).timeout
	await _landing()
	var home: Vector3 = _lumi.global_position
	var heaps: Array = []
	for p: TrashPiles.Pile in _f.all_piles:
		if p.left > 0.5 and p.reach > 0.4:
			heaps.append([_at(p).distance_to(home), p])
	heaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	heaps = heaps.slice(0, maxi(4, int(DevHooks.get_f("pile-walk", 30.0))))
	var cells: Array[int] = []
	var tried: int = 0
	var over: int = 0
	var hop_sum: int = 0
	var slow: float = 0.0
	var worst: float = 0.0
	var spots: int = 0
	var sunk: float = 0.0  # how far a heap's solid top lies under its drawn one
	var sunk_most: float = 0.0
	var shut: int = 0
	for e: Array in heaps:
		var p: TrashPiles.Pile = e[1]
		if not cells.has(p.cell):
			cells.append(p.cell)
		var mid: Vector3 = _at(p)
		var peak: float = 0.0
		for v: Vector3 in TrashPiles.hull(p):
			peak = maxf(peak, v.y)
		sunk += p.top - peak
		sunk_most = maxf(sunk_most, p.top - peak)
		var b: Basis = SphereGrid.frame(mid.normalized())
		await _stand(mid + b.x * (p.reach + 3.0), -b.x)
		await _wait(0.6)  # its cell near him, its pieces down, its body there
		for k: int in 4:
			var way: Vector3 = b.x * cos(k * PI * 0.5 + 0.4) + b.z * sin(k * PI * 0.5 + 0.4)
			var from: Vector3 = _ground(mid - way * (p.reach + 1.6))
			var to: Vector3 = _ground(mid + way * (p.reach + 1.6))
			if not _open(from, to):
				continue
			tried += 1
			if DevHooks.has("pile-walk-trace"):
				print("[trace] == cell %d reach %.1f top %.2f way %d" % [p.cell, p.reach, p.top, k])
			var r: Array = await _go(from, to, TRY_S)
			hop_sum += _hops
			if r[0]:
				over += 1
				slow += r[1]
				worst = maxf(worst, r[1])
			else:
				print("[walk] NOT OVER cell %d %s %s reach %.1f top %.2f way %d: %.1f m short after %.1f s and %d hops, %.2f m up, at %s, beside %s" % [
					p.cell, p.kind, p.size, p.reach, p.top, k, r[2], r[1], _hops, _up(), _spot(), _beside()])
		for k: int in 3:  # beside it, in the gap to whatever lies next to it
			var a: float = k * TAU / 3.0 + p.id * 0.7
			var spot: Vector3 = _ground(mid + (b.x * cos(a) + b.z * sin(a)) * (p.reach + 0.55))
			if not _open(spot, spot + spot.normalized() * 0.1):
				continue
			spots += 1
			var out: int = await _ways_out(spot)
			if out == 0:
				shut += 1
				print("[walk] SHUT IN cell %d at %s beside %s" % [p.cell, _spot(), _beside()])
	print("[walk] over: %d of %d crossings, %.1f s each, worst %.1f s, %.1f hops each" % [over, tried, slow / maxi(over, 1), worst, float(hop_sum) / maxi(tried, 1)])
	print("[walk] tops: the solid one lies %.2f m under the drawn one, at most %.2f m" % [sunk / maxi(heaps.size(), 1), sunk_most])
	print("[walk] shut in: %d of %d spots beside heaps" % [shut, spots])
	# The gaps between single big pieces: beside each of them, in the dirty hexes round him.
	var gaps: int = 0
	var held: int = 0
	for c: int in cells.slice(0, 8):
		await _stand(_f.hex_center(c), SphereGrid.frame(_f.hex_center(c).normalized()).x)
		await _wait(0.5)
		for pid: int in _f.pieces_in(c).duplicate():
			if _f.piece_alive[pid] == 0 or _f.piece_embed[pid] > 0.0 or _view._where[pid] == 0 or _view.solids.big(_view._grp[pid]).size.x <= 0.0 or gaps >= 60:
				continue
			var way: Vector3 = _flat(_f.piece_pos[pid].normalized().cross(Vector3(pid % 7 - 3, 1, pid % 5 - 2)), _f.piece_pos[pid])
			var spot: Vector3 = _ground(_f.piece_pos[pid] + way * 1.15)
			if not _open(spot, spot + spot.normalized() * 0.1):
				continue
			gaps += 1
			if await _ways_out(spot) == 0:
				held += 1
				print("[walk] HELD beside a %s in cell %d at %s: %s" % [_f.piece_model[pid], c, _spot(), _beside()])
	print("[walk] held between single big pieces: %d of %d spots" % [held, gaps])
	for at: String in DevHooks.get_s("pile-walk-at", "").split(";", false):  # places somebody got stuck
		var v: PackedStringArray = at.split(",")
		var spot := Vector3(float(v[0]), float(v[1]), float(v[2]))
		await _stand(spot, SphereGrid.frame(spot.normalized()).x)
		await _wait(3.0)
		print("[walk] at %s: %d of 8 ways out, beside %s" % [at, await _ways_out(spot, true), _beside()])
	var solid: float = 0.0
	var free: float = 0.0
	var n: int = 0
	var failed: int = 0
	for c: int in cells.slice(0, 16):
		var mid: Vector3 = _f.hex_center(c)
		var b: Basis = SphereGrid.frame(mid.normalized())
		var half: float = _f._inner_m(c) if _f.has_method("_inner_m") else 5.0
		for k: int in 3:
			var way: Vector3 = b.x * cos(k * PI / 3.0) + b.z * sin(k * PI / 3.0)
			var from: Vector3 = _ground(mid - way * half)
			var to: Vector3 = _ground(mid + way * half)
			if not _open(from, to):
				continue
			await _stand(from, way)
			await _wait(0.3)
			_solid(true)
			var r: Array = await _go(from, to, 12.0)
			_solid(false)
			var q: Array = await _go(from, to, 12.0)
			_solid(true)
			if r[0] and q[0]:
				n += 1
				solid += r[1]
				free += q[1]
			else:
				failed += 1
				print("[walk] hex %d way %d not crossed: solid %s, free %s, beside %s" % [c, k, r, q, _beside()])
	print("[walk] cross a dirty hex: %.2f s with solid trash, %.2f s without, %d crossings, %d not made" % [solid / maxi(n, 1), free / maxi(n, 1), n, failed])
	get_tree().quit()


## Where the game itself put him: every way out of it.
func _landing() -> void:
	var at: Vector3 = _lumi.global_position
	print("[walk] landing: %d of 8 ways out" % await _ways_out(at, true))


## all: tries all eight ways; else two are enough.
func _ways_out(at: Vector3, all: bool = false) -> int:
	var b: Basis = SphereGrid.frame(at.normalized())
	var out: int = 0
	for k: int in 8:
		var way: Vector3 = b.x * cos(k * TAU / 8.0) + b.z * sin(k * TAU / 8.0)
		var r: Array = await _go(at, _ground(at + way * OUT_M), 3.0)
		out += 1 if r[0] else 0
		if out >= 2 and not all:
			break
	return out


## Stands him at `from` and plays towards `to`: [got there, seconds, metres left].
func _go(from: Vector3, to: Vector3, most: float) -> Array:
	var way: Vector3 = _flat(to - from, from)
	await _stand(from, way)
	_hops = 0
	var t: float = 0.0
	var held: float = 0.0
	var mark: float = 0.0
	var mark_at: Vector3 = _lumi.global_position
	var left: float = INF
	_key("move_forward", true)
	while t < most:
		await get_tree().physics_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		var gap: Vector3 = to - _lumi.global_position
		left = _flat_v(gap, to).length()
		if left < 0.6 or _flat_v(gap, to).dot(way) < 0.0:
			break
		_so.cam.reset_frame(_flat(gap, to))  # he looks where he wants to go
		held -= dt
		if held <= 0.0 and Input.is_action_pressed("jump"):
			_key("jump", false)
		mark += dt
		if DevHooks.has("pile-walk-trace") and int(t * 10.0) != int((t - dt) * 10.0):
			var m: SphereMotor = _lumi.sphere_motor
			print("[trace] %.1f left %.2f up %.2f v %.1f %s %s hold %s slope %.0f" % [t, left, _up(), m.hv.length(), "ground" if m.grounded else "air", "on" if m.get("on_junk") else "-", held > 0.0, rad_to_deg(m.ground_normal.angle_to(_lumi.up()))])
		if mark >= 0.3:  # a person sees that he is not getting on, and hops
			if _lumi.global_position.distance_to(mark_at) < 0.45 and held < -0.1:
				_key("jump", true)
				_hops += 1
				held = 0.3
			mark = 0.0
			mark_at = _lumi.global_position
	_key("jump", false)
	_key("move_forward", false)
	return [left < 0.6 or _flat_v(to - _lumi.global_position, to).dot(way) < 0.0, t, left]


func _key(action: String, down: bool) -> void:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: InputEventKey = e.duplicate()
			k.pressed = down
			Input.parse_input_event(k)
			return


func _stand(at: Vector3, way: Vector3) -> void:
	var d: Vector3 = at.normalized()
	_lumi.place_on_sphere(_ground(d) + d * 0.3, way)
	_so.cam.reset_frame(way)
	_so.cam.snap()
	await _wait(0.25)


func _wait(s: float) -> void:
	while s > 0.0:
		await get_tree().physics_frame
		s -= get_physics_process_delta_time()


## Nothing but trash between two points (no building, prop or fence).
func _open(from: Vector3, to: Vector3) -> bool:
	if _f.hex_water[_f.grid.cell_at(from.normalized())] == 1 or _f.hex_water[_f.grid.cell_at(to.normalized())] == 1:
		return false
	var u: Vector3 = from.normalized()
	var s := SphereShape3D.new()
	s.radius = 0.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.exclude = [_lumi.get_rid()]
	for k: int in 12:
		q.transform = Transform3D(Basis.IDENTITY, from.lerp(to, k / 11.0) + u * 1.1)
		for h: Dictionary in _lumi.get_world_3d().direct_space_state.intersect_shape(q, 16):
			var c: CollisionObject3D = h["collider"] as CollisionObject3D
			if c != null and c.collision_layer & PhysLayers.MOUND == 0 and c.collision_layer & _lumi.collision_mask != 0:
				return false
	return true


func _solid(on: bool) -> void:
	var layer: int = PhysLayers.MOUND | PhysLayers.PROP if on else 0
	for cell: int in _view.piles._cells:
		for s: TrashPileView.Shown in _view.piles._cells[cell]:
			s.body.collision_layer = layer
	for b: StaticBody3D in _view.solids._bodies:
		b.collision_layer = layer


func _at(p: TrashPiles.Pile) -> Vector3:
	return _f.pile_transform(p.cell, p.shape).origin


func _ground(d: Vector3) -> Vector3:
	return _f.terrain.ground(d.normalized())


func _flat_v(v: Vector3, at: Vector3) -> Vector3:
	var u: Vector3 = at.normalized()
	return v - u * v.dot(u)


func _flat(v: Vector3, at: Vector3) -> Vector3:
	return _flat_v(v, at).normalized()


func _up() -> float:
	return _lumi.global_position.length() - _ground(_lumi.global_position).length()


func _spot() -> String:
	return str(_lumi.global_position.normalized().snappedf(0.00001))


func _beside() -> String:
	var s := SphereShape3D.new()
	s.radius = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, _lumi.global_position + _lumi.up() * 0.8)
	q.exclude = [_lumi.get_rid()]
	var out: Dictionary = {}
	for h: Dictionary in _lumi.get_world_3d().direct_space_state.intersect_shape(q, 12):
		out[str((h["collider"] as Node).get_path()).right(40)] = true
	return str(out.keys())
