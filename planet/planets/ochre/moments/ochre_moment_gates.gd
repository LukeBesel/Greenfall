extends OchreMoment
## The dry gardens at Spring Terraces. The miners led the spring's water in flumes and ditches to six
## round gardens west of the dome. The spring can't feed every branch at once, so Lumi raises and
## lowers eight sluice gates and sends it round. A garden that is full stays full, and green.
## The rules are in ochre_moment_gates_flow.gd. Everything stands in the base's own frame: the ground
## there is level out to 82 m.
## Saved: {"gates": open ones, "full": gardens} (bit masks), "said": WREN's lines so far.

const Rules := preload("res://planet/planets/ochre/moments/ochre_moment_gates_flow.gd")
const WATER: Shader = preload("res://planet/planets/ochre/moments/ochre_moment_gates_water.gdshader")

const DOME := Vector2(-38.1, 10.2)  # where the flume leaves the spring dome
const TANK := Vector2(-47.0, 8.0)   # the fork below it
const TANK_R: float = 1.3
const TANK_Y: float = 1.32
const AT: Array[Vector2] = [Vector2(-52, 24), Vector2(-50, -11), Vector2(-64, 4), Vector2(-67, 28), Vector2(-63, -27), Vector2(-79, 3)]
const R: Array[float] = [3.0, 3.0, 3.2, 3.6, 3.6, 4.2]
const HIGH: float = 0.95            # the upper gardens' walls
const LOW: float = 0.42             # the lower ones and the ditches: Lumi hovers over these
## The ditches from one garden leave it well apart, so that each gate has its own place to stand.
const BENDS: Dictionary = {3: Vector2(-58, 31), 4: Vector2(-66, 17.5), 6: Vector2(-66, -8), 7: Vector2(-55.5, -19)}
const DITCH_Y: float = 0.28         # the water in a ditch
const DITCH_HALF: float = 0.42
const FLUME_HALF: float = 0.4
const RUN: float = 4.5              # metres a second
const FILL_S: float = 7.0
const SLIDE_S: float = 1.5
const GROW_S: float = 6.0
const LIFT: float = 0.95            # how far a gate is raised
const USE_M: float = 2.7
const KINDS: int = 6                # palm, palm, agave, aloe, reeds, flowers
const DRY := Color(1.4, 1.12, 0.78)

var _uses: Array[Node3D] = []
var _gate_xf: Array[Transform3D] = []
var _slid := PackedFloat32Array()   # 0 shut .. 1 raised
var _plates: MultiMesh
var _wheels: MultiMesh
var _runs: Array[Dictionary] = []   # the water in each channel, then each garden's overflow (_add_run)
var _pools: Array[Node3D] = []
var _fill := PackedFloat32Array()
var _grown := PackedFloat32Array()
var _greens: Array[MeshInstance3D] = []
var _plants: Array[MultiMesh] = []
var _spots: Array = []              # per kind: [garden, Transform3D, delay 0..1]
var _task: int = -1


func base() -> int:
	return 2


func parts() -> int:
	return Rules.GARDENS


func plan() -> void:
	var f: Transform3D = site_xf()
	for i: int in AT.size():
		keep_free("garden%d" % i, f * _here(AT[i]), Vector2.ONE * (R[i] + 3.0))
	keep_free("tank", f * _here(TANK), Vector2.ONE * 4.0)
	_keep_line("head", DOME, TANK)
	for g: int in Rules.GATES:
		var way: PackedVector2Array = _way(g)
		for i: int in way.size() - 1:
			_keep_line("way%d_%d" % [g, i], way[i], way[i + 1])


func _keep_line(key: String, a: Vector2, b: Vector2) -> void:
	keep_free(key, site_xf() * _here((a + b) * 0.5, b - a), Vector2(1.8, a.distance_to(b) * 0.5))


# --- State -----------------------------------------------------------------------------------------

func gates() -> int:
	return int(state().get("gates", Rules.START))


func full() -> int:
	return int(state().get("full", 0))


## The shortest ways are worked out (on a thread, about a second after the first build).
func _knows() -> bool:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return Rules.is_ready()


func target() -> Variant:
	if is_done():
		return null
	var next: int = Rules.next_gate(gates(), full()) if _knows() else 0
	if next < 0:  # the last one is filling: go and see it
		var last: int = Rules.filling(gates(), full())
		for i: int in Rules.GARDENS:
			if last & (1 << i):
				return site_xf() * _here(AT[i] + (TANK - AT[i]).normalized() * (R[i] + 1.5)).origin
		return site_xf() * _here(TANK).origin
	return site_xf() * _stand(next).origin


## Not while water is on its way to a garden: let it fill first.
func wants_press() -> bool:
	return not is_done() and _knows() and Rules.settle(gates(), full()) == full()


func finish_all() -> void:
	state()["full"] = Rules.ALL_FULL
	state()["gates"] = 255
	super()


func _words(g: int) -> String:
	return (tr("%s   lower the gate") if gates() & (1 << g) else tr("%s   raise the gate")) % "E"


func _press(g: int) -> void:
	state()["gates"] = gates() ^ (1 << g)
	Audio.play_at("servo", _uses[g].global_position, 0.62, -7.0)
	Audio.play_at("squeak", _uses[g].global_position, 0.6, -15.0)
	set_process(true)


## WREN's lines, each once. `n`: 1 the first, 2 the second, 3 the third.
func _tell(n: int, text: String) -> void:
	if int(state().get("said", 0)) < n:
		state()["said"] = n
		say(text)


func tend(lumi: Vector3) -> void:
	if int(state().get("said", 0)) < 1 and lumi.distance_to(site_xf() * _here(TANK).origin) < 34.0:
		_tell(1, tr("Six dry gardens, one spring. It can't fill them all at once. Try the gates."))


# --- Putting it there -------------------------------------------------------------------------------

func _ready() -> void:
	set_process(false)


func build() -> void:
	if _task < 0 and not Rules.is_ready():
		_task = WorkerThreadPool.add_task(Rules.make_steps, false, "the dry gardens' shortest ways")
	state()["gates"] = gates()
	state()["full"] = full()
	set_count(maxi(count(), _bits(full())))
	_slid.resize(Rules.GATES)
	_fill.resize(Rules.GARDENS)
	_grown.resize(Rules.GARDENS)
	for i: int in Rules.GARDENS:
		_fill[i] = 1.0 if full() & (1 << i) else 0.0
		_grown[i] = _fill[i]
	for g: int in Rules.GATES:
		_slid[g] = 1.0 if gates() & (1 << g) else 0.0
		_gate_xf.append(_gate_at(g))
		_uses.append(use_at(site_xf() * _stand(g), _words.bind(g), _press.bind(g), USE_M))
	_stones()
	_steel()
	_waters()
	_gardens()
	_walls()
	_flow_on(1000.0)  # the water already runs where it ran
	for i: int in Rules.GARDENS:
		_show_garden(i)
	set_process(true)


func clear() -> void:
	set_process(false)
	super()
	for list: Array in [_uses, _gate_xf, _runs, _pools, _greens, _plants, _spots]:
		list.clear()
	_plates = null
	_wheels = null


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func _bits(mask: int) -> int:
	var n: int = 0
	while mask > 0:
		n += mask & 1
		mask >>= 1
	return n


# --- Running ---------------------------------------------------------------------------------------

## Only while a gate, the water or a garden moves.
func _process(delta: float) -> void:
	var busy: bool = false
	for g: int in Rules.GATES:
		var want: float = 1.0 if gates() & (1 << g) else 0.0
		if _slid[g] != want:
			busy = true
			_slid[g] = move_toward(_slid[g], want, delta / SLIDE_S)
			_show_gate(g)
			if _slid[g] == want:
				Audio.play_at("clank", _uses[g].global_position, 0.8, -9.0)
	busy = _flow_on(delta) or busy
	for i: int in Rules.GARDENS:
		if full() & (1 << i) and _grown[i] < 1.0:
			busy = true
			_grown[i] = minf(_grown[i] + delta / GROW_S, 1.0)
			_show_garden(i)
	set_process(busy)


## The water moves on by `delta` seconds. True while it still does.
func _flow_on(delta: float) -> bool:
	var busy: bool = false
	var open: int = 0
	for g: int in Rules.GATES:
		open |= (1 << g) if _slid[g] > 0.5 else 0
	var water: PackedFloat32Array = Rules.flow(open, full())
	var gets := PackedFloat32Array()
	gets.resize(Rules.GARDENS)
	for g: int in Rules.GATES:
		var to: float = Rules.reach(g, water[g], full())
		busy = _run_on(_runs[g], to, delta) or busy
		if to > 0.999 and float(_runs[g]["front"]) >= float(_runs[g]["len"]):
			gets[Rules.TO[g]] += water[g]
	for i: int in Rules.GARDENS:
		var on: bool = false  # it hands its water on
		for g: int in Rules.GATES:
			on = on or (Rules.FROM[g] == i and open & (1 << g) != 0)
		if not full() & (1 << i) and gets[i] > 0.0 and delta < 100.0:
			busy = true
			_fill[i] = minf(_fill[i] + delta / FILL_S, 1.0)
			_show_pool(i)
			if _fill[i] >= 1.0:
				_filled(i)
		var over: bool = full() & (1 << i) != 0 and gets[i] > 0.0 and not on
		busy = _run_on(_runs[Rules.GATES + i], 1.0 if over else 0.0, delta) or busy
	return busy


func _run_on(run: Dictionary, to: float, delta: float) -> bool:
	var level: float = run["level"]
	var front: float = run["front"]
	var goal: float = to * float(run["len"])
	if to > 0.0:
		if level <= 0.0:
			front = 0.0
		level = move_toward(level, 1.0, delta * 2.0)
		front = move_toward(front, goal, delta * RUN)
	else:
		level = move_toward(level, 0.0, delta * 0.8)
	if level == float(run["level"]) and front == float(run["front"]):
		return false
	run["level"] = level
	run["front"] = front
	var m: ShaderMaterial = run["mat"]
	m.set_shader_parameter("level", level)
	m.set_shader_parameter("front", front if front < float(run["len"]) or bool(run["soaks"]) else 1000.0)
	(run["node"] as Node3D).visible = level > 0.0
	return true


func _filled(i: int) -> void:
	state()["full"] = full() | (1 << i)
	var n: int = _bits(full())
	_trunks(i)
	did_part(n, site_xf() * _here(AT[i], Vector2.DOWN, _rim(i) + 0.6).origin, tr("The gardens are green again."))
	if n == Rules.GARDENS:
		_tell(3, tr("All six. The ditches are wet through now, so open what you like."))
	elif n == 1:
		_tell(2, tr("That one is full, and it stays full. Now send the water on."))


# --- Where things are (base frame, metres) -----------------------------------------------------------

## A frame at p, +Z towards `front`.
static func _here(p: Vector2, front: Vector2 = Vector2.DOWN, y: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(front.x, front.y)), Vector3(p.x, y, p.y))


static func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _rim(i: int) -> float:
	return HIGH if i < 3 else LOW


## The still water: this far from a garden's middle, and this high when it is full.
static func _pool_r(i: int) -> float:
	return R[i] * 0.6


static func _pool_y(i: int) -> float:
	return HIGH - 0.14 if i < 3 else 0.2


## The channel behind a gate: from the tank or the garden it leaves, to the water's edge of the next.
static func _way(g: int) -> PackedVector2Array:
	var from: int = Rules.FROM[g]
	var a: Vector2 = TANK if from < 0 else AT[from]
	var b: Vector2 = AT[Rules.TO[g]]
	var out := PackedVector2Array()
	var mid: Vector2 = BENDS.get(g, b)
	out.append(a + (mid - a).normalized() * (TANK_R - 0.25 if from < 0 else _pool_r(from) - 0.1))
	if BENDS.has(g):
		out.append(mid)
	out.append(b + ((mid if BENDS.has(g) else a) - b).normalized() * (_pool_r(Rules.TO[g]) - 0.05))
	return out


static func _gate_at(g: int) -> Transform3D:
	var from: int = Rules.FROM[g]
	var a: Vector2 = TANK if from < 0 else AT[from]
	var way: PackedVector2Array = _way(g)
	var d: Vector2 = (way[1] - way[0]).normalized()
	return _here(a + d * (3.6 if from < 0 else R[from] - 0.22), d, 1.1 if from < 0 else HIGH - 0.3)


## Where Lumi stands to turn it: beside the channel, just past the gate.
static func _stand(g: int) -> Transform3D:
	var f: Transform3D = _gate_at(g)
	var p: Vector3 = f * Vector3(0.0 if Rules.FROM[g] >= 0 else 1.0, 0.0, 1.1 if Rules.FROM[g] >= 0 else 0.0)
	return Transform3D(f.basis, Vector3(p.x, 0.0, p.z))


## Directions (radians) in which something crosses a garden's wall, and where its overflow goes.
static func _mouths(i: int) -> Array[float]:
	var out: Array[float] = []
	for g: int in Rules.GATES:
		var way: PackedVector2Array = _way(g)
		if Rules.TO[g] == i:
			out.append((way[way.size() - 2] - AT[i]).angle())
		if Rules.FROM[g] == i:
			out.append((way[1] - AT[i]).angle())
	return out


## The middle of the widest stretch of wall that nothing crosses.
static func _over_at(i: int) -> float:
	var m: Array[float] = _mouths(i)
	m.sort()
	var best: float = 0.0
	var at: float = 0.0
	for k: int in m.size():
		var gap: float = m[k + 1] - m[k] if k + 1 < m.size() else m[0] + TAU - m[k]
		if gap > best:
			best = gap
			at = m[k] + gap * 0.5
	return at


static func _off_line(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Metres to the nearest channel or gate stand (garden walls not counted).
static func _off_ways(p: Vector2) -> float:
	var best: float = _off_line(p, DOME, TANK)
	for g: int in Rules.GATES:
		var way: PackedVector2Array = _way(g)
		for k: int in way.size() - 1:
			best = minf(best, _off_line(p, way[k], way[k + 1]))
		var s: Vector3 = _stand(g).origin
		best = minf(best, p.distance_to(Vector2(s.x, s.z)) - 0.8)
	return best


# --- Stone: the garden walls and the ditches ----------------------------------------------------------

func _stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5210
	var b := OchreProps.Batch.new()
	var rock: Material = OchreSites.mat("sandstone")
	var block := func(xf: Transform3D, size: Vector3) -> void:
		b.add(OchreProps.cut_stone(rng.randi() % 4), xf * Transform3D(Basis.from_scale(size), Vector3.ZERO), rock,
			OchreSites.SANDSTONE[rng.randi() % OchreSites.SANDSTONE.size()].darkened(rng.randf_range(0.0, 0.16)))
	for i: int in Rules.GARDENS:
		var mouths: Array[float] = _mouths(i)
		var over: float = _over_at(i)
		var n: int = int(TAU * R[i] / 0.92)
		var courses: int = 2 if i < 3 else 1
		for c: int in courses:
			for k: int in n:
				var a: float = TAU * (k + 0.5 * c) / n
				var top: float = _rim(i) * (c + 1) / courses
				var near: float = INF
				for m: float in mouths:
					near = minf(near, absf(angle_difference(a, m)) * R[i])
				if c == courses - 1:
					if near < 0.72:
						top = (_pool_y(i) - 0.09) if i < 3 else 0.1
					elif absf(angle_difference(a, over)) * R[i] < 0.5:
						top = _pool_y(i) - 0.02
				var foot: float = _rim(i) * c / courses if c > 0 else -0.3
				if top - foot < 0.08:
					continue
				var d := Vector2.from_angle(a)
				var xf: Transform3D = _here(AT[i] + d * (R[i] - 0.22), d.rotated(PI * 0.5), foot) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.025, 0.025)), Vector3.ZERO)
				block.call(xf, Vector3(0.46 + rng.randf_range(0.0, 0.05), top - foot, TAU * R[i] / n - 0.01))
	for g: int in range(3, Rules.GATES):
		var way: PackedVector2Array = _way(g)
		var skip: float = R[Rules.FROM[g]] - _pool_r(Rules.FROM[g]) + 0.1  # inside the wall it comes from
		for k: int in way.size() - 1:
			var d: Vector2 = (way[k + 1] - way[k]).normalized()
			var len_m: float = way[k].distance_to(way[k + 1])
			for side: float in [-1.0, 1.0]:
				# In a bend the inner side is shorter and the outer one longer.
				var at: float = skip if k == 0 else _corner(way, k) * side * (DITCH_HALF + 0.17)
				var to: float = len_m - (_corner(way, k + 1) * side * (DITCH_HALF + 0.17) if k < way.size() - 2 else 0.0)
				while at < to - 0.05:
					var l: float = rng.randf_range(0.9, 1.5)
					l = to - at if to - at - l < 0.5 else l
					var p: Vector2 = way[k] + d * (at + l * 0.5) + d.rotated(PI * 0.5) * side * (DITCH_HALF + 0.17)
					block.call(_here(p, d, -0.3) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), Vector3.ZERO), Vector3(rng.randf_range(0.3, 0.37), LOW + 0.3 - rng.randf_range(0.0, 0.05), l - 0.02))
					at += l
	b.flush(self, true, 420.0)[0].global_transform = site_xf()
	_earth()


## The beds of the ditches and the gardens' own soil and basins: one mesh of dry earth.
func _earth() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var soil := Color(0.4, 0.26, 0.17)
	var silt := Color(0.62, 0.47, 0.33)
	for i: int in Rules.GARDENS:
		var top: float = _pool_y(i) + (0.05 if i < 3 else 0.03)
		var rings: Array = [[0.0, _pool_y(i) - (0.5 if i < 3 else 0.14), silt], [_pool_r(i) - 0.25, _pool_y(i) - (0.45 if i < 3 else 0.12), silt], [_pool_r(i) + 0.05, top - 0.02, silt], [_pool_r(i) + 0.3, top, soil], [R[i] - 0.3, top - 0.02, soil]]
		for k: int in rings.size() - 1:
			_ring(st, AT[i], rings[k], rings[k + 1])
	_ring(st, TANK, [0.0, TANK_Y - 0.5, silt], [TANK_R, TANK_Y - 0.5, silt])
	for g: int in range(3, Rules.GATES):
		var way: PackedVector2Array = _way(g)
		var from: int = Rules.FROM[g]
		var out: float = R[from] - _pool_r(from) + 0.3
		var d: Vector2 = (way[1] - way[0]).normalized()
		_strip(st, way[0], way[0] + d * out, _pool_y(from) - 0.06, _pool_y(from) - 0.08, DITCH_HALF, silt)
		for k: int in way.size() - 1:
			_strip(st, way[k] + (d * out if k == 0 else Vector2.ZERO), way[k + 1], DITCH_Y - 0.13, DITCH_Y - 0.13, DITCH_HALF + 0.05, silt, 0.0, _corner(way, k), _corner(way, k + 1))
	st.generate_normals()
	var m: StandardMaterial3D = (AssetLib.pbr_material("mud_cracked_dry_03", 0.4, Color(1.0, 1.0, 1.0), true) as StandardMaterial3D).duplicate()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st.commit(), m)


static func _ring(st: SurfaceTool, at: Vector2, a: Array, b: Array) -> void:
	var n: int = 28
	for k: int in n:
		var d0 := Vector2.from_angle(TAU * k / n)
		var d1 := Vector2.from_angle(TAU * (k + 1) / n)
		_quad(st, [_v3(at + d0 * float(a[0]), a[1]), _v3(at + d1 * float(a[0]), a[1]), _v3(at + d1 * float(b[0]), b[1]), _v3(at + d0 * float(b[0]), b[1])],
			[Vector2(float(a[0]) / float(b[0]), 0), Vector2(float(a[0]) / float(b[0]), 0), Vector2(1, 0), Vector2(1, 0)], [a[2], a[2], b[2], b[2]])


## The tangent of half the turn at a bend of a channel (0 at its ends).
static func _corner(way: PackedVector2Array, k: int) -> float:
	if k < 1 or k > way.size() - 2:
		return 0.0
	return tan((way[k] - way[k - 1]).angle_to(way[k + 1] - way[k]) * 0.5)


## A flat band from a to b, `half` to each side. UV.x across it, UV.y the metres from v0 on.
## `ca`, `cb`: its ends are cut for a bend there (_corner).
static func _strip(st: SurfaceTool, a: Vector2, b: Vector2, ya: float, yb: float, half: float, col: Color, v0: float = 0.0, ca: float = 0.0, cb: float = 0.0) -> float:
	var d: Vector2 = (b - a).normalized() * half
	var s: Vector2 = d.rotated(PI * 0.5)
	var sa: Vector2 = s + d * ca
	var sb: Vector2 = s - d * cb
	var v1: float = v0 + _v3(a, ya).distance_to(_v3(b, yb))
	_quad(st, [_v3(a - sa, ya), _v3(a + sa, ya), _v3(b + sb, yb), _v3(b - sb, yb)], [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)], [col, col, col, col])
	return v1


static func _quad(st: SurfaceTool, p: Array, uv: Array, col: Array) -> void:
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		var n: Vector3 = ((p[t[1]] as Vector3) - (p[t[0]] as Vector3)).cross((p[t[2]] as Vector3) - (p[t[0]] as Vector3))
		if n.length_squared() < 1e-9:
			continue
		for k: int in (t if n.y < 0.0 else [t[0], t[2], t[1]]):  # clockwise from above is the front
			st.set_color(col[k])
			st.set_uv(uv[k])
			st.add_vertex(p[k])


func _mesh(mesh: Mesh, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = 420.0
	put(mi, site_xf())
	return mi


# --- Steel: the flumes, the tank and the gates ----------------------------------------------------------

func _steel() -> void:
	var works: MeshInstance3D = kit(10, func(b: KitMesh.Builder) -> void:
		var end: Vector2 = TANK + (DOME - TANK).normalized() * (TANK_R - 0.3)
		_flume(b, DOME, end, 2.3, 2.12)
		b.box("dark_steel", Vector3(1.3, 1.0, 0.5), _here(DOME, end - DOME, 2.35), 0.05)
		b.cyl("dark_steel", TANK_R + 0.25, 0.3, KitMesh.xf(_v3(TANK, 0.0)), 0.05, 20)
		b.add("paint:#8f7a5c", KitMesh.lathe(PackedVector3Array([Vector3(TANK_R - 0.08, TANK_Y - 0.55, 1), Vector3(TANK_R - 0.08, TANK_Y + 0.24, 1), Vector3(TANK_R + 0.06, TANK_Y + 0.24, 1), Vector3(TANK_R + 0.06, 0.1, 1)]), 24), KitMesh.xf(_v3(TANK, 0.0)))
		for y: float in [0.45, 0.95, TANK_Y + 0.2]:
			b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(TANK_R + 0.05, y - 0.05, 1), Vector3(TANK_R + 0.13, y - 0.04, 1), Vector3(TANK_R + 0.13, y + 0.04, 1), Vector3(TANK_R + 0.05, y + 0.05, 1)]), 24), KitMesh.xf(_v3(TANK, 0.0)))
		for g: int in 3:
			var way: PackedVector2Array = _way(g)
			var to: int = Rules.TO[g]
			_flume(b, way[0] + (way[1] - way[0]).normalized() * 0.25, way[1] - (way[1] - way[0]).normalized() * 0.1, TANK_Y - 0.02, HIGH + 0.18, R[to] - _pool_r(to) + 0.2)
		for g: int in Rules.GATES:
			_gate_frame(b, _gate_at(g), g >= 3))
	works.visibility_range_end = 420.0
	put(works, site_xf())
	var plate: MeshInstance3D = kit(11, func(b: KitMesh.Builder) -> void:
		b.box("paint:#d99a1c", Vector3(0.84, 0.62, 0.05), KitMesh.xf(Vector3(0, 0.31, 0)), 0.012)
		b.box("dark_steel", Vector3(0.84, 0.07, 0.09), KitMesh.xf(Vector3(0, 0.04, 0)), 0.012)
		b.box("dark_steel", Vector3(0.84, 0.07, 0.09), KitMesh.xf(Vector3(0, 0.58, 0)), 0.012)
		b.box("dark_steel", Vector3(0.07, 0.5, 0.08), KitMesh.xf(Vector3(0, 0.31, 0)), 0.01)
		b.rod("steel", Vector3(0, 0.6, 0), Vector3(0, 1.72, 0), 0.028))
	_plates = _many(plate)
	var wheel: MeshInstance3D = kit(12, func(b: KitMesh.Builder) -> void:
		var hoop := PackedVector3Array()
		for k: int in 17:
			hoop.append(Vector3(cos(TAU * k / 16.0) * 0.3, 0, sin(TAU * k / 16.0) * 0.3))
		b.tube("paint:accent", hoop, 0.03, 6)
		for k: int in 2:
			var d := Vector3(cos(PI * 0.5 * k), 0, sin(PI * 0.5 * k)) * 0.3
			b.rod("paint:accent", -d, d, 0.02, 6)
		b.cyl("dark_steel", 0.07, 0.12, KitMesh.xf(Vector3.ZERO), 0.015, 10))
	_wheels = _many(wheel)
	for g: int in Rules.GATES:
		_show_gate(g)


## One of the eight gates' moving pieces, drawn eight times at once.
func _many(one: MeshInstance3D) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = one.mesh
	for s: int in one.mesh.get_surface_count():
		if one.get_surface_override_material(s) != null:
			one.mesh.surface_set_material(s, one.get_surface_override_material(s))
	mm.instance_count = Rules.GATES
	mm.custom_aabb = AABB(Vector3(-85, -1, -35), Vector3(50, 5, 70))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = one.material_override
	mi.visibility_range_end = 420.0
	put(mi, site_xf())
	one.free()
	return mm


func _show_gate(g: int) -> void:
	var k: float = smoothstep(0.0, 1.0, _slid[g])
	_plates.set_instance_transform(g, _gate_xf[g] * Transform3D(Basis(), Vector3(0, k * LIFT, 0)))
	_wheels.set_instance_transform(g, _gate_xf[g] * Transform3D(Basis(Vector3.UP, k * TAU * 1.5), Vector3(0, 1.74, 0)))


## An open steel trough from a (water at height ya) to b, on trestles. `free`: its last metres hang over the garden.
static func _flume(b: KitMesh.Builder, from: Vector2, to: Vector2, ya: float, yb: float, free: float = 0.8) -> void:
	var a: Vector3 = _v3(from, ya)
	var c: Vector3 = _v3(to, yb)
	var z: Vector3 = (c - a).normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	var bs := Basis(x, z.cross(x), z)
	var l: float = a.distance_to(c)
	b.box("paint:#8f7a5c", Vector3(FLUME_HALF * 2.0 + 0.1, 0.05, l), Transform3D(bs, (a + c) * 0.5 + bs.y * -0.16), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box("paint:#8f7a5c", Vector3(0.05, 0.36, l), Transform3D(bs, (a + c) * 0.5 + bs.y * 0.02 + bs.x * s * (FLUME_HALF + 0.03)), 0.01)
		b.box("dark_steel", Vector3(0.1, 0.05, l), Transform3D(bs, (a + c) * 0.5 + bs.y * 0.21 + bs.x * s * (FLUME_HALF + 0.05)), 0.01)
	var n: int = maxi(int(l / 1.5), 2)
	for k: int in n + 1:
		var p: Vector3 = a.lerp(c, (k + 0.15) / (n + 0.3))
		b.box("dark_steel", Vector3(FLUME_HALF * 2.0 + 0.22, 0.07, 0.08), Transform3D(bs, p + bs.y * -0.2), 0.01)
		for s: float in [-1.0, 1.0]:
			b.box("dark_steel", Vector3(0.05, 0.4, 0.08), Transform3D(bs, p + bs.x * s * (FLUME_HALF + 0.09)), 0.01)
	var legs: int = maxi(int((l - free - 1.2) / 3.0), 1)
	for k: int in legs + 1:
		var p: Vector3 = a.lerp(c, lerpf(1.2, l - free, float(k) / legs) / l)
		var foot := Vector3(p.x, 0.0, p.z)
		for s: float in [-1.0, 1.0]:
			b.rod("dark_steel", foot + x * s * (FLUME_HALF + 0.3) + Vector3(0, -0.2, 0), p + x * s * (FLUME_HALF - 0.02) + Vector3(0, -0.2, 0), 0.05, 8)
			b.box("concrete", Vector3(0.36, 0.34, 0.36), Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), foot + x * s * (FLUME_HALF + 0.3) + Vector3(0, -0.06, 0)), 0.03)
		if p.y > 0.9:
			b.rod("dark_steel", foot + x * (FLUME_HALF + 0.2) + Vector3(0, 0.3, 0), p + x * -(FLUME_HALF) + Vector3(0, -0.28, 0), 0.028, 6)


## Two posts, a head beam with the screw's nut, and the sill. In the wall of a garden, or over a flume.
static func _gate_frame(b: KitMesh.Builder, f: Transform3D, in_wall: bool) -> void:
	for s: float in [-1.0, 1.0]:
		var foot: float = -f.origin.y - 0.2 if in_wall else -0.35
		b.box("paint:#a58f6b", Vector3(0.12, 1.64 - foot, 0.16), f * KitMesh.xf(Vector3(s * 0.5, (1.64 + foot) * 0.5, 0)), 0.015)
		if not in_wall:
			b.rod("dark_steel", f * Vector3(s * 0.5, -0.1, 0), f * Vector3(s * 0.85, -f.origin.y - 0.15, 0), 0.05, 8)
	b.box("paint:accent", Vector3(1.16, 0.14, 0.2), f * KitMesh.xf(Vector3(0, 1.62, 0)), 0.02)
	b.cyl("dark_steel", 0.08, 0.14, f * KitMesh.xf(Vector3(0, 1.74 - 0.06, 0)), 0.015, 10)


# --- Water ------------------------------------------------------------------------------------------

func _waters() -> void:
	for g: int in Rules.GATES:
		var st: SurfaceTool = _water_begin()
		var way: PackedVector2Array = _way(g)
		var to: int = Rules.TO[g]
		var end: float = _pool_y(to) - 0.02
		var v: float = 0.0
		var last: Vector2 = way[way.size() - 1]
		var into: Vector2 = (last - way[way.size() - 2]).normalized()
		if g < 3:
			v = _strip(st, way[0], last, TANK_Y - 0.01, HIGH + 0.18, FLUME_HALF, Color.BLACK)
			v = _strip(st, last, last + into * 0.22, HIGH + 0.18, end, FLUME_HALF - 0.04, Color.RED, v)
		else:
			var from: int = Rules.FROM[g]
			var d: Vector2 = (way[1] - way[0]).normalized()
			var lip: Vector2 = way[0] + d * (R[from] - _pool_r(from) + 0.22)
			v = _strip(st, way[0], lip, _pool_y(from), _pool_y(from) - 0.02, DITCH_HALF - 0.02, Color.BLACK)
			v = _strip(st, lip, lip + d * 0.3, _pool_y(from) - 0.02, DITCH_Y, DITCH_HALF - 0.04, Color.RED, v)
			for k: int in way.size() - 1:
				v = _strip(st, way[k] if k > 0 else lip + d * 0.3, way[k + 1], DITCH_Y, DITCH_Y, DITCH_HALF, Color.BLACK, v, _corner(way, k), _corner(way, k + 1))
			v = _strip(st, last, last + into * 0.16, DITCH_Y, end, DITCH_HALF - 0.04, Color.RED, v)
		_add_run(st, v)
	for i: int in Rules.GARDENS:
		var st: SurfaceTool = _water_begin()
		var d := Vector2.from_angle(_over_at(i))
		var a: Vector2 = AT[i] + d * (_pool_r(i) - 0.1)
		var lip: Vector2 = AT[i] + d * (R[i] + 0.03)
		var v: float = _strip(st, a, lip, _pool_y(i) + 0.07, _pool_y(i) + 0.05, 0.3, Color.BLACK)
		v = _strip(st, lip, lip + d * 0.2, _pool_y(i) + 0.05, 0.07, 0.28, Color.RED, v)
		v = _strip(st, lip + d * 0.2, lip + d * 2.0, 0.07, 0.05, 0.42, Color.BLACK, v)
		_add_run(st, v, true)
	var head: SurfaceTool = _water_begin()  # the spring's own flume and the tank: they always run
	var end_: Vector2 = TANK + (DOME - TANK).normalized() * (TANK_R - 0.3)
	var v_: float = _strip(head, DOME, end_, 2.29, 2.11, FLUME_HALF, Color.BLACK)
	_strip(head, end_, end_ + (TANK - DOME).normalized() * 0.35, 2.11, TANK_Y, FLUME_HALF - 0.04, Color.RED, v_)
	_ring(head, TANK, [0.0, TANK_Y, Color.GREEN], [TANK_R - 0.05, TANK_Y, Color.GREEN])
	_mesh(head.commit(), _water_mat())
	for i: int in Rules.GARDENS:
		var pool: SurfaceTool = _water_begin()
		_ring(pool, Vector2.ZERO, [0.0, 0.0, Color.GREEN], [1.0, 0.0, Color.GREEN])
		var mi: MeshInstance3D = _mesh(pool.commit(), _water_mat())
		_pools.append(mi)
		_show_pool(i)


static func _water_begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	return st


static func _water_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	var oa: Color = OchreSites._pal("oasis", Color(0.1, 0.55, 0.54))
	m.set_shader_parameter("deep", Vector3(oa.r, oa.g, oa.b) * 0.38)
	m.set_shader_parameter("shallow", Vector3(oa.r, oa.g, oa.b) * 0.95 + Vector3(0.06, 0.07, 0.07))
	return m


## `soaks`: it ends in the sand.
func _add_run(st: SurfaceTool, len_m: float, soaks: bool = false) -> void:
	var m: ShaderMaterial = _water_mat()
	m.set_shader_parameter("level", 0.0)
	m.set_shader_parameter("front", 0.0)
	var mi: MeshInstance3D = _mesh(st.commit(), m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_runs.append({"mat": m, "node": mi, "len": len_m, "front": 0.0, "level": 0.0, "soaks": soaks})


## The basin narrows a little towards its bottom.
func _show_pool(i: int) -> void:
	var depth: float = 0.42 if i < 3 else 0.11
	var k: float = smoothstep(0.0, 1.0, _fill[i])
	var wide: float = _pool_r(i) + lerpf(-0.24, 0.02, k)
	_pools[i].visible = k > 0.0
	_pools[i].global_transform = site_xf() * Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), _v3(AT[i], _pool_y(i) - depth * (1.0 - k)))


# --- What grows --------------------------------------------------------------------------------------

func _gardens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5230
	for k: int in KINDS:
		_spots.append([])
	for i: int in Rules.GARDENS:
		var pool: float = _pool_r(i)
		var lift: float = _pool_y(i)
		var over: float = _over_at(i)
		for k: int in int(R[i] * 7.0):  # reeds at the water's edge
			_spot(4, i, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(pool - 0.12, pool + 0.3), lift - 0.04, rng.randf_range(0.75, 1.25), 0.5, rng)
		for k: int in int(R[i] * 3.2):  # and on the soil inside the wall
			_spot([2, 3, 3, 5, 5][k % 5], i, Vector2.from_angle(TAU * k / int(R[i] * 3.2) + rng.randf_range(-0.2, 0.2)) * rng.randf_range(pool + 0.42, R[i] - 0.62), lift, rng.randf_range(0.6, 0.85), 0.6, rng)
		for k: int in int(R[i] * 16.0):  # then the ground outside
			var d := Vector2.from_angle(rng.randf() * TAU)
			_spot([5, 4, 5, 3, 5, 2, 5][k % 7], i, d * (R[i] + 0.35 + 2.6 * rng.randf() * rng.randf()), -0.03, rng.randf_range(0.7, 1.15), 0.75, rng)
		var palms: int = 0
		for turn: int in 24:
			var d := Vector2.from_angle(over + 0.75 + turn * TAU * 0.382)
			var p: Vector2 = d * (R[i] + 1.15)
			if palms < (3 if i > 2 else 2) and _off_ways(AT[i] + p) > 1.9 and absf(angle_difference(d.angle(), over)) > 0.35:
				_spot(palms % 2, i, p, -0.08, rng.randf_range(0.6, 0.85), 0.0, rng)
				palms += 1
	var meshes: Array[ArrayMesh] = [OchreProps.palm(1), OchreProps.palm(2), OchreProps.agave(1), OchreProps.aloe(1), _reeds(), _flowers()]
	for k: int in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[k]
		mm.instance_count = (_spots[k] as Array).size()
		mm.custom_aabb = AABB(Vector3(-90, -1, -38), Vector3(60, 14, 76))
		_plants.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 420.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k < 4 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		put(mi, site_xf())
	for i: int in Rules.GARDENS:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		_blot(st, R[i], 5240 + i)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = AssetLib.tex("leafy_grass", "diff")
		m.uv1_scale = Vector3.ONE * 0.45
		m.roughness = 0.95
		var mi: MeshInstance3D = _mesh(st.commit(), m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.global_transform = site_xf() * _here(AT[i], Vector2.DOWN, 0.045)
		_greens.append(mi)


## `off`: from the garden's middle. `clear`: this far from any channel, or it is not planted.
func _spot(kind: int, garden: int, off: Vector2, y: float, size: float, clear_m: float, rng: RandomNumberGenerator) -> void:
	var yaw: float = rng.randf() * TAU
	var late: float = rng.randf()
	if _off_ways(AT[garden] + off) < clear_m:
		return
	if off.length() > R[garden] and absf(angle_difference(off.angle(), _over_at(garden))) * off.length() < 0.6:
		return
	(_spots[kind] as Array).append([garden, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), _v3(AT[garden] + off, y)), late])


## Grass over the ground round a garden, thinning out.
static func _blot(st: SurfaceTool, r: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var n: int = 40
	var far := PackedFloat32Array()
	for k: int in n:
		far.append(r + 2.0 + rng.randf_range(-0.5, 0.9))
	var green := Color(0.5, 0.68, 0.3, 1.0)
	for k: int in n:
		var d0 := Vector2.from_angle(TAU * k / n)
		var d1 := Vector2.from_angle(TAU * (k + 1) / n)
		var f0: float = far[k]
		var f1: float = far[(k + 1) % n]
		for band: Array in [[0.0, 0.55, 1.0, 0.9], [0.55, 1.0, 0.9, 0.0]]:
			var p: Array = []
			var c: Array = []
			var uv: Array = []
			for q: Array in [[d0, f0, 0], [d1, f1, 0], [d1, f1, 1], [d0, f0, 1]]:
				var at: Vector2 = (q[0] as Vector2) * lerpf(r - 0.4, float(q[1]), float(band[q[2]]))
				p.append(_v3(at, 0.0))
				uv.append(at)
				c.append(Color(green, float(band[2 + int(q[2])])))
			_quad(st, p, uv, c)


## A clump of reeds with brown heads.
static func _reeds() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5251
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 11:
		var foot := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
		var h: float = rng.randf_range(0.7, 1.35)
		var lean := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * PI) * 0.022
		var mid: Vector3 = foot + lean * 0.35 + Vector3(0, h * 0.55, 0)
		var tip: Vector3 = foot + lean + Vector3(0, h, 0)
		var c0 := Color(0.3, 0.44, 0.2, 0.0)
		var c1 := Color(0.44, 0.58, 0.26, 0.5)
		for v: Array in [[foot - side, c0], [foot + side, c0], [mid + side, c1], [foot - side, c0], [mid + side, c1], [mid - side, c1], [mid - side, c1], [mid + side, c1], [tip, Color(0.6, 0.66, 0.34, 1.0)]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
		if k % 3 == 0:
			OchreProps.put(st, OchreProps.kcyl(0.028, 0.03, 0.2, 5), Transform3D(Basis(), tip), Color(0.45, 0.28, 0.16, 1.0))
	st.generate_normals()
	st.set_material(OchreProps.foliage_mat())
	return st.commit()


## A low cushion of leaves with small orange, white and violet flowers.
static func _flowers() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5252
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 16:
		var a: float = TAU * k * 0.618
		var d := Vector3(cos(a), 0, sin(a))
		var l: float = rng.randf_range(0.16, 0.32)
		var side := Vector3(-d.z, 0, d.x) * 0.05
		var mid: Vector3 = d * l * 0.6 + Vector3(0, rng.randf_range(0.1, 0.2), 0)
		var tip: Vector3 = d * l * 1.2 + Vector3(0, 0.08, 0)
		for v: Vector3 in [side * 0.4, mid + side, mid - side, mid + side, tip, mid - side]:
			st.set_color(Color(0.36, 0.54, 0.24, 0.1).lerp(Color(0.5, 0.64, 0.3, 0.1), rng.randf() * 0.5))
			st.add_vertex(v)
	var petals: Array[Color] = [Color(0.95, 0.5, 0.2, 0.5), Color(0.96, 0.9, 0.74, 0.5), Color(0.68, 0.46, 0.82, 0.5)]
	for k: int in 9:
		var at := Vector3(rng.randf_range(-0.24, 0.24), rng.randf_range(0.22, 0.36), rng.randf_range(-0.24, 0.24))
		var col: Color = petals[k % 3]
		for p: int in 5:
			var a: float = TAU * p / 5.0
			for v: Vector3 in [Vector3.ZERO, Vector3(cos(a - 0.5), 0.25, sin(a - 0.5)) * 0.06, Vector3(cos(a + 0.5), 0.25, sin(a + 0.5)) * 0.06]:
				st.set_color(col if v != Vector3.ZERO else Color(0.9, 0.72, 0.2, 0.5))
				st.add_vertex(at + v)
	st.generate_normals()
	st.set_material(OchreProps.foliage_mat())
	return st.commit()


## Dry stalks before, each plant in its own time after.
func _show_garden(i: int) -> void:
	for kind: int in KINDS:
		var list: Array = _spots[kind]
		for k: int in list.size():
			var s: Array = list[k]
			if int(s[0]) != i:
				continue
			var g: float = smoothstep(0.0, 1.0, clampf(_grown[i] * 1.8 - float(s[2]) * 0.8, 0.0, 1.0))
			var from: float = 0.001 if kind < 2 or kind == 5 or float(s[2]) > 0.55 else 0.45  # what stands there dry
			_plants[kind].set_instance_transform(k, (s[1] as Transform3D) * Transform3D(Basis.from_scale(Vector3.ONE * lerpf(from, 1.0, g)), Vector3.ZERO))
			_plants[kind].set_instance_color(k, DRY.lerp(Color.WHITE, g))
	_greens[i].visible = _grown[i] > 0.0
	(_greens[i].material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, smoothstep(0.0, 0.7, _grown[i]))


# --- What Lumi bumps into -----------------------------------------------------------------------------

func _walls() -> void:
	var f: Transform3D = site_xf()
	for i: int in Rules.GARDENS:
		_drum(AT[i], R[i], _rim(i), PhysLayers.PROP if i < 3 else PhysLayers.WORLD)
	_drum(TANK, TANK_R + 0.1, TANK_Y + 0.24, PhysLayers.PROP)
	for g: int in Rules.GATES:
		var way: PackedVector2Array = _way(g)
		for k: int in way.size() - 1:
			var d: Vector2 = way[k + 1] - way[k]
			var size := Vector3(DITCH_HALF * 2.0 + 0.66, LOW, d.length())
			if g < 3:
				size = Vector3(FLUME_HALF * 2.0 + 0.3, HIGH + 0.36, d.length() - 1.4)
			var body: StaticBody3D = solid(f * _here((way[k] + way[k + 1]) * 0.5 - (d.normalized() * 0.6 if g < 3 else Vector2.ZERO), d), size)
			if g >= 3:  # as low as a kerb: he hovers over the ditches
				body.collision_layer = PhysLayers.WORLD
		if g < 3:
			solid(f * _here(Vector2(_gate_xf[g].origin.x, _gate_xf[g].origin.z), way[1] - way[0]), Vector3(1.5, 1.5, 0.3))
	for i: int in Rules.GARDENS:
		if full() & (1 << i):
			_trunks(i)


## The palms' trunks, once they stand.
func _trunks(i: int) -> void:
	for s: Array in (_spots[0] as Array) + (_spots[1] as Array):
		if int(s[0]) == i:
			solid(site_xf() * Transform3D(Basis(), (s[1] as Transform3D).origin), Vector3(0.45, 2.6, 0.45))


func _drum(at: Vector2, r: float, h: float, layer: int) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = h + 0.4
	cs.shape = cyl
	cs.position.y = (h - 0.4) * 0.5
	b.add_child(cs)
	put(b, site_xf() * _here(at))
