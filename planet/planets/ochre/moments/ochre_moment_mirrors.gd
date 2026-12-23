extends OchreMoment
## "Sam's light line" at Mirror Field: three rows of old hand mirrors on the open floor east of the
## sun mirrors. A source mirror throws a sunbeam along the ground; each press of E turns a hand
## mirror by one notch (45 degrees) and the beam bends on, or ends at a post, a tyre or the sand.
## Led to the end it wakes a lantern, then the tea boiler, then (halved by a splitter glass) the
## garden's pump and the coloured glass wheel by the bench. Those stay lit for good.
##
## The beam is traced on the base's plane, x and z in metres (trace()). A turn is a whole number of
## notches; between two of them the mirror is still moving, and its beam goes no further than the
## first thing it meets. A mirror turned to UNSET is "not decided yet": solve() works with that.
## Saved: state() = {"o": [notches of each row], "g": the garden has grown, "c": the glass wheel's turn}.

const NOTCHES: int = 8
const UNSET: float = -1.0
const BEAM_H: float = 1.6
const REACH: float = 17.5        # the beam comes down on the sand this far on
const MIRROR_R: float = 0.75
const TURN_S: float = 0.5
const END: Array[int] = [1, 2, 4]  # count() with which each row is finished

## Each row: where its source stands and which way it shines, the hand mirrors and their first turn,
## the glass that lets half through, what ends the beam, what it is for ([x, z] in the base's frame).
const ROWS: Array[Dictionary] = [
	{"from": Vector2(52, 38), "way": Vector2(1, 0), "mirrors": [Vector2(62, 38), Vector2(62, 28)], "start": [3, 0],
		"glass": [], "stops": [], "ends": [Vector2(52, 28)]},
	{"from": Vector2(50, 7), "way": Vector2(1, 0), "mirrors": [Vector2(60, 7), Vector2(60, 13), Vector2(70, 13), Vector2(70, -4)], "start": [5, 5, 3, 1],
		"glass": [], "stops": [[Vector2(60, 1.5), 1.7]], "ends": [Vector2(60, -4)]},
	{"from": Vector2(50, -12), "way": Vector2(1, 0),
		"mirrors": [Vector2(58, -12), Vector2(58, -27), Vector2(66, -27), Vector2(66, -12), Vector2(74, -19), Vector2(74, -27)],
		"start": [3, 6, 2, 3, 2, 6], "glass": [[Vector2(58, -19), 1]], "stops": [], "ends": [Vector2(82, -27), Vector2(82, -12)]},
]
const AREA := Rect2(46.5, -36.0, 47.0, 80.0)
const BENCH := Vector2(90.0, -12.0)
const GLASS_COLOURS: Array[Color] = [Color(0.95, 0.3, 0.16), Color(1.0, 0.68, 0.12), Color(0.3, 0.72, 0.3), Color(0.1, 0.68, 0.72), Color(0.24, 0.36, 0.9), Color(0.72, 0.26, 0.66)]

var _root: Node3D
var _turn: Array[Array] = []        # each mirror's turn as it is seen, in notches; grows past 8
var _goal: Array[Array] = []
var _up: Array[float] = [0.0, 0.0, 0.0]     # a source: 0 hangs down, 1 faces the sun
var _glow: Array[float] = [0.0, 0.0, 0.0]
var _uses: Dictionary = {}          # "row:mirror" -> its prompt's node
var _plans: Array[Array] = [[], [], []]     # a shortest solution of each row, [] = to be worked out
var _beams: Array[MeshInstance3D] = []
var _heads: MultiMesh
var _cranks: MultiMesh
var _ends: Dictionary = {}          # "row:end" -> its glass's material
var _steam: CPUParticles3D
var _plants: Node3D
var _wheel: MeshInstance3D
var _colours: MeshInstance3D
var _wheel_turn: float = 0.0
var _lamps: Dictionary = {}         # "row:end" -> OmniLight3D
var _tweens: Array[Tween] = []


# --- The beam ----------------------------------------------------------------------------------------

static func normal(turn: float) -> Vector2:
	return Vector2.from_angle(turn * TAU / NOTCHES)


## Everything that can stand in a beam's way: [kind, index, place, radius]. The other rows' things only stop it.
static func things(row: int) -> Array[Array]:
	var out: Array[Array] = []
	for k: int in ROWS.size():
		var r: Dictionary = ROWS[k]
		var own: bool = k == row
		out.append(["stop", 0, r["from"], MIRROR_R])
		for i: int in (r["mirrors"] as Array).size():
			out.append(["mirror" if own else "stop", i, r["mirrors"][i], MIRROR_R])
		for i: int in (r["glass"] as Array).size():
			out.append(["glass" if own else "stop", i, r["glass"][i][0], MIRROR_R])
		for i: int in (r["ends"] as Array).size():
			out.append(["end" if own else "stop", i, r["ends"][i], MIRROR_R])
		for s: Array in r["stops"]:
			out.append(["stop", 0, s[0], s[1]])
	return out


## The beam of a row with its mirrors turned like this:
## rays: [from, to, how it ends ("on", "end", "stop", "sand"), power], met: the mirrors in its order,
## ask: those of them that are UNSET, lit: the ends it falls on.
static func trace(row: int, turns: Array) -> Dictionary:
	var r: Dictionary = ROWS[row]
	var all_things: Array[Array] = things(row)
	var rays: Array[Array] = []
	var met: Array[int] = []
	var ask: Array[int] = []
	var lit: Array[int] = []
	var open: Array[Array] = [[r["from"], r["way"], 1.0, false]]  # from, way, power, the last stretch
	while not open.is_empty() and rays.size() < 24:
		var b: Array = open.pop_front()
		var from: Vector2 = b[0]
		var way: Vector2 = b[1]
		var hit: Array = []
		var far: float = REACH
		for t: Array in all_things:
			var to: Vector2 = (t[2] as Vector2) - from
			var along: float = to.dot(way)
			if along > 0.1 and along < far and absf(to.cross(way)) < float(t[3]):
				far = along
				hit = t
		if hit.is_empty():
			rays.append([from, from + way * far, "sand", b[2]])
			continue
		var at: Vector2 = from + way * far
		if hit[0] == "stop" or (bool(b[3]) and hit[0] != "end"):
			rays.append([from, at - way * float(hit[3]) * 0.8, "stop", b[2]])
			continue
		var i: int = hit[1]
		if hit[0] == "end":
			rays.append([from, at - way * 0.3, "end", b[2]])
			if not bool(b[3]) and not lit.has(i):
				lit.append(i)
			continue
		if hit[0] == "glass":
			rays.append([from, at, "on", b[2]])
			open.append([at, way, float(b[2]) * 0.75, false])
			open.append([at, way.bounce(normal(float(r["glass"][i][1]))), float(b[2]) * 0.75, false])
			continue
		if not met.has(i):
			met.append(i)
		var turn: float = float(turns[i])
		if turn == UNSET:
			if not ask.has(i):
				ask.append(i)
			rays.append([from, at, "stop", b[2]])
			continue
		var n: Vector2 = normal(turn)
		if way.dot(n) > -0.05:  # its edge or its back
			rays.append([from, at - way * 0.15, "stop", b[2]])
			continue
		rays.append([from, at, "on", b[2]])
		open.append([at, way.bounce(n), b[2], absf(turn - roundf(turn)) > 0.01])
	return {"rays": rays, "met": met, "ask": ask, "lit": lit}


static func solved(row: int, turns: Array) -> bool:
	return (trace(row, turns)["lit"] as Array).size() == (ROWS[row]["ends"] as Array).size()


## The turns that light every end with the fewest presses from here ([] = there is no way).
static func solve(row: int, turns: Array) -> Array:
	var none: Array = turns.map(func(_o: Variant) -> float: return UNSET)
	var best: Dictionary = {"cost": 1000, "turns": []}
	_search(row, turns, none, 0, best)
	return best["turns"]


## Turns only mirrors the beam comes to, in its order.
static func _search(row: int, now: Array, set_: Array, cost: int, best: Dictionary) -> void:
	var t: Dictionary = trace(row, set_)
	if (t["lit"] as Array).size() == (ROWS[row]["ends"] as Array).size():
		best["cost"] = cost
		best["turns"] = range(now.size()).map(func(i: int) -> int: return int(now[i]) if float(set_[i]) == UNSET else int(set_[i]))
		return
	if (t["ask"] as Array).is_empty():
		return
	var i: int = t["ask"][0]
	for p: int in NOTCHES:
		if cost + p >= int(best["cost"]):
			return
		var next: Array = set_.duplicate()
		next[i] = float((int(now[i]) + p) % NOTCHES)
		_search(row, now, next, cost + p, best)


static func presses(now: Array, then: Array) -> int:
	var n: int = 0
	for i: int in now.size():
		n += posmod(int(then[i]) - int(now[i]), NOTCHES)
	return n


# --- What it says about itself -------------------------------------------------------------------------

func base() -> int:
	return 4


func parts() -> int:
	return 4


func plan() -> void:
	keep_free("field", on_ground(AREA.get_center().x, AREA.get_center().y), AREA.size * 0.5)


## The row that is being worked on; 3 when all are done.
func row() -> int:
	for k: int in END.size():
		if count() < END[k]:
			return k
	return END.size()


func turns_of(k: int) -> Array:
	var st: Dictionary = state()
	if not st.has("o"):
		st["o"] = ROWS.map(func(r: Dictionary) -> Array: return (r["start"] as Array).duplicate())
	return (st["o"][k] as Array).map(func(o: Variant) -> int: return posmod(int(o), NOTCHES))


func target() -> Variant:
	var k: int = row()
	if k >= ROWS.size() or _root == null:
		return null
	var i: int = next_mirror(k)
	return null if i < 0 else on_ground(ROWS[k]["mirrors"][i].x, ROWS[k]["mirrors"][i].y).origin


func wants_press() -> bool:
	var k: int = row()
	return k < ROWS.size() and _uses.has("%d:%d" % [k, next_mirror(k)])


## The first mirror along the beam that a shortest solution still turns (-1: none).
func next_mirror(k: int) -> int:
	var now: Array = turns_of(k)
	if _plans[k].is_empty():
		_plans[k] = solve(k, now)
	var then: Array = _plans[k]
	if then.is_empty():
		return -1
	for i: int in trace(k, now)["met"]:
		if int(then[i]) != int(now[i]):
			return i
	for i: int in now.size():
		if int(then[i]) != int(now[i]):
			return i
	return -1


func finish_all() -> void:
	for k: int in ROWS.size():
		var o: Array = solve(k, turns_of(k))
		state()["o"][k] = o
	state()["g"] = true
	set_count(parts())


# --- Building ----------------------------------------------------------------------------------------

func build() -> void:
	_root = Node3D.new()
	put(_root, site_xf().orthonormalized())
	_turn.clear()
	_goal.clear()
	_plans = [[], [], []]
	for k: int in ROWS.size():
		var o: Array = turns_of(k)
		if k < row() and not solved(k, o):  # a save of another layout
			o = solve(k, o)
			state()["o"][k] = o
		_turn.append(o.map(func(v: int) -> float: return float(v)))
		_goal.append(_turn[k].duplicate())
		_up[k] = 1.0 if k <= row() else 0.0
		_glow[k] = _up[k]
	_build_mirrors()
	_build_ends()
	_build_rest()
	for k: int in ROWS.size():
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://planet/planets/ochre/moments/ochre_moment_mirrors_beam.gdshader")
		mi.material_override = mat
		_root.add_child(mi)
		_beams.append(mi)
		_draw_beam(k)
		_show_ends(k)
	if row() < ROWS.size():
		_open_row(row())
		_settle(row())  # it was closed while a mirror turned
	else:
		_offer_wheel()


func clear() -> void:
	for t: Tween in _tweens:
		t.kill()
	_tweens.clear()
	_uses.clear()
	_beams.clear()
	_ends.clear()
	_lamps.clear()
	_root = null
	super.clear()


func tend(lumi: Vector3) -> void:
	if _root != null and count() == 0 and not state().has("hi") and lumi.distance_to(on_ground(56.0, 33.0).origin) < 40.0:
		state()["hi"] = true
		say(tr("Sam's light line. He sent the sun around the field by hand. Turn the mirrors and see where it goes."))


func _tween() -> Tween:
	_tweens = _tweens.filter(func(t: Tween) -> bool: return t.is_valid())
	var tw: Tween = _root.create_tween()
	_tweens.append(tw)
	return tw


## A place in the row's plane as _root has it, on the ground.
func _at(p: Vector2, yaw: float = 0.0) -> Transform3D:
	return _root.global_transform.affine_inverse() * on_ground(p.x, p.y, yaw)


static func _yaw(n: Vector2) -> float:
	return atan2(n.x, n.y)


## Every post, head and hand wheel of the place, the sources last: three meshes, drawn once each.
func _build_mirrors() -> void:
	var feet: Array[Transform3D] = []
	for k: int in ROWS.size():
		for p: Vector2 in ROWS[k]["mirrors"]:
			feet.append(_at(p))
	for r: Dictionary in ROWS:
		feet.append(_at(r["from"]))
	for f: Transform3D in feet:
		solid(_root.global_transform * f, Vector3(0.9, 2.5, 0.9))
	var base_mm: MultiMesh = _many(_mesh("foot", _foot), feet.size())
	for i: int in feet.size():
		base_mm.set_instance_transform(i, feet[i])
	_heads = _many(_mesh("head", _head), feet.size())
	_cranks = _many(_mesh("crank", _crank), feet.size())
	for k: int in ROWS.size():
		for i: int in (ROWS[k]["mirrors"] as Array).size():
			_pose(k, i)
		_pose_source(k)


func _many(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(AREA.position.x, -1.0, AREA.position.y), Vector3(AREA.size.x, 6.0, AREA.size.y))
	_root.add_child(mi)
	return mm


static func _first(k: int) -> int:
	var n: int = 0
	for j: int in k:
		n += (ROWS[j]["mirrors"] as Array).size()
	return n


func _pose(k: int, i: int) -> void:
	var turn: float = _turn[k][i]
	var at: Transform3D = _at(ROWS[k]["mirrors"][i])
	var n: int = _first(k) + i
	_heads.set_instance_transform(n, at * Transform3D(Basis(Vector3.UP, _yaw(normal(turn))), Vector3(0, BEAM_H, 0)))
	_cranks.set_instance_transform(n, at * Transform3D(Basis(Vector3.BACK, turn * TAU * 0.5), Vector3(0, 0.82, 0.3)))


## A source looks half way up to the sun and half along its beam; asleep it hangs face down.
func _pose_source(k: int) -> void:
	var at: Transform3D = _at(ROWS[k]["from"], _yaw(ROWS[k]["way"]))
	var tip: float = lerpf(1.25, -0.6, _up[k])
	var n: int = _first(ROWS.size()) + k
	_heads.set_instance_transform(n, at * Transform3D(Basis(Vector3.RIGHT, tip) * Basis.from_scale(Vector3.ONE * 1.25), Vector3(0, BEAM_H, 0)))
	_cranks.set_instance_transform(n, at * Transform3D(Basis(), Vector3(0, 0.82, 0.3)))


static func _mesh(key: String, make: Callable) -> ArrayMesh:
	var name_: String = "ochre_light_line_" + key
	if OchreProps._cache.has(name_):
		return OchreProps._cache[name_]
	var mi: MeshInstance3D = kit(61, make)
	var m: ArrayMesh = mi.mesh
	for s: int in m.get_surface_count():
		m.surface_set_material(s, OchreSites.mat("mirror") if m.surface_get_name(s) == "mirror" else mi.get_surface_override_material(s))
	mi.free()
	OchreProps._cache[name_] = m
	return m


## A concrete foot, a post, the notched ring the head turns on and the box of the hand wheel.
static func _foot(b: KitMesh.Builder) -> void:
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.62, -0.15, 0), Vector3(0.62, 0.12, 0), Vector3(0.55, 0.18, 0), Vector3(0, 0.18, 0)]), 16))
	b.add("paint:pole", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0.18, 0), Vector3(0.24, 0.22, 0), Vector3(0.11, 0.24, 0), Vector3(0.09, 0.98, 0), Vector3(0, 0.98, 0)]), 12))
	for k: int in 4:
		var a: float = PI * 0.5 * k + PI * 0.25
		b.add("dark_steel", KitMesh.bolt(0.03, 0.05), KitMesh.xf(Vector3(cos(a) * 0.19, 0.21, sin(a) * 0.19)))
	b.cyl("dark_steel", 0.3, 0.06, KitMesh.xf(Vector3(0, 0.98, 0)), 0.01, 24)
	for k: int in NOTCHES:
		var a: float = TAU * k / NOTCHES
		b.box("paint:rail", Vector3(0.05, 0.08, 0.14), KitMesh.xf(Vector3(sin(a) * 0.33, 1.01, cos(a) * 0.33), Vector3(0, rad_to_deg(a), 0)), 0.01)
	b.box("paint:main", Vector3(0.24, 0.26, 0.24), KitMesh.xf(Vector3(0, 0.82, 0.12)), 0.03)


## A round-cornered frame with six glass panes, facing +Z, in a fork. Its middle is on the post's line.
static func _head(b: KitMesh.Builder) -> void:
	b.box("dark_steel", Vector3(1.66, 0.08, 0.12), KitMesh.xf(Vector3(0, -0.56, -0.06)), 0.015)
	b.cyl("dark_steel", 0.07, 0.1, KitMesh.xf(Vector3(0, -0.6, 0)), 0.01, 12)
	for sx: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.05, 0.64, 0.12), KitMesh.xf(Vector3(sx * 0.81, -0.26, -0.06)), 0.01)
		b.add("steel", KitMesh.bolt(0.05, 0.05), KitMesh.xf(Vector3(sx * 0.83, 0.0, -0.06), Vector3(0, 0, -90.0 * sx)))
		b.box("paint:accent", Vector3(0.07, 1.06, 0.09), KitMesh.xf(Vector3(sx * 0.74, 0, -0.03)), 0.02)
	for sy: float in [-1.0, 1.0]:
		b.box("paint:accent", Vector3(1.55, 0.07, 0.09), KitMesh.xf(Vector3(0, sy * 0.5, -0.03)), 0.02)
	for x: float in [-0.24, 0.24]:
		b.box("dark_steel", Vector3(0.04, 0.96, 0.05), KitMesh.xf(Vector3(x, 0, -0.08)), 0.005)
	b.box("paint:main", Vector3(1.42, 0.94, 0.03), KitMesh.xf(Vector3(0, 0, -0.03)), 0.008)
	for i: int in 3:
		for j: int in 2:
			b.add("mirror", OchreHubs._facet(0.455, 0.45), KitMesh.xf(Vector3((i - 1) * 0.47, (j - 0.5) * 0.465, 0.0), Vector3(90, 0, 0)))


## The hand wheel: a ring with three spokes and a grip, turning round Z.
static func _crank(b: KitMesh.Builder) -> void:
	var ring := PackedVector3Array()
	for k: int in 17:
		ring.append(Vector3(cos(TAU * k / 16.0), sin(TAU * k / 16.0), 0) * 0.2)
	b.tube("paint:rail", ring, 0.018, 6)
	for k: int in 3:
		b.rod("dark_steel", Vector3.ZERO, Vector3(cos(TAU * k / 3.0), sin(TAU * k / 3.0), 0) * 0.2, 0.014, 6)
	b.rod("dark_steel", Vector3(0, 0, -0.08), Vector3(0, 0, 0.03), 0.03, 8)
	b.rod("rubber", Vector3(0.2, 0, 0), Vector3(0.2, 0, 0.12), 0.024, 8)


# --- Turning -----------------------------------------------------------------------------------------

func _open_row(k: int) -> void:
	for i: int in (ROWS[k]["mirrors"] as Array).size():
		var p: Vector2 = ROWS[k]["mirrors"][i]
		_uses["%d:%d" % [k, i]] = use_at(on_ground(p.x, p.y), tr("%s   turn the mirror"), press_mirror.bind(k, i))


func _close_row(k: int) -> void:
	for i: int in (ROWS[k]["mirrors"] as Array).size():
		var key: String = "%d:%d" % [k, i]
		if _uses.has(key):
			drop_use(_uses[key])
			_uses.erase(key)


func press_mirror(k: int, i: int) -> void:
	if k != row() or _root == null:
		return
	var o: Array = turns_of(k)
	if _plans[k].is_empty() or int(_plans[k][i]) == int(o[i]):
		_plans[k] = []  # off the way that was worked out
	o[i] = (int(o[i]) + 1) % NOTCHES
	state()["o"][k] = o
	_goal[k][i] = float(_goal[k][i]) + 1.0
	var p: Vector2 = ROWS[k]["mirrors"][i]
	Audio.play_at("servo", on_ground(p.x, p.y).origin, 0.8, -12.0)
	var tw: Tween = _tween()
	tw.tween_method(_turning.bind(k, i), float(_turn[k][i]), float(_goal[k][i]), TURN_S).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_settle.bind(k))


func _turning(v: float, k: int, i: int) -> void:
	_turn[k][i] = maxf(v, float(_turn[k][i]))
	_pose(k, i)
	_draw_beam(k)


## The mirrors stand still: what does the beam fall on now?
func _settle(k: int) -> void:
	for i: int in _turn[k].size():
		if absf(float(_turn[k][i]) - float(_goal[k][i])) > 0.001:
			return
	_draw_beam(k)
	var t: Dictionary = trace(k, turns_of(k))
	var lit: Array = t["lit"]
	_show_ends(k)
	if k != row() or lit.is_empty():
		return
	var e: Vector2 = ROWS[k]["ends"][lit[0]]
	var at: Vector3 = on_ground(e.x, e.y).origin + site_xf().basis.y.normalized() * BEAM_H
	if k == 2 and lit.has(0) and not state().has("g"):
		state()["g"] = true
		_grow()
	if lit.size() < (ROWS[k]["ends"] as Array).size():
		if count() < END[k] - 1:
			did_part(END[k] - 1, at, "")
		return
	_close_row(k)
	did_part(END[k], at, tr("Sam's light line shines again."))
	if k + 1 < ROWS.size():
		_wake(k + 1)
	else:
		_offer_wheel()
		say(tr("Tea, a garden and a coloured window. B shift knew how to take a break."))


## The next row's source lifts its face to the sun, then its beam comes on.
func _wake(k: int) -> void:
	var tw: Tween = _tween()
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void: Audio.play_at("servo", on_ground(ROWS[k]["from"].x, ROWS[k]["from"].y).origin, 0.6, -8.0))
	tw.tween_method(func(v: float) -> void:
		_up[k] = v
		_pose_source(k), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float) -> void:
		_glow[k] = v
		_draw_beam(k), 0.0, 1.0, 0.8)
	_open_row(k)
	if k == 2:
		say(tr("The glass in the middle lets half the light through. Both halves need a place to land."))


func _draw_beam(k: int) -> void:
	if k >= _beams.size():
		return
	_beams[k].visible = _glow[k] > 0.01
	if not _beams[k].visible:
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var quad := func(a: Vector3, b: Vector3, spot: float, wide: float, pa: float, pb: float) -> void:
		var s: int = v.size()
		for q: int in 4:
			var end: bool = q >= 2
			var side: float = -1.0 if q % 2 == 0 else 1.0
			v.append(b if end else a)
			n.append(Vector3.UP if spot > 0.0 else (b - a).normalized())
			c.append(Color(1, 1, 1, pb if end else pa))
			uv.append(Vector2(side, 1.0 if end else -1.0))
			uv2.append(Vector2(spot, wide))
		idx.append_array(PackedInt32Array([s, s + 1, s + 2, s + 1, s + 3, s + 2]))
	for r: Array in trace(k, _turn[k])["rays"]:
		var p: float = float(r[3]) * _glow[k]
		var a := Vector3((r[0] as Vector2).x, BEAM_H, (r[0] as Vector2).y)
		var b := Vector3((r[1] as Vector2).x, BEAM_H, (r[1] as Vector2).y)
		if r[2] == "sand":
			b.y = 0.05
		quad.call(a, b, 0.0, 0.36, p * 0.9, p * (0.45 if r[2] == "sand" else 0.8))
		var lands: bool = r[2] in ["sand", "end"]
		var at: Vector3 = b if lands else b - (b - a).normalized() * 0.2  # before the glass, so its back hides it
		quad.call(at, at, 2.0 if lands else 1.0, 0.9 if lands else 0.6, p * 0.75, p * 0.75)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(AREA.position.x - 20.0, -1.0, AREA.position.y - 20.0), Vector3(AREA.size.x + 40.0, 5.0, AREA.size.y + 40.0))
	_beams[k].mesh = m


# --- What the light is for -----------------------------------------------------------------------------

func _place(n: Node3D, p: Vector2, yaw: float = 0.0) -> Node3D:
	return put(n, on_ground(p.x, p.y, yaw))


static func _glass(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.12
	m.metallic_specular = 0.8
	m.emission_enabled = true
	m.emission = Color(1.0, 0.68, 0.3)
	m.emission_energy_multiplier = 0.0
	return m


func _glass_part(key: String, colour: Color, radius: float, height: float, at: Vector3, on: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 20
	mi.mesh = cyl
	mi.material_override = _glass(colour)
	mi.position = at
	on.add_child(mi)
	_ends[key] = mi.material_override


func _lamp(key: String, on: Node3D, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = OchreLampLine.WARM
	l.omni_range = 9.0
	l.shadow_enabled = false
	l.position = at
	on.add_child(l)
	_lamps[key] = l


func _build_ends() -> void:
	# Row 1: a big old lantern on a plinth.
	var lantern: Node3D = _place(kit(1, _lantern), ROWS[0]["ends"][0])
	_glass_part("0:0", Color(0.42, 0.3, 0.17), 0.34, 0.96, Vector3(0, BEAM_H, 0), lantern)
	_lamp("0:0", lantern, Vector3(0, BEAM_H, 0))
	solid(lantern.global_transform, Vector3(1.1, 2.6, 1.1))
	# Row 2: the tea boiler, and the tyre in its way.
	var boiler: Node3D = _place(kit(2, _boiler), ROWS[1]["ends"][0], PI * 0.5)
	_glass_part("1:0", Color(0.12, 0.08, 0.06), 0.2, 0.05, Vector3(0, BEAM_H, 0.53), boiler)
	(boiler.get_child(boiler.get_child_count() - 1) as Node3D).rotation.x = PI * 0.5
	solid(boiler.global_transform, Vector3(1.3, 2.4, 1.3))
	_steam = _new_steam()
	_steam.position = Vector3(0, 2.55, 0)
	boiler.add_child(_steam)
	var tyre := MeshInstance3D.new()
	tyre.mesh = OchreHinterProps.mesh("tyre", false)
	_place(tyre, ROWS[1]["stops"][0][0], PI * 0.5)
	solid(tyre.global_transform, Vector3(3.2, 3.1, 1.2))
	# Row 3: the splitter glass, the garden's pump and the wheel of coloured glass.
	var g: Array = ROWS[2]["glass"][0]
	var split: Node3D = _place(kit(3, _splitter), g[0], _yaw(normal(float(g[1]))))
	var pane := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.3, 1.0, 0.03)
	pane.mesh = pm
	var clear_glass: StandardMaterial3D = _glass(Color(0.6, 0.95, 0.88, 0.38))
	clear_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_glass.emission = Color(0.6, 1.0, 0.85)
	clear_glass.emission_energy_multiplier = 0.15
	pane.material_override = clear_glass
	pane.position.y = BEAM_H
	split.add_child(pane)
	solid(split.global_transform, Vector3(1.5, 2.4, 0.5))
	var pump: Node3D = _place(kit(4, _pump), ROWS[2]["ends"][0], -PI * 0.5)
	_glass_part("2:0", Color(0.1, 0.16, 0.2), 0.3, 0.06, Vector3(0, BEAM_H, 0.3), pump)
	(pump.get_child(pump.get_child_count() - 1) as Node3D).rotation.x = PI * 0.5
	_lamp("2:0", pump, Vector3(0, 2.0, -3.0))
	solid(pump.global_transform, Vector3(0.9, 2.2, 0.8))
	_build_wheel()


static func _lantern(b: KitMesh.Builder) -> void:
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.62, -0.15, 0), Vector3(0.62, 0.55, 0), Vector3(0.52, 0.66, 0), Vector3(0, 0.66, 0)]), 8))
	b.cyl("paint:accent", 0.5, 0.42, KitMesh.xf(Vector3(0, 0.66, 0)), 0.05, 20)
	for y: float in [1.08, 2.08]:
		b.cyl("dark_steel", 0.47, 0.06, KitMesh.xf(Vector3(0, y, 0)), 0.015, 20)
	for k: int in 6:
		var a: float = TAU * (k + 0.5) / 6.0
		b.rod("dark_steel", Vector3(cos(a) * 0.42, 1.1, sin(a) * 0.42), Vector3(cos(a) * 0.42, 2.1, sin(a) * 0.42), 0.022, 6)
	b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(0.52, 2.14, 1), Vector3(0.52, 2.2, 1), Vector3(0.2, 2.44, 1), Vector3(0.14, 2.56, 1), Vector3(0, 2.6, 0)]), 20))
	var ring := PackedVector3Array()
	for k: int in 13:
		ring.append(Vector3(cos(TAU * k / 12.0) * 0.12, 2.7 + sin(TAU * k / 12.0) * 0.12, 0))
	b.tube("dark_steel", ring, 0.018, 6)


## A copper urn on three legs with a dark eye for the sun on +Z, a tap, a little chimney, and a table with two mugs.
static func _boiler(b: KitMesh.Builder) -> void:
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		b.rod("dark_steel", Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5), Vector3(cos(a) * 0.36, 1.0, sin(a) * 0.36), 0.045, 8)
		b.cyl("concrete", 0.16, 0.14, KitMesh.xf(Vector3(cos(a) * 0.5, -0.06, sin(a) * 0.5)), 0.02, 10)
	b.add("paint:#b06a3c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.92, 0), Vector3(0.4, 0.95, 0), Vector3(0.5, 1.1, 1), Vector3(0.52, 1.95, 1), Vector3(0.42, 2.15, 1), Vector3(0.14, 2.25, 1), Vector3(0.1, 2.5, 1), Vector3(0, 2.5, 0)]), 24))
	for y: float in [1.12, 1.94]:
		b.cyl("dark_steel", 0.535, 0.05, KitMesh.xf(Vector3(0, y, 0)), 0.01, 24)
	b.cyl("dark_steel", 0.3, 0.1, KitMesh.xf(Vector3(0, BEAM_H, 0.42), Vector3(90, 0, 0)), 0.02, 20)
	b.rod("steel", Vector3(-0.48, 1.15, 0), Vector3(-0.72, 1.15, 0), 0.035, 8)
	b.rod("steel", Vector3(-0.7, 1.17, 0), Vector3(-0.7, 1.0, 0), 0.03, 8)
	b.box("paint:#6b5138", Vector3(0.7, 0.06, 1.1), KitMesh.xf(Vector3(-0.95, 0.74, 0)), 0.015)
	for sx: float in [-1.22, -0.68]:
		for sz: float in [-0.45, 0.45]:
			b.box("paint:#6b5138", Vector3(0.07, 0.76, 0.07), KitMesh.xf(Vector3(sx, 0.36, sz)), 0.01)
	for z: float in [0.0, 0.3]:
		b.cyl("paint:main" if z == 0.0 else "paint:accent", 0.06, 0.12, KitMesh.xf(Vector3(-0.8 - z * 0.5, 0.77, z)), 0.01, 12)


static func _splitter(b: KitMesh.Builder) -> void:
	_foot(b)
	b.box("paint:rail", Vector3(1.5, 0.08, 0.14), KitMesh.xf(Vector3(0, 1.06, 0)), 0.02)
	b.box("paint:rail", Vector3(1.5, 0.08, 0.14), KitMesh.xf(Vector3(0, 2.14, 0)), 0.02)
	for sx: float in [-0.7, 0.7]:
		b.box("paint:rail", Vector3(0.08, 1.12, 0.14), KitMesh.xf(Vector3(sx, 1.6, 0)), 0.02)


## A box on a post with a round glass eye on +Z, its pipe running back to the trough.
static func _pump(b: KitMesh.Builder) -> void:
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.55, -0.15, 0), Vector3(0.55, 0.12, 0), Vector3(0.48, 0.18, 0), Vector3(0, 0.18, 0)]), 12))
	b.box("paint:main", Vector3(0.7, 1.0, 0.5), KitMesh.xf(Vector3(0, 0.66, 0)), 0.05)
	b.box("paint:accent", Vector3(0.84, 0.9, 0.44), KitMesh.xf(Vector3(0, BEAM_H, 0)), 0.06)
	b.cyl("dark_steel", 0.36, 0.08, KitMesh.xf(Vector3(0, BEAM_H, 0.2), Vector3(90, 0, 0)), 0.02, 20)
	KitProps.pipe_run(b, KitMesh.xf(Vector3.ZERO), PackedVector3Array([Vector3(0.2, 0.7, -0.2), Vector3(0.2, 0.7, -1.2), Vector3(0.2, 0.62, -1.7)]), 0.07)


## The garden behind the pump: stone troughs with plants that grow when the water comes.
func _build_rest() -> void:
	var e: Vector2 = ROWS[2]["ends"][0]
	var beds: Array[Vector2] = [e + Vector2(3.0, 0.0), e + Vector2(3.0, 4.2), e + Vector2(3.0, -4.2)]
	_plants = Node3D.new()
	_place(_plants, e + Vector2(3.0, 0.0))
	var inv: Transform3D = _plants.global_transform.affine_inverse()
	var meshes: Array[Mesh] = [OchreProps.agave(1), OchreProps.aloe(1), OchreProps.agave(2), OchreProps.aloe(2)]
	for i: int in beds.size():
		var bed: Node3D = _place(kit(10, _trough), beds[i])
		solid(bed.global_transform, Vector3(1.5, 0.55, 3.6))
		for j: int in 3:
			var p := MeshInstance3D.new()
			var palm: bool = i == 0 and j == 1
			p.mesh = OchreProps.palm(3) if palm else meshes[(i + j) % 4]
			_plants.add_child(p)
			p.transform = inv * on_ground(beds[i].x, beds[i].y + (j - 1) * 1.1, i * 1.7 + j) * Transform3D(Basis.from_scale(Vector3.ONE * (0.6 if palm else 1.3)), Vector3(0, 0.42, 0))
	_plants.visible = state().has("g")
	var bench: Node3D = _place(kit(11, _bench), BENCH, -PI * 0.5)
	solid(bench.global_transform, Vector3(2.6, 0.5, 0.6))


func _grow() -> void:
	_plants.visible = true
	_plants.scale = Vector3.ONE * 0.05
	var xf: Transform3D = _plants.transform
	_tween().tween_method(func(k: float) -> void: _plants.transform = Transform3D(xf.basis.orthonormalized() * Basis.from_scale(Vector3(lerpf(0.6, 1.0, k), k, lerpf(0.6, 1.0, k))), xf.origin), 0.05, 1.0, 3.0).set_trans(Tween.TRANS_SINE)


static func _trough(b: KitMesh.Builder) -> void:
	for sx: float in [-0.68, 0.68]:
		b.box("concrete", Vector3(0.16, 0.66, 3.6), KitMesh.xf(Vector3(sx, 0.2, 0)), 0.03)
	for sz: float in [-1.72, 1.72]:
		b.box("concrete", Vector3(1.4, 0.66, 0.16), KitMesh.xf(Vector3(0, 0.2, sz)), 0.03)
	b.box("paint:#4a2c1d", Vector3(1.24, 0.4, 3.3), KitMesh.xf(Vector3(0, 0.24, 0)), 0.02)


static func _bench(b: KitMesh.Builder) -> void:
	for sx: float in [-0.95, 0.95]:
		b.box("concrete", Vector3(0.26, 0.5, 0.5), KitMesh.xf(Vector3(sx, 0.2, 0)), 0.03)
		b.box("dark_steel", Vector3(0.06, 0.7, 0.06), KitMesh.xf(Vector3(sx, 0.75, -0.27), Vector3(-10, 0, 0)), 0.01)
	for k: int in 3:
		b.box("paint:#6b5138", Vector3(2.5, 0.05, 0.15), KitMesh.xf(Vector3(0, 0.48, -0.17 + 0.17 * k)), 0.012)
	for k: int in 2:
		b.box("paint:#6b5138", Vector3(2.5, 0.15, 0.045), KitMesh.xf(Vector3(0, 0.74 + 0.2 * k, -0.29 - 0.035 * k), Vector3(-10, 0, 0)), 0.012)


# --- The wheel of coloured glass -------------------------------------------------------------------------

func _build_wheel() -> void:
	var stand: Node3D = _place(kit(5, _wheel_stand), ROWS[2]["ends"][1], PI * 0.5)
	solid(stand.global_transform, Vector3(2.4, 2.7, 0.5))
	_wheel = MeshInstance3D.new()
	_wheel.mesh = _wheel_mesh()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color.WHITE
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = 0.0
	_wheel.material_override = m
	_wheel.position = Vector3(0, BEAM_H, 0)
	stand.add_child(_wheel)
	_ends["2:1"] = m
	_colours = MeshInstance3D.new()
	_colours.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.vertex_color_use_as_albedo = true
	cm.vertex_color_is_srgb = true
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_colours.material_override = cm
	stand.add_child(_colours)
	_wheel_turn = float(int(state().get("c", 0)))
	_turn_wheel(_wheel_turn)


## A frame ring on two posts, facing the beam on +Z's other side.
static func _wheel_stand(b: KitMesh.Builder) -> void:
	var ring := PackedVector3Array()
	for k: int in 33:
		ring.append(Vector3(cos(TAU * k / 32.0) * 1.05, BEAM_H + sin(TAU * k / 32.0) * 1.05, 0))
	b.tube("dark_steel", ring, 0.055, 8)
	for sx: float in [-1.0, 1.0]:
		b.box("concrete", Vector3(0.4, 0.4, 0.7), KitMesh.xf(Vector3(sx * 1.05, 0.08, 0)), 0.04)
		b.rod("dark_steel", Vector3(sx * 1.12, 0.2, 0), Vector3(sx * 1.1, BEAM_H + 0.1, 0), 0.05, 8)
	b.cyl("dark_steel", 0.1, 0.16, KitMesh.xf(Vector3(0, BEAM_H, -0.08), Vector3(90, 0, 0)), 0.02, 12)


static func _wheel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: int in 6:
		for q: int in 6:
			var a: float = TAU * (s + q / 6.0) / 6.0
			var a2: float = TAU * (s + (q + 1) / 6.0) / 6.0
			st.set_color(GLASS_COLOURS[s])
			st.set_normal(Vector3.BACK)
			for p: Vector3 in [Vector3.ZERO, Vector3(cos(a), sin(a), 0), Vector3(cos(a2), sin(a2), 0)]:
				st.add_vertex(p)
	return st.commit()


## The wheel turned to `v` sixths, and its colours on the sand behind it.
func _turn_wheel(v: float) -> void:
	_wheel_turn = v
	_wheel.rotation.z = v * TAU / 6.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lay := func(p: Vector2) -> Vector3:  # the higher it goes through the glass, the further off it lands
		return Vector3(p.x * 1.5, 0.045, 1.2 + (BEAM_H + p.y) * 2.1)
	for s: int in 6:
		for q: int in 6:
			var a: float = TAU * (s + q / 6.0 + v) / 6.0
			var a2: float = TAU * (s + (q + 1) / 6.0 + v) / 6.0
			var dim: Color = GLASS_COLOURS[s]
			dim.a = 0.0
			var full: Color = GLASS_COLOURS[s]
			full.a = 0.7
			var i0: Vector2 = Vector2.from_angle(a)
			var i1: Vector2 = Vector2.from_angle(a2)
			for p: Array in [[Vector2.ZERO, full], [i0 * 0.8, full], [i1 * 0.8, full], [i0 * 0.8, full], [i0 * 1.05, dim], [i1 * 0.8, full], [i1 * 0.8, full], [i0 * 1.05, dim], [i1 * 1.05, dim]]:
				st.set_color(p[1])
				st.add_vertex(lay.call(p[0]))
	_colours.mesh = st.commit()


## When all is done the wheel can be turned, just to see the colours move.
func _offer_wheel() -> void:
	if _uses.has("wheel"):
		return
	var e: Vector2 = ROWS[2]["ends"][1]
	_uses["wheel"] = use_at(on_ground(e.x, e.y), tr("%s   turn the coloured glass"), turn_glass)


func turn_glass() -> void:
	var c: int = int(state().get("c", 0)) + 1
	state()["c"] = c % 6
	Audio.play_scale("clink", c % 6, -6.0)
	_tween().tween_method(_turn_wheel, _wheel_turn, floorf(_wheel_turn + 0.001) + 1.0, 1.2).set_trans(Tween.TRANS_SINE)


# --- Lit or dark ---------------------------------------------------------------------------------------

func _show_ends(k: int) -> void:
	if k > row():
		return
	var lit: Array = trace(k, turns_of(k))["lit"]
	for i: int in (ROWS[k]["ends"] as Array).size():
		var key: String = "%d:%d" % [k, i]
		var on: bool = lit.has(i)
		(_ends[key] as StandardMaterial3D).emission_energy_multiplier = (0.9 if key == "2:1" else 2.6) if on else 0.0
		if _lamps.has(key):
			(_lamps[key] as OmniLight3D).visible = on
	if k == 1:
		_steam.emitting = lit.has(0)
	if k == 2:
		_colours.visible = lit.has(1)


func _new_steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 3.0
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 8.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.7
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	m.albedo_texture = tex
	q.material = m
	p.mesh = q
	return p
