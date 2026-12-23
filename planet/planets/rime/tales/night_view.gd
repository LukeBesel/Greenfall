extends Node3D
## One board of "The long night" on the ice: its lantern, lenses, beds and blocks of ice, and the light
## between them. It shows what `s` says (night_board.gd); the picture follows a little later: a lens
## swings round, the light runs out along its way, ice takes two seconds to melt.

signal bed_changed(bed: int, lit: bool)
signal went(wall: int)

const Rules := preload("res://planet/planets/rime/tales/night_board.gd")
const Props := preload("res://planet/planets/rime/tales/night_props.gd")
const CELL: float = 3.0
const RUN: float = 42.0        # metres a second the light runs, slow enough to be followed
const MELT_S: float = 2.0
const OPEN_AT: float = 0.6     # so far melted, the light gets through
const FAR_M: float = 9.0       # light that leaves the ice is lost this far behind its edge

var b: Dictionary
var s: Dictionary
var lamp: Node3D
var lenses: Array[Node3D] = []
var stands: Array[Node3D] = []
var beds: Array[Node3D] = []
var walls: Array[Node3D] = []
var lit: Array = []            # the beds the light falls on now
var on: bool = false           # the lantern burns

var _stops: Array = []
var _far: float = 9.0
var _yaw: Array[float] = []    # the lenses as they are seen turned
var _bed_k: Array[float] = []
var _melt: Array[float] = []
var _lamp_k: float = 0.0
var _beams: Dictionary = {}    # key -> {"node", "len", "run", "wait", "fade", "gone"}


static func spot(c: Variant) -> Vector3:
	return Vector3(float(c[0]), 0.0, float(c[1])) * CELL


static func yaw_of(dir: int) -> float:
	var d: Vector2i = Rules.DIRS[dir]
	return atan2(float(d.x), float(d.y))


## stops: the snow walls and the house the light ends at (cells); r_m: the ice's radius.
func setup(board: Dictionary, now: Dictionary, stops: Array, r_m: float) -> void:
	b = board
	s = now
	_stops = stops
	_far = (r_m + FAR_M) / CELL
	lamp = _put(Props.lantern(false), b["lamp"], yaw_of(int(b["lamp"][2])))
	for c: Array in b["stands"]:
		var t: Node3D = Props.turntable()
		# as high as a lens, or Lumi drives up on it and stands where the lens should go
		t.set_meta("solid", [[Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(1.15, 1.2, 1.15)]])
		stands.append(_put(t, c))
		Props._light_quad(t, "Glow", "foot", Vector2(3.4, 3.4), Vector3(0, 0.026, 0)).visible = false
	for i: int in (b["lenses"] as Array).size():
		var l: Dictionary = b["lenses"][i]
		var n: Node3D = Props.splitter() if l.get("prism", false) else Props.lens()
		if Rules.loose(b, i):
			(n.get_node("Stand") as Node3D).visible = false
			_handle(n)
			n.set_meta("solid", [])  # its stand has the collider
		lenses.append(_put(n, l["at"] if l.has("at") else b["stands"][int(l["stand"])]))
		_yaw.append(yaw_of(s["dirs"][i]))
		seat(i)
	for q: Array in b["beds"]:
		beds.append(_put(Props.bed(str(q[2])), q))
		_bed_k.append(0.0)
		Props.set_bed(beds[-1], 0.0)
	for i: int in (b["walls"] as Array).size():
		var w: Array = b["walls"][i]
		var n: Node3D = _put(Props.wall(), w, yaw_of(int(w[2])))
		if (b["stands"] as Array).any(func(c: Array) -> bool: return Rules.cell(c) == Rules.cell(w)):
			(n.get_node("Ice") as Node3D).scale = Vector3(0.72, 1.0, 1.75)  # round the lens that froze in
			(n.get_node("Foot") as Node3D).visible = false
		walls.append(n)
		_melt.append(1.0 if (s["thaw"] as Array).has(i) else 0.0)
		_show_melt(i)
	_scratch()


## Everything as `s` says, at once: for a board that is laid again.
func settle() -> void:
	for i: int in walls.size():
		_melt[i] = 1.0 if (s["thaw"] as Array).has(i) else 0.0
		_show_melt(i)
	_lamp_k = 1.0 if on else 0.0
	Props.set_lantern(lamp, _lamp_k)
	refresh()
	for i: int in beds.size():
		_bed_k[i] = 1.0 if lit.has(i) else 0.0
		Props.set_bed(beds[i], _bed_k[i])
	for i: int in lenses.size():
		seat(i)
		_yaw[i] = yaw_of(s["dirs"][i])
		(lenses[i].get_node("Turn") as Node3D).rotation.y = _yaw[i]
	for key: Array in _beams.keys():
		var e: Dictionary = _beams[key]
		e["wait"] = 0.0
		e["run"] = e["len"]


## Nothing melts any more: what is seen is what counts.
func still() -> bool:
	for i: int in walls.size():
		if (s["thaw"] as Array).has(i) and _melt[i] < OPEN_AT:
			return false
	return true


func light(yes: bool) -> void:
	if on != yes:
		on = yes
		refresh()


## A loose lens stands on its stand again (carried, long_night.gd moves it).
func seat(i: int) -> void:
	if Rules.loose(b, i) and s["at"][i] != Rules.CARRIED:
		lenses[i].transform = Transform3D(Basis(), spot(b["stands"][s["at"][i]]))


func glow(n: Node3D) -> void:
	for it: Node3D in lenses + stands:
		(it.get_node("Glow") as Node3D).visible = it == n


## The light is traced anew. What stays as it was is left alone, the new part runs out from there.
func refresh() -> void:
	var open: Array = (s["thaw"] as Array).filter(func(w: int) -> bool: return _melt[w] >= OPEN_AT)
	var t: Dictionary = Rules.trace(b, s, open) if on else {"beams": [], "lit": [], "lens": {}, "walls": []}
	var keep: Dictionary = {}
	var due: Dictionary = {}  # cell -> seconds until the light is there
	for m: Dictionary in t["beams"]:
		var key: Array = [m["from"], m["to"], m["dir"], m["kind"]]
		var from: Vector2i = m["from"]
		keep[key] = true
		var wait: float = due.get(from, 0.0)
		if not _beams.has(key):
			var len_m: float = _length(m)
			var n: Node3D = Props.beam(m["kind"], 0.0)
			add_child(n)
			n.rotation.y = yaw_of(m["dir"])
			# green keeps to its left and violet to its right, so both are seen where they share a way
			n.position = spot(from) + n.basis.x * {"white": 0.0, "green": 0.13, "violet": -0.13}[m["kind"]]
			_beams[key] = {"node": n, "len": len_m, "run": 0.0, "wait": wait, "fade": 1.0, "gone": false}
			wait += len_m / RUN
		else:
			_beams[key]["gone"] = false
			_beams[key]["fade"] = 1.0
		if not due.has(m["to"]):
			due[m["to"]] = wait
	for key: Array in _beams:
		if not keep.has(key):
			_beams[key]["gone"] = true
	for i: int in lenses.size():
		Props.set_lit(lenses[i], (t["lens"] as Dictionary).get(i, "white"), 1.0 if (t["lens"] as Dictionary).has(i) else 0.0)
	for i: int in walls.size():
		Props.set_lit(walls[i], "white", 1.0 if (s["thaw"] as Array).has(i) else 0.0)
	var before: Array = lit
	lit = t["lit"]
	for i: int in beds.size():
		if lit.has(i) != before.has(i):
			bed_changed.emit(i, lit.has(i))


func _length(m: Dictionary) -> float:
	var from := Vector2(m["from"])
	if m["end"] != "out":
		return from.distance_to(m["to"]) * CELL - (0.45 if m["end"] in ["wall", "lamp"] else 0.0)
	var end: Vector2 = Rules.runs_out(m["to"], m["dir"], _stops, _far)
	return from.distance_to(end) * CELL - (0.3 if end.length() < _far else 0.0)


func _process(delta: float) -> void:
	var lamp_k: float = move_toward(_lamp_k, 1.0 if on else 0.0, delta * 1.4)
	if lamp_k != _lamp_k:
		_lamp_k = lamp_k
		Props.set_lantern(lamp, _lamp_k)
	for i: int in lenses.size():
		if not (Rules.loose(b, i) and s["at"][i] == Rules.CARRIED):
			var turn: Node3D = lenses[i].get_node("Turn")
			var off: float = wrapf(yaw_of(s["dirs"][i]) - _yaw[i], -PI, PI)
			if absf(off) > 0.001:
				_yaw[i] += off * (1.0 - exp(-14.0 * delta))
				turn.rotation.y = _yaw[i]
	for i: int in beds.size():
		var k: float = move_toward(_bed_k[i], 1.0 if lit.has(i) else 0.0, delta * (0.55 if lit.has(i) else 0.8))
		if k != _bed_k[i]:
			_bed_k[i] = k
			Props.set_bed(beds[i], k)
	for i: int in walls.size():
		if _melt[i] < 1.0 and (s["thaw"] as Array).has(i):
			var was: float = _melt[i]
			_melt[i] = minf(1.0, was + delta / MELT_S)
			_show_melt(i)
			if was < OPEN_AT and _melt[i] >= OPEN_AT:
				went.emit(i)
				refresh()
	for key: Array in _beams.keys():
		var e: Dictionary = _beams[key]
		if e["gone"]:
			e["fade"] = float(e["fade"]) - delta * 5.0
			if e["fade"] <= 0.0:
				(e["node"] as Node3D).queue_free()
				_beams.erase(key)
				continue
		elif float(e["wait"]) > 0.0:
			e["wait"] = float(e["wait"]) - delta
		elif e["run"] < e["len"]:
			e["run"] = minf(float(e["run"]) + RUN * delta, e["len"])
		Props.set_beam(e["node"], e["run"], maxf(e["fade"], 0.0))


## How a loose lens looks in the hand: turned to `dir` at once.
func face(i: int, dir: int) -> void:
	_yaw[i] = lerp_angle(_yaw[i], yaw_of(dir), 0.3)
	(lenses[i].get_node("Turn") as Node3D).rotation.y = _yaw[i]


func _show_melt(i: int) -> void:
	Props.set_melt(walls[i], _melt[i])
	for c: Node in walls[i].get_children():
		if c is StaticBody3D:
			(c as StaticBody3D).collision_layer = PhysLayers.PROP if _melt[i] < OPEN_AT else 0


func _put(n: Node3D, c: Variant, yaw: float = 0.0) -> Node3D:
	add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, yaw), spot(c))
	solid(n)
	return n


## The colliders a prop names (night_props.gd "solid").
static func solid(n: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for q: Array in n.get_meta("solid", []):
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = q[1]
		shape.shape = box
		shape.transform = q[0]
		body.add_child(shape)
	if body.get_child_count() > 0:
		n.add_child(body)
	else:
		body.free()


## A lens that can be lifted has a rope handle over it, so it is told from the others at a glance.
func _handle(n: Node3D) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.27
	ring.rings = 20
	ring.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.name = "Handle"
	mi.mesh = ring
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.5, 0.24)
	m.roughness = 0.9
	mi.material_override = m
	mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.86, 0))
	n.get_node("Turn").add_child(mi)


## Tomas scratched a small star of eight into the ice at every place where something could stand: they show
## which things are in line.
func _scratch() -> void:
	var taken: Dictionary = {}
	for list: Array in [[b["lamp"]], b["stands"], b["beds"], b["walls"], (b["lenses"] as Array).filter(func(l: Dictionary) -> bool: return l.has("at")).map(func(l: Dictionary) -> Array: return l["at"])]:
		for c: Array in list:
			taken[Rules.cell(c)] = true
	var free_: Array[Vector2i] = []
	for y: int in range(int(b["rect"][1]), int(b["rect"][3]) + 1):
		for x: int in range(int(b["rect"][0]), int(b["rect"][2]) + 1):
			if Rules.inside(b, Vector2i(x, y)) and not taken.has(Vector2i(x, y)):
				free_.append(Vector2i(x, y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k: int in 8:
		var f := Basis(Vector3.UP, k * PI / 4.0)
		for v: Vector3 in [Vector3(-0.016, 0, 0.1), Vector3(0.0, 0, 0.42), Vector3(0.016, 0, 0.1)]:
			st.add_vertex(f * v)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = free_.size()
	for i: int in free_.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spot(free_[i]) + Vector3(0, 0.012, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Scratches"
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.95, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
