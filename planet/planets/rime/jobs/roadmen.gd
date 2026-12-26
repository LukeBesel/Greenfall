extends "res://planet/planets/rime/jobs/rime_job.gd"
## Ice Road Halt: the poles along the old ice road have fallen and drivers got lost. At four stands along
## it Lumi rolls snowballs: he walks into one, it rolls ahead of him and grows on fresh snow. In the ring of
## stones E lifts it up, big ones below, then he brings what lies by the stand, the lamp last, and it shines.
## Snow markers, "road men" to the drivers: a stack, a number, a lamp; no face, no figure.
## Kept in state()["st"][stand]: "up" the radii that are up, "on" how many finds are on, "b" loose balls.
## The rolling itself: roadmen_snow.gd. The looks: roadmen_props.gd. Dev: --roadmen-keys rolls and builds
## the first marker with real key presses (roadmen_keys.gd).

const Snow := preload("res://planet/planets/rime/jobs/roadmen_snow.gd")
const Props := preload("res://planet/planets/rime/jobs/roadmen_props.gd")
const ROAD_Z: float = 6.6  # the road's middle from a stand's ring
const ROAD_W: float = 4.6
const HERE_M: float = 17.0
const CLEAR_M: float = 12.2  # no loose trash this near the ring
const NEAR_M: float = 60.0
const POLL_S: float = 0.25
const FLY_S: float = 0.75


class Stand extends RefCounted:
	var k: int
	var of: Dictionary
	var root: Node3D
	var back: Transform3D  # world to stand
	var snow: Snow
	var balls: Array[Snow.Ball] = []
	var looks: Array[MeshInstance3D] = []
	var bodies: Array[AnimatableBody3D] = []
	var yard: Node3D
	var marker: Node3D
	var finds: Array[Node3D] = []
	var picture: ImageTexture
	var solid_due: bool = false
	var untidy: Array[int] = []  # hexes whose loose trash still lies on the cleared place
	var wait: float = 0.0


var _stands: Array[Stand] = []
var _here: Stand  # the one Lumi is at
var _carried: Node3D
var _carries: int = -1  # which find of _here
var _poll: float = 0.0
var _busy: bool = false
var _light: OmniLight3D
var _told: Dictionary = {}
var _step_m: float = 0.0
var _enough: float = 0.0


# --- Where they stand ---------------------------------------------------------------------------------

## Two stands out along the road on each side of the base, each with room to roll in.
func plan() -> Array:
	var home: RimeHubSite = base()
	var out: Array = []
	for want: Array in step["places"]:
		var ideal: Vector3 = ground(base().to_global(Vector3(want[0], 0.0, want[1])))
		var best: Array = [ideal.x, ideal.y, ideal.z, 0] if on_stage() else await _open_place(ideal, out)
		if not _same_base(home):
			return []
		if best.is_empty():
			best = await find_pitch(9.0, 48.0, 130.0, out.map(func(s: Array) -> Array: return [s[0], s[1], s[2], s[3], 12.0]))
			if not _same_base(home):
				return []
		if best.is_empty():
			best = [ideal.x, ideal.y, ideal.z, 0]
		out.append(best)
	return out


func _open_place(ideal: Vector3, taken: Array) -> Array:
	var field: SphereField = world.get("field") as SphereField
	var reach: TargetReach = TargetReach.for_field(field)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# Where three hexes meet: each keeps ground of its own outside the cleared place for its trash.
	var free: Dictionary = {}
	for c: int in jobs.call("_candidates_all", 46.0, 140.0) as Array:
		free[c] = true
	var found: Array = []  # [cost, cell, corner]
	for c: int in free:
		if field.hex_center(c).distance_to(ideal) > 45.0:
			continue
		var round_: PackedInt32Array = field.grid.neighbors(c)
		for n: int in round_:
			for m: int in field.grid.neighbors(n):
				if n < c or m < n or not m in round_ or not free.has(n) or not free.has(m):
					continue
				var at: Vector3 = field.terrain.ground((field.hex_center(c) + field.hex_center(n) + field.hex_center(m)).normalized())
				if at.distance_to(base().global_position) < 57.0 or taken.any(func(s: Array) -> bool: return Vector3(s[0], s[1], s[2]).distance_to(at) < 25.0):
					continue
				found.append([at.distance_to(ideal) * 0.12, c, at])
	var best: Array = []
	var least: float = INF
	for pair: Array in found:
		var cost: float = pair[0]
		if cost >= least:
			continue
		var at: Vector3 = pair[2]
		var f: Basis = stand(at, at + base().global_basis.z * 10.0).basis
		var low: float = INF
		var high: float = -INF
		for k: int in 25:
			var a: float = TAU * k / 12.0
			var out_m: float = 0.0 if k == 24 else (6.0 if k < 12 else 11.5)
			var g: Vector3 = field.terrain.ground((at + (f.x * cos(a) + f.z * sin(a)) * out_m).normalized())
			var up: Vector3 = g.normalized()
			low = minf(low, (g - at).dot(f.y))
			high = maxf(high, (g - at).dot(f.y))
			if field.is_water(field.grid.cell_at(up)) or not space.intersect_ray(PhysicsRayQueryParameters3D.create(g + up * 14.0, g + up * 0.5, PhysLayers.WORLD)).is_empty():
				cost = INF
				break
		cost += maxf(high - low - 0.6, 0.0) * 3.0
		if cost < least and reach.reach(at) == "":
			least = cost
			best = [at.x, at.y, at.z, int(pair[1])]
		if not await _base_frame():
			return []
	return best


func lay_out() -> void:
	set_physics_process(false)
	process_physics_priority = 5  # after Lumi has moved
	var home: RimeHubSite = base()
	var many: Array = step["stands"]
	for k: int in mini(many.size(), spots().size()):
		var s := Stand.new()
		s.k = k
		s.of = many[k]
		s.root = Node3D.new()
		s.root.name = "Stand%d" % k
		add_child(s.root)
		var at: Vector3 = spot_at(k)
		s.root.global_transform = stand(at, at + base().global_basis.z * 10.0)
		s.back = s.root.global_transform.affine_inverse()
		s.untidy.append(-1)
		make_room(at, 13.0)
		await _read_ground(s)
		if not _same_base(home):
			return
		_build(s)
		_stands.append(s)
		if not await _base_frame():
			return
	await _road()
	if not _same_base(home):
		return
	_light = OmniLight3D.new()
	_light.light_color = KitMat.GLOW["warm"]
	_light.omni_range = 9.0
	_light.light_energy = 1.3
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	set_physics_process(true)


## The ground's heights under the whole place, from what Lumi really stands on.
func _read_ground(s: Stand) -> void:
	s.snow = Snow.new()
	s.snow.grow = float(step["grow"])
	var up: Vector3 = s.root.global_basis.y
	for j: int in Snow.N:
		for i: int in Snow.N:
			var flat: Vector2 = (Vector2(i, j) / (Snow.N - 1) * 2.0 - Vector2.ONE) * Snow.HALF_M
			var g: Vector3 = _land(s.root.to_global(Vector3(flat.x, 0, flat.y)), up)
			s.snow.heights[j * Snow.N + i] = (s.back * g).y
		if j % 6 == 5:
			if not await _base_frame():
				return


func _land(at: Vector3, up: Vector3) -> Vector3:
	var g: Vector3 = ground(at)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + up * 2.5, g - up * 2.5, PhysLayers.WORLD))
	return hit["position"] if not hit.is_empty() else g


## The lamp is kept as hung at once, the marker counts when it has flown to its place. Who quit in between
## finds it hanging: it counts.
func _settle(s: Stand) -> void:
	if not done(s.k) and int(_kept(s)["on"]) >= 2:
		_kept(s)["b"] = []
		finish(s.k)


func _build(s: Stand) -> void:
	var kept: Dictionary = _kept(s)
	_settle(s)
	var over: bool = done(s.k)
	if over and _left(s) > 0:  # a base that was awake before it had this job
		for need: Array in _needs(s).slice((kept["up"] as Array).size()):
			(kept["up"] as Array).append(float(need[0]) * 1.05)
		kept["on"] = 2
	_dress(s)
	s.solid_due = true
	var skin := MeshInstance3D.new()
	skin.mesh = Props.skin(s.snow)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/rime/jobs/roadmen_track.gdshader")
	s.picture = ImageTexture.create_from_image(_image(s))
	mat.set_shader_parameter("cleared", s.picture)
	skin.material_override = mat
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.root.add_child(skin)
	if over:
		return
	for b: Variant in kept["b"]:
		_add_ball(s, Vector2(b[0], b[1]), float(b[2]))
	var heap := Node3D.new()
	s.root.add_child(heap)
	heap.position = _on(s, Props.HEAP)
	usable(heap, 2.7, _heap_words.bind(s), _start_ball.bind(s), _can_start.bind(s))
	var ring := Node3D.new()
	s.root.add_child(ring)
	ring.position = _on(s, Vector2.ZERO)
	usable(ring, 4.4, _ring_words.bind(s), _use_ring.bind(s), _can_ring.bind(s))
	for f: int in 2:
		var kind: String = s.of["finds"][f]
		var spot := Node3D.new()
		s.root.add_child(spot)
		spot.position = _on(s, Props.FINDS[f])
		s.finds.append(spot)
		Props.drift(f + s.k, spot)
		var thing := Node3D.new()
		thing.name = "Thing"
		thing.transform = Props.lying(kind)
		spot.add_child(thing)
		Props.find(kind, thing)
		thing.visible = f >= int(kept["on"])
		usable(spot, 2.3, _word(kind, "prompt"), _take.bind(s, f), _can_take.bind(s, f))


func _image(s: Stand) -> Image:
	return Image.create_from_data(Snow.CELLS, Snow.CELLS, false, Image.FORMAT_R8, s.snow.cleared)


func _on(s: Stand, at: Vector2) -> Vector3:
	return Vector3(at.x, s.snow.height(at), at.y)


## The old road from the base's own out past the stands: a worn band with two ruts.
func _road() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/rime/jobs/roadmen_track.gdshader")
	mat.set_shader_parameter("road", 1.0)
	mat.set_shader_parameter("strength", 0.8)
	for side: float in [1.0, -1.0]:
		var pts: Array[Vector3] = [base().to_global(Vector3(side * 27.0, 0, -23.5)), base().to_global(Vector3(side * 35.0, 0, -23.7))]
		var mine: Array[Stand] = []
		for s: Stand in _stands:
			if base().to_local(s.root.global_position).x * side > 0.0:
				mine.append(s)
		mine.sort_custom(func(a: Stand, b: Stand) -> bool: return a.root.global_position.distance_to(pts[0]) < b.root.global_position.distance_to(pts[0]))
		for s: Stand in mine:
			for x: float in [-7.0, 7.0]:
				pts.append(s.root.to_global(Vector3(x * side, 0, ROAD_Z)))
		if mine.is_empty():
			continue
		pts.append(pts[-1] + (pts[-1] - pts[-2]) * 1.4)
		var rows: Array = []
		for k: int in pts.size() - 1:
			var a: Vector3 = pts[maxi(k - 1, 0)]
			var b: Vector3 = pts[k]
			var c: Vector3 = pts[k + 1]
			var d: Vector3 = pts[mini(k + 2, pts.size() - 1)]
			var n: int = maxi(int(b.distance_to(c) / 1.6), 2)
			for q: int in n:
				var at: Vector3 = b.cubic_interpolate(c, a, d, float(q) / n)
				var on: Vector3 = b.cubic_interpolate(c, a, d, (q + 0.5) / n)
				var up: Vector3 = at.normalized()
				var across: Vector3 = (on - at).cross(up).normalized()
				var row := PackedVector3Array()
				for i: int in 5:
					row.append(_land(at + across * (i / 4.0 - 0.5) * ROAD_W, up) + up * 0.02)
				rows.append(row)
				if rows.size() % 4 == 0:
					make_room(row[2], 2.8)
			if not await _base_frame():
				return
		var mi := MeshInstance3D.new()
		mi.name = "Road"
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Its own middle, so that the numbers stay small on a planet this size.
		var mid: Vector3 = (rows[rows.size() / 2] as PackedVector3Array)[2]
		var frame := Transform3D(SphereGrid.frame(mid.normalized()), mid)
		var to: Transform3D = frame.affine_inverse()
		for k: int in rows.size():
			rows[k] = to * (rows[k] as PackedVector3Array)
		mi.mesh = Props.band(rows)
		add_child(mi)
		mi.global_transform = frame


# --- What is up, what is missing ----------------------------------------------------------------------

func _kept(s: Stand) -> Dictionary:
	var all: Dictionary = state()
	if not all.get("st") is Dictionary:
		all["st"] = {}
	var st: Dictionary = all["st"]
	if not st.get(str(s.k)) is Dictionary:
		st[str(s.k)] = {"up": [], "on": 0, "b": []}
	return st[str(s.k)]


## [radius, column, level] for each ball in the order they go up.
func _needs(s: Stand) -> Array:
	var out: Array = []
	var cols: Array = s.of["cols"]
	var up: Array = []
	while true:
		var at: Array = Snow.next_place(cols, up)
		if at.is_empty():
			return out
		out.append([float(cols[at[0]][at[1]]), int(at[0]), int(at[1])])
		up.append(0.5)
	return out


func _left(s: Stand) -> int:
	return _needs(s).size() - (_kept(s)["up"] as Array).size()


## The next ball's place: {"need", "ring": Vector2, "foot": radius of what stands there}, {} when all are up.
func _next(s: Stand) -> Dictionary:
	var up: Array = _kept(s)["up"]
	var needs: Array = _needs(s)
	if up.size() >= needs.size():
		return {}
	var n: Array = needs[up.size()]
	var by: Array = Snow.columns(s.of["cols"], up)[n[1]]
	return {"need": n[0], "ring": Props.rings_of(s.of)[n[1]], "foot": 0.0 if by.is_empty() else float(by[0]), "level": n[2]}


## The ball that can be lifted now, or null.
func _ready_ball(s: Stand) -> Snow.Ball:
	var n: Dictionary = _next(s)
	if n.is_empty():
		return null
	var best: Snow.Ball = null
	for b: Snow.Ball in s.balls:
		if b.r >= float(n["need"]) - 0.004 and Snow.in_ring(b, n["ring"], n["foot"]):
			if best == null or b.r < best.r:  # the smallest that will do, so a big one waits for a place below
				best = b
	return best


func _word(id: String, key: String = "text") -> String:
	return str(step["words"][id][key])


# --- E ------------------------------------------------------------------------------------------------

func _open(s: Stand) -> bool:
	return due() and not _busy and not done(s.k)


func _heap_words(s: Stand) -> String:
	return tr(_word("start" if s.balls.size() < _left(s) else "again", "prompt"))


func _can_start(s: Stand) -> bool:
	return _open(s) and _left(s) > 0 and _carries < 0 and (s.balls.size() < _left(s) or _lost_ball(s) >= 0)


## With as many balls as places a new one takes the place of the smallest that lies far from the ring.
func _lost_ball(s: Stand) -> int:
	var best: int = -1
	for k: int in s.balls.size():
		if s.balls[k].p.length() > 6.0 and (best < 0 or s.balls[k].r < s.balls[best].r):
			best = k
	return best


func _start_ball(s: Stand) -> void:
	if not _can_start(s):
		return
	if s.balls.size() >= _left(s):
		var old: int = _lost_ball(s)
		_puff(s, _on(s, s.balls[old].p), 1.0)
		_drop_ball(s, old)
	var r: float = float(step["start_r"])
	var me := _flat(s)
	var best := Props.HEAP + Vector2(0, 1.6)
	var room: float = -INF
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var at: Vector2 = Props.HEAP + Vector2(cos(a), sin(a)) * (Props.HEAP_R + r + 0.25)
		if at.length() > Snow.PLAY_M - 1.0:
			continue
		var free: float = minf(at.distance_to(me), 1.5) - at.length() * 0.05  # on the open side
		for b: Snow.Ball in s.balls:
			free = minf(free, at.distance_to(b.p) - b.r)
		if free > room:
			room = free
			best = at
	_add_ball(s, best, r)
	var fresh: Snow.Ball = s.balls[-1]  # it rolls a step away from the heap
	fresh.v = (best - Props.HEAP).normalized() * 2.4
	fresh.left_s = 0.0
	sound("ri_roadmen_pat", "thud", 1.5, -10.0)
	_puff(s, _on(s, best), 0.7)
	_keep(s)
	if not _told.has("roll"):
		_told["roll"] = true
		EventBus.toast.emit(tr(_word("roll", "hint")), "hint")


func _can_ring(s: Stand) -> bool:
	if not _open(s):
		return false
	return _carries >= 0 if _left(s) == 0 or _carries >= 0 else _ready_ball(s) != null


func _ring_words(s: Stand) -> String:
	if _carries >= 0:
		return tr(_word(s.of["finds"][_carries], "title"))
	return tr(_word("lift", "prompt"))


func _use_ring(s: Stand) -> void:
	if not _can_ring(s):
		return
	if _carries >= 0:
		_put_on(s)
	else:
		_lift(s, _ready_ball(s))


## Up it goes: an easy arc onto the ones below, and the snow it has too much is patted off.
func _lift(s: Stand, b: Snow.Ball) -> void:
	var kept: Dictionary = _kept(s)
	(kept["up"] as Array).append(snappedf(Snow.trimmed(b.r, float(_next(s)["need"])), 0.001))
	var from := Transform3D(b.turn.scaled(Vector3.ONE * b.r), _on(s, b.p) + Vector3(0, b.r * 0.94, 0))
	_drop_ball(s, s.balls.find(b))
	_keep(s)
	_dress(s)
	var up: Array = kept["up"]
	var node: Node3D = s.marker.get_child(up.size() - 1)
	var to: Transform3D = node.transform
	_busy = true
	sound("ri_roadmen_lift", "whoosh", 0.8, -9.0)
	await _fly(node, from, to, 0.5 + to.origin.y * 0.25)
	_busy = false
	sound("ri_roadmen_set", "thud", 0.8 + 0.12 * up.size(), -5.0)
	_puff(s, to.origin - Vector3(0, up[-1] * 0.7, 0), 1.0)


func _fly(node: Node3D, from: Transform3D, to: Transform3D, over: float) -> void:
	node.transform = from
	var tween: Tween = node.create_tween()
	var a: Basis = from.basis.orthonormalized()
	var b: Basis = to.basis.orthonormalized()
	var ra: Vector3 = from.basis.get_scale()
	var rb: Vector3 = to.basis.get_scale()
	tween.tween_method(func(t: float) -> void:
		var at: Vector3 = from.origin.lerp(to.origin, smoothstep(0.15, 1.0, t))
		at.y = lerpf(from.origin.y, to.origin.y, smoothstep(0.0, 0.75, t)) + sin(t * PI) * over
		node.transform = Transform3D(Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), t)).scaled_local(ra.lerp(rb, t)), at)
		, 0.0, 1.0, FLY_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


func _can_take(s: Stand, f: int) -> bool:
	return _open(s) and _carries < 0 and _left(s) == 0 and f == int(_kept(s)["on"])


func _take(s: Stand, f: int) -> void:
	if not _can_take(s, f):
		return
	_here = s
	_carries = f
	(s.finds[f].get_node("Thing") as Node3D).visible = false
	_carried = Node3D.new()
	lumi().add_child(_carried)
	var kind: String = s.of["finds"][f]
	_carried.position = Vector3(0, 1.75, 0.1)
	if kind == "beam":
		_carried.scale = Vector3.ONE * 0.8
	Props.find(kind, _carried)
	sound("ri_roadmen_take", "pop", 0.8, -7.0)
	_puff(s, s.finds[f].position, 0.6)


## Lumi went away with it: it lies by its stand again.
func _put_back() -> void:
	if _carries < 0:
		return
	if _here != null:
		(_here.finds[_carries].get_node("Thing") as Node3D).visible = true
	_carries = -1
	if is_instance_valid(_carried):
		_carried.queue_free()
	_carried = null


func _put_on(s: Stand) -> void:
	var f: int = _carries
	var kept: Dictionary = _kept(s)
	var from: Transform3D = s.back * _carried.global_transform
	_carries = -1
	_carried.queue_free()
	_carried = null
	kept["on"] = f + 1
	_dress(s)
	var node: Node3D = s.marker.get_node("On%d" % f)
	var to: Transform3D = node.transform
	var stays: Node3D = s.marker.get_node_or_null("Stays")
	var glow: Node3D = s.marker.get_node_or_null("Glow")
	for n: Node3D in [stays, glow]:
		if n != null:
			n.visible = false
	_busy = true
	sound("ri_roadmen_lift", "whoosh", 1.1, -11.0)
	await _fly(node, from, to, 0.7)
	_busy = false
	sound("ri_roadmen_hang", "clunk", 1.1, -7.0)
	if stays != null:
		stays.visible = true
		node.visible = false
	if f < 1:
		return
	# The lamp: it warms up slowly, and the marker counts.
	glow.visible = true
	glow.scale = Vector3.ONE * 0.05
	glow.create_tween().tween_property(glow, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	sound("ri_roadmen_lamp", "ding", 0.75 + 0.06 * done_count(), -5.0)
	var before: int = done_count()
	finish(s.k)
	_rest(s)
	if not all_done():
		EventBus.toast.emit(tr(str(step["lines"][mini(before, (step["lines"] as Array).size() - 1)])), "story")


## The work here is over: the heap and the laid-out stones go.
func _rest(s: Stand) -> void:
	_kept(s)["b"] = []
	_dress(s)


# --- Looks --------------------------------------------------------------------------------------------

func _dress(s: Stand) -> void:
	var over: bool = done(s.k)
	if s.yard == null or bool(s.yard.get_meta("over")) != over:
		if s.yard != null:
			s.yard.queue_free()
		s.yard = Node3D.new()
		s.yard.set_meta("over", over)
		s.root.add_child(s.yard)
		Props.yard(s.of, s.k, s.snow, over, s.yard)
		var pole: Vector2 = Props.pole_foot(s.of)
		TideProps.solid_cyl(s.yard, _on(s, pole), Basis(), Vector3.ZERO, Vector3(0, 2.4, 0), 0.12)
		if not over:
			TideProps.solid_cyl(s.yard, _on(s, Props.HEAP), Basis(), Vector3(0, -0.4, 0), Vector3(0, 0.9, 0), Props.HEAP_R - 0.15)
	var kept: Dictionary = _kept(s)
	var up: Array = kept["up"]
	if s.marker != null:
		s.marker.queue_free()
	s.marker = Node3D.new()
	s.root.add_child(s.marker)
	var seats: Array[Transform3D] = Props.seats(s.of, up, s.snow)
	for k: int in up.size():
		var ball: MeshInstance3D = Props.ball(k + s.k)
		s.marker.add_child(ball)
		ball.transform = seats[k]
		if int(_needs(s)[k][2]) > 0:
			Props.slate(k + s.k, ball)
	for f: int in int(kept["on"]):
		var kind: String = s.of["finds"][f]
		var on := Node3D.new()
		on.name = "On%d" % f
		s.marker.add_child(on)
		on.transform = Props.worn(kind, s.of, up, s.snow)
		var hung: bool = kind == "lamp" and "beam" in s.of["finds"]
		Props.find(kind, on, kind == "lamp", hung)
		if kind == "cable":
			on.visible = false
			var stays := Node3D.new()
			stays.name = "Stays"
			s.marker.add_child(stays)
			Props.stays(s.of, up, s.snow, stays)
		if kind == "lamp":
			var glow: MeshInstance3D = Props.glow()
			glow.name = "Glow"
			s.marker.add_child(glow)
			glow.position = on.position + Vector3(0, -Props.LAMP_H + 0.17 if hung else 0.3, 0)
	s.snow.solids.clear()
	if not over:
		s.snow.solids.append(Vector3(Props.HEAP.x, Props.HEAP.y, Props.HEAP_R))
	var pole2: Vector2 = Props.pole_foot(s.of)
	s.snow.solids.append(Vector3(pole2.x, pole2.y, 0.1))
	var rings: Array[Vector2] = Props.rings_of(s.of)
	var by: Array = Snow.columns(s.of["cols"], up)
	for c: int in by.size():
		if not (by[c] as Array).is_empty():
			s.snow.solids.append(Vector3(rings[c].x, rings[c].y, float(by[c][0])))
	s.solid_due = true


## The stacks become solid once Lumi is not in their place.
func _make_solid(s: Stand) -> void:
	var by: Array = Snow.columns(s.of["cols"], _kept(s)["up"])
	var rings: Array[Vector2] = Props.rings_of(s.of)
	var me: Vector2 = _flat(s)
	for c: int in by.size():
		if not (by[c] as Array).is_empty() and me.distance_to(rings[c]) < float(by[c][0]) + 0.6:
			return
	s.solid_due = false
	for c: int in by.size():
		if not (by[c] as Array).is_empty():
			TideProps.solid_cyl(s.marker, _on(s, rings[c]), Basis(), Vector3(0, -0.2, 0), Vector3(0, maxf(Snow.top_of(by[c]), 1.0), 0), float(by[c][0]) * 0.92)


func _add_ball(s: Stand, at: Vector2, r: float) -> void:
	var b := Snow.Ball.new()
	b.p = at
	b.r = r
	b.turn = Basis(Vector3(0.6, 0.5, 0.62).normalized(), at.x * 3.0)
	s.balls.append(b)
	var look: MeshInstance3D = Props.ball(s.balls.size() + s.k)
	s.root.add_child(look)
	s.looks.append(look)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = r
	cs.shape = sphere
	body.add_child(cs)
	s.root.add_child(body)
	s.bodies.append(body)
	_show_ball(s, s.balls.size() - 1)


func _drop_ball(s: Stand, k: int) -> void:
	s.looks[k].queue_free()
	s.bodies[k].queue_free()
	s.looks.remove_at(k)
	s.bodies.remove_at(k)
	s.balls.remove_at(k)


func _show_ball(s: Stand, k: int) -> void:
	var b: Snow.Ball = s.balls[k]
	var at := Vector3(b.p.x, s.snow.height(b.p) + b.r * 0.92, b.p.y)
	s.looks[k].transform = Transform3D(b.turn.scaled(Vector3.ONE * b.r), at)
	s.bodies[k].position = at
	var sphere: SphereShape3D = (s.bodies[k].get_child(0) as CollisionShape3D).shape
	if absf(sphere.radius - b.r) > 0.015:
		sphere.radius = b.r


func _puff(s: Stand, at: Vector3, much: float) -> void:
	Vfx.burst("dust", s.root.to_global(at + Vector3(0, 0.15, 0)), Color(0.9, 0.94, 1.0, 0.6), much)


func _keep(s: Stand) -> void:
	var out: Array = []
	for b: Snow.Ball in s.balls:
		out.append([snappedf(b.p.x, 0.01), snappedf(b.p.y, 0.01), snappedf(b.r, 0.001)])
	_kept(s)["b"] = out


# --- Every tick -----------------------------------------------------------------------------------------

func _flat(s: Stand) -> Vector2:
	var at: Vector3 = s.back * lumi().global_position
	return Vector2(at.x, at.z)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0 or _light == null:
		return
	_poll = POLL_S
	var me: Vector3 = lumi().global_position
	var nearest: Stand = null
	var lit: Stand = null
	for s: Stand in _stands:
		var m: float = s.root.global_position.distance_to(me)
		if nearest == null or m < nearest.root.global_position.distance_to(me):
			nearest = s
		if done(s.k) and (lit == null or m < lit.root.global_position.distance_to(me)):
			lit = s
		_tidy(s, m)
		if s.solid_due and m < NEAR_M and not _busy:
			_make_solid(s)
		if s.snow.changed and m < NEAR_M:
			s.snow.changed = false
			s.picture.update(_image(s))
	var at: Stand = nearest if nearest != null and nearest.root.global_position.distance_to(me) < HERE_M else null
	if at != _here:
		_put_back()
		if _here != null and not done(_here.k):
			for b: Snow.Ball in _here.balls:
				b.v = Vector2.ZERO
			_keep(_here)
		_here = at
	_light.visible = lit != null and lit.root.global_position.distance_to(me) < NEAR_M
	if _light.visible:
		var glow: Node3D = lit.marker.get_node_or_null("Glow")
		if glow != null and glow.visible:
			_light.global_position = glow.global_position + lit.root.global_basis * Vector3(0, 0.1, 0.5)
		else:
			_light.visible = false


## Loose trash on the place where balls are rolled goes to the rest of its own hex (a machine lying there
## is solid). One hex at a time, once its trash is out.
func _tidy(s: Stand, away: float) -> void:
	if on_stage():
		return
	var field: SphereField = world.get("field") as SphereField
	if away > 95.0:
		s.untidy.clear()  # it may be laid out anew by the time he is back
		s.untidy.append(-1)
		return
	if s.untidy == [-1]:
		s.untidy.assign(field.grid.cells_within(s.root.global_position.normalized(), CLEAR_M + field.hex_size))
	for c: int in s.untidy:
		if field.materialized[c] == 0 or c == field._mz_cell:
			continue
		var middle: Vector3 = s.root.global_position
		var r: Array = field.relocate_blocked(c, func(p: Vector3) -> bool: return p.distance_squared_to(middle) < CLEAR_M * CLEAR_M)
		var view: Object = world.get("view")
		if view != null and view.has_method("move_piece"):
			for pid: int in r[0]:
				view.call("move_piece", pid, field.piece_pos[pid])
			for pid: int in r[1]:
				view.call("hide_piece", pid)
		var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
		if orbit != null and not (r[1] as PackedInt32Array).is_empty() and field.check_clean(c):
			orbit.globe.write_cell(c)  # what had no room was its last, as in StartJunkTidy
			orbit.globe.junk_view.refresh_hex(c, true)
			orbit.on_hex_clean(c, true)
		s.untidy.erase(c)
		return


func _physics_process(delta: float) -> void:
	if _here == null or _here.balls.is_empty():
		return
	var motor: SphereMotor = lumi().get("sphere_motor") as SphereMotor
	var going: Vector3 = _here.back.basis * motor.hv if motor != null else Vector3.ZERO
	var push: Snow.Ball = roll(_here, delta, _here.back * lumi().global_position, Vector2(going.x, going.z))
	if push == null or motor == null:
		return
	# It has some weight: he goes no faster than it does.
	var n: Vector2 = (push.p - _flat(_here)).normalized()
	var over: float = Vector2(going.x, going.z).dot(n) - maxf(push.v.dot(n), 0.0) - 0.15
	if over > 0.0:
		motor.hv -= _here.root.global_basis * Vector3(n.x, 0, n.y) * over


## All balls of a stand one tick on. Returns the one he pushes.
func roll(s: Stand, delta: float, me: Vector3, going: Vector2) -> Snow.Ball:
	var flat := Vector2(me.x, me.z)
	var over: float = me.y - s.snow.height(flat)
	var next: Dictionary = _next(s)
	var need: float = float(next.get("need", INF))
	var pushed: Snow.Ball = null
	for k: int in s.balls.size():
		var b: Snow.Ball = s.balls[k]
		if b.v == Vector2.ZERO and flat.distance_to(b.p) > b.r + 1.5:
			continue
		var was: float = b.r
		var from: Vector2 = b.p
		s.snow.step(b, delta, flat if over < b.r * 1.5 else Vector2(INF, INF), going)
		if not b.pushed and not next.is_empty() and Snow.in_ring(b, next["ring"], next["foot"]):
			b.v = b.v.move_toward(Vector2.ZERO, 5.0 * delta)  # the stones hold it
		for q: int in s.balls.size():
			if q != k:
				s.snow.part(b, s.balls[q])
				if s.balls[q].v == Vector2.ZERO:
					_show_ball(s, q)
		_show_ball(s, k)
		if b.pushed:
			pushed = b
			_say_rolling(s, b, from.distance_to(b.p))
		if was < need and b.r >= need:
			sound("ri_roadmen_enough", "chime", 1.1, -12.0)
			_puff(s, _on(s, b.p), 1.2)
			if not _told.has("enough"):
				_told["enough"] = true
				EventBus.toast.emit(tr(_word("push", "hint")), "hint")
	return pushed


func _say_rolling(s: Stand, b: Snow.Ball, m: float) -> void:
	_step_m += m
	if _step_m > 1.15:
		_step_m = 0.0
		sound("ri_roadmen_roll", "crunch", 1.25 - b.r * 0.6, -19.0 + b.r * 5.0)
	if b.dry > 7.0 and not _told.has("dry") and float(_next(s).get("need", 0.0)) > b.r:
		_told["dry"] = true
		EventBus.toast.emit(tr(_word("roll", "desc")), "hint")


func _exit_tree() -> void:
	_put_back()


# --- The card -------------------------------------------------------------------------------------------

func _goal() -> Stand:
	if _here != null and not done(_here.k):
		return _here
	for s: Stand in _stands:
		if not done(s.k) and (not (_kept(s)["up"] as Array).is_empty() or not s.balls.is_empty()):
			return s
	for s: Stand in _stands:
		if not done(s.k):
			return s
	return null


func focus() -> Dictionary:
	var s: Stand = _goal()
	if s == null:
		return {}
	var ring: Vector3 = s.root.to_global(_on(s, Vector2.ZERO))
	if s != _here:
		return {"pos": ring, "text": says(str(step["text"]))}
	if _carries >= 0:
		return {"pos": ring, "text": tr(_word(s.of["finds"][_carries], "body"))}
	var next: Dictionary = _next(s)
	if next.is_empty():
		var f: int = clampi(int(_kept(s)["on"]), 0, 1)
		return {"pos": s.finds[f].global_position, "text": tr(_word(s.of["finds"][f]))}
	if _ready_ball(s) != null:
		return {"pos": ring, "text": tr(_word("lift"))}
	var b: Snow.Ball = _biggest(s)
	if b == null:
		return {"pos": s.root.to_global(_on(s, Props.HEAP)), "text": tr(_word("start"))}
	var need: float = float(next["need"])
	if b.r >= need - 0.004:
		return {"pos": s.root.to_global(_on(s, next["ring"])), "text": tr(_word("push"))}
	var have_cm: int = mini(int(b.r * 200.0), int(need * 200.0) - 1)
	var small: bool = Snow.in_ring(b, next["ring"], next["foot"]) and not b.pushed
	return {"pos": s.root.to_global(_on(s, b.p)), "have": have_cm, "need": int(need * 200.0),
		"text": tr(_word("small" if small else "roll")) % [have_cm, int(need * 200.0)]}


func _biggest(s: Stand) -> Snow.Ball:
	var best: Snow.Ball = null
	for b: Snow.Ball in s.balls:
		if best == null or b.r > best.r:
			best = b
	return best


# --- For the test player ---------------------------------------------------------------------------------

## Rolls the ball like a careful player: always from behind it, over the snow that is still fresh.
func use_focus() -> void:
	var s: Stand = _goal()
	if s == null or _busy:
		return
	if DevHooks.has("roadmen-keys") and not on_stage():
		load("res://planet/planets/rime/jobs/roadmen_keys.gd").call("start", self)
		return
	_here = s
	if _carries >= 0:
		_use_ring(s)
		return
	var next: Dictionary = _next(s)
	if next.is_empty():
		_take(s, int(_kept(s)["on"]))
		return
	if _ready_ball(s) != null:
		_use_ring(s)
		return
	var b: Snow.Ball = _biggest(s)
	if b == null:
		_start_ball(s)
		return
	var need: float = float(next["need"])
	var aim := Vector2.RIGHT
	for tick: int in 60 * 40:
		if _ready_ball(s) != null:
			break
		if tick % 15 == 0:
			aim = aim_for(s, b, aim, need, next["ring"])
		var behind: Vector2 = b.p - aim * (Snow.LUMI_R + b.r)
		roll(s, 1.0 / 60.0, Vector3(behind.x, s.snow.height(behind), behind.y), aim * 4.6)
	for tick: int in 120:
		roll(s, 1.0 / 60.0, Vector3(0, 0, 99), Vector2.ZERO)
	_keep(s)
	_use_ring(s)


## Where to push it next: to the freshest snow near, or home when it is big enough.
func aim_for(s: Stand, b: Snow.Ball, now: Vector2, need: float, ring: Vector2) -> Vector2:
	if b.r >= need + 0.012:
		return (ring - b.p).normalized()
	var best: Vector2 = now
	var most: float = -INF
	for k: int in 16:
		var d := Vector2.RIGHT.rotated(TAU * k / 16.0)
		var worth: float = d.dot(now) * 0.8
		for m: int in 5:
			var at: Vector2 = b.p + d * (1.0 + m)
			worth += 1.0 - s.snow._bare(at)
			if at.length() > 10.0 or at.length() < 2.0 or at.distance_to(Props.HEAP) < 2.0:
				worth -= 1.6
		if worth > most:
			most = worth
			best = d
	return best


# --- Pictures ---------------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var a: Stand = _stands[0]
	var see: Callable = func(s: Stand, eye: Vector3, look: Vector3) -> Dictionary:
		return {"eye": s.root.to_global(eye), "look": s.root.to_global(look)}
	var rolling: Callable = func() -> void:
		_here = a
		_start_ball(a)
		var b: Snow.Ball = a.balls[0]
		b.p = Vector2(-7.0, 3.4)
		b.r = 0.42
		for k: int in 60 * 3:
			var aim := Vector2.RIGHT.rotated(sin(k / 60.0 * 1.3) * 1.2 - 0.1)
			var behind: Vector2 = b.p - aim * (Snow.LUMI_R + b.r)
			roll(a, 1.0 / 60.0, Vector3(behind.x, a.snow.height(behind), behind.y), aim * 4.6)
			if k == 179:
				lumi().global_transform = Transform3D(a.root.global_basis * Basis(Vector3.UP, atan2(aim.x, aim.y)), a.root.to_global(_on(a, behind) + Vector3(0, 0.25, 0)))
	var all: Callable = func() -> void:
		for s: Stand in _stands:
			for turn: int in 60:
				if done(s.k):
					break
				use_focus()
				await get_tree().create_timer(0.8 if _busy else 0.02).timeout
		lumi().global_transform = Transform3D(a.root.global_basis, a.root.to_global(_on(a, Vector2(2.2, 4.0)) + Vector3(0, 0.25, 0)))
	var shots: Array = [
		{"name": "stand", "eye": Vector3(0.5, 4.2, 11.5), "look": Vector3(0, 0.6, 0)},
		{"name": "roll", "set": rolling, "eye": Vector3(0.0, 4.0, 11.5), "look": Vector3(2.0, 0.4, 0)},
		{"name": "close", "eye": Vector3(5.2, 1.7, 5.6), "look": Vector3(3.5, 0.5, 0.0)},
	]
	var out: Array = []
	for q: Dictionary in shots:
		q.merge(see.call(a, q["eye"], q["look"]), true)
		out.append(q)
	for k: int in 4:
		var d: Dictionary = see.call(_stands[k], Vector3(1.6, 2.6, 7.6), Vector3(0.2, 1.3, 0))
		d["name"] = "done%d" % k
		if k == 0:
			d["set"] = all
		out.append(d)
	var n: Dictionary = see.call(a, Vector3(-9.0, 3.4, 9.0), Vector3(20.0, 0.8, 0.0))
	n.merge({"name": "night", "night": true})
	out.append(n)
	var far: Dictionary = {"name": "night_far", "night": true, "eye": base_point(20.0, -8.0) + pad().normalized() * 9.0, "look": a.root.global_position}
	out.append(far)
	return out
