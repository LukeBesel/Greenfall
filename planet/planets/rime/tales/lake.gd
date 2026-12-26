extends "res://planet/planets/rime/tales/tale.gd"
## What a lake sounds like. The ferrymen of Rime opened their channel each spring on skates: long
## curves along the old lines, until the ice let go by itself. Lumi does it again, on two sheets at Ferry
## Cut and on the big ice of Lantern Lake, and there is the sound WREN promised him.
##
## The play is skating (lake_skates.gd) and reading the ice (lake_lines.gd, lake.json):
##   rime_lake_1  between the lantern poles, to learn it         rime_lake_5  the ferrymen's knot
##   rime_lake_2  two old lines, cut from end to end             rime_lake_6  join the auger holes his own way
##   rime_lake_3  bows that only a glide with speed can cut      rime_lake_7  the long line that opens the lake
##   rime_lake_4  three lines, one of them dark all the way      rime_lake_voice  the bench on the shore
##
## Saved in `state`: "on": skates put on, "gates": "0110..", "cut": {line: bits}, "round": of the reading,
## "holes": the round, "joined": holes joined in it, "way": his glide since the first of them, "ways":
## the glides of the rounds done (whole decimetres, x and z in turn).

const Lines := preload("res://planet/planets/rime/tales/lake_lines.gd")
const Props := preload("res://planet/planets/rime/tales/lake_props.gd")
const Skates := preload("res://planet/planets/rime/tales/lake_skates.gd")

const STEPS: Array[String] = ["rime_lake_skates", "rime_lake_1", "rime_lake_2", "rime_lake_3", "rime_lake_4", "rime_lake_5", "rime_lake_6", "rime_lake_7", "rime_lake_voice"]
const ICE_OF: Dictionary = {"rime_lake_skates": "cut", "rime_lake_1": "cut", "rime_lake_2": "cut", "rime_lake_3": "cut",
	"rime_lake_4": "old", "rime_lake_5": "old", "rime_lake_6": "big", "rime_lake_7": "big", "rime_lake_voice": "big"}
const LINE_STEPS: Array[String] = ["rime_lake_2", "rime_lake_3", "rime_lake_5", "rime_lake_7"]
const NEED: Dictionary = {"rime_lake_2": 1.0, "rime_lake_3": 4.8, "rime_lake_5": 2.5, "rime_lake_7": 4.8}  # m/s
const READ_NEED: float = 1.0
const ROUND_PIECES: int = 8     # a round of the reading, on the card
const LINE_W: float = 0.4
const CHANNEL_W: float = 3.2
const POLE_OUT: float = 2.1     # a lantern pole from the middle of its gate
const HOLE_M: float = 1.5       # so near he must pass to join a hole
const GLIDE: float = 0.8        # m/s: slower than this for GLIDE_S, a glide has ended
const GLIDE_S: float = 0.7
const HINT_S: float = 28.0      # skating without progress, then the ice shimmers
const RING_M: float = 2.6       # of cut ice between two rings
const SCALE: Array[float] = [0.75, 0.84, 1.0, 1.12, 1.26, 1.5]
const NIGHT: float = 0.98
const TRACE_POINTS: int = 90    # a piece of his track ...
const TRACE_PIECES: int = 9     # ... and how many of them stay

var skates := Skates.new()
var _lines: Dictionary = {}     # key -> Lines.Line, those laid out up to now
var _marks: Dictionary = {}     # key -> its MeshInstance3D on the ice
var _nodes: Dictionary = {}     # ice -> {"rack", "bench", "lamp", "gates": [], "holes": {}}
var _crossed: Dictionary = {}   # crossings of the knot that rang
var _knot: Array[Vector2i] = []
var _channel: MeshInstance3D
var _open: float = 0.0
var _upto: float = 0.0
var _was := Vector2.INF         # where he was a tick ago
var _on_ice: String = ""
var _speed: float = 0.0
var _under: String = ""         # the line under him
var _under_i: int = -1
var _still: float = 0.0
var _slow: int = 0              # ticks on a line that wants more speed
var _glide: PackedVector2Array  # his own line since the last hole
var _glide_mesh: MeshInstance3D
var _glide_drawn: int = 0
var _tracks: Array[MeshInstance3D] = []
var _track := PackedVector2Array()
var _idle: float = 0.0
var _ring_m: float = 0.0
var _echoes: Array = []         # [seconds left, sound, pitch, dB]
var _told: Dictionary = {}      # what a toast said, and when (s)
var _clock: float = 0.0
var _busy: bool = false
var _bot_way: int = 0
var _shimmer: MeshInstance3D


func _ready() -> void:
	process_physics_priority = -10  # before Lumi moves (lake_skates.gd)
	add_child(skates)


func _wake() -> void:
	state["on"] = bool(state.get("on", false))
	state["gates"] = str(state.get("gates", "")).rpad(Lines.data()["gates"].size(), "0")
	state.get_or_add("cut", {})
	for k: String in ["round", "holes"]:
		state[k] = int(state.get(k, 0))
	for k: String in ["joined", "way", "ways"]:
		state.get_or_add(k, [])
	state["joined"] = (state["joined"] as Array).map(func(i: Variant) -> int: return int(i))
	_knot = Lines.crossings(Lines.lines_of("rime_lake_5", "old")[0])
	_glide = _unpack(state["way"])
	_catch_up()


# --- How far he is ----------------------------------------------------------------------------------

static func target_of(id: String) -> int:
	match id:
		"rime_lake_1": return Lines.data()["gates"].size()
		"rime_lake_4": return Lines.data()["rounds"].size() * ROUND_PIECES
		"rime_lake_6": return (Lines.data()["holes"] as Array).reduce(func(n: int, r: Array) -> int: return n + r.size(), 0)
		"rime_lake_2", "rime_lake_3", "rime_lake_5", "rime_lake_7": return Lines.pieces_of(id, ICE_OF[id])
	return 1


## The step he is at, by what is done; STEPS.size() after the last.
func at_step() -> int:
	for i: int in STEPS.size():
		if counted(STEPS[i]) < _targets(STEPS[i]):
			return i
	return STEPS.size()


var _target_cache: Dictionary = {}

func _targets(id: String) -> int:
	if not _target_cache.has(id):
		_target_cache[id] = target_of(id)
	return _target_cache[id]


func _now() -> String:
	var i: int = at_step()
	return STEPS[i] if i < STEPS.size() else ""


func _reached(id: String) -> bool:
	return at_step() >= STEPS.find(id)


## The lines he can see now: those of the steps reached, and of the reading its open round and what was right.
func _catch_up() -> void:
	for id: String in LINE_STEPS:
		if _reached(id):
			var ls: Array = Lines.lines_of(id, ICE_OF[id]) if not _lines.has(id + ":0") else []
			for k: int in ls.size():
				_add_line("%s:%d" % [id, k], ls[k], NEED[id], counted(id) >= _targets(id))
	if not _reached("rime_lake_4"):
		return
	for r: int in Lines.data()["rounds"].size():
		var right: int = int(Lines.data()["rounds"][r]["right"])
		var ls: Array = Lines.lines_of("read_%d" % (r + 1), "old") if r <= int(state["round"]) and not _lines.has("read_%d:%d" % [r + 1, right]) else []
		for k: int in ls.size():
			if r == int(state["round"]) or k == right:
				_add_line("read_%d:%d" % [r + 1, k], ls[k], READ_NEED, r < int(state["round"]))
	# A save from before 24 Dec can hold a round whose right line is whole, but that never ended.
	var open: int = int(state["round"])
	if open < Lines.data()["rounds"].size() and (_lines[_right_of(open)] as Lines.Line).is_done():
		_next_round()


## The one line of a round that is dark all the way.
static func _right_of(r: int) -> String:
	return "read_%d:%d" % [r + 1, int(Lines.data()["rounds"][r]["right"])]


## The right line of the open round is whole: the others go, and the next round is laid out.
func _next_round() -> void:
	var r: int = int(state["round"])
	for k: int in 3:
		if "read_%d:%d" % [r + 1, k] != _right_of(r):
			_drop_line("read_%d:%d" % [r + 1, k])
	(state["cut"] as Dictionary).erase(_right_of(r))  # whole: it needs no bits
	state["round"] = r + 1
	count("rime_lake_4", (r + 1) * ROUND_PIECES)
	_catch_up()


func _add_line(key: String, l: Lines.Line, need: float, whole: bool) -> void:
	l.need = need
	if whole:
		l.done.fill(1)
	else:
		l.from_bits(str(state["cut"].get(key, "")))
	_lines[key] = l
	if key == "rime_lake_5:0":
		for k: int in _knot.size():
			if _rings(k):
				_crossed[k] = true


static func ice_of_line(key: String) -> String:
	return "old" if key.begins_with("read_") else ICE_OF[key.get_slice(":", 0)]


func _count_lines(id: String) -> void:
	var n: int = 0
	if id == "rime_lake_4":
		n = int(state["round"]) * ROUND_PIECES
		var best: float = 0.0
		for k: int in 3:
			var l: Lines.Line = _lines.get("read_%d:%d" % [int(state["round"]) + 1, k])
			if l != null:
				best = maxf(best, float(l.done.count(1)) / l.done.size())
		n += mini(int(best * ROUND_PIECES), ROUND_PIECES - 1) if best > 0.0 else 0
	else:
		for key: String in _lines:
			if key.begins_with(id):
				n += (_lines[key] as Lines.Line).pieces_done()
	count(id, n)


# --- What stands on the ice -------------------------------------------------------------------------

func _tend() -> void:
	var at: int = at_step() if lumi() is Patch else STEPS.size()  # the picture stage asks for any ice
	ice("cut", 13, float(Lines.data()["ices"]["cut"]["radius"]))
	if at >= STEPS.find("rime_lake_3"):  # found early: it is seen from the first one
		ice("old", 13, float(Lines.data()["ices"]["old"]["radius"]))
	if at >= STEPS.find("rime_lake_6"):
		ice("big", 3, float(Lines.data()["ices"]["big"]["radius"]))
	_catch_up()
	for key: String in _lines:
		_mark_line(key)
	if standing("big") != null:
		_tend_holes()
		_tend_channel()


func _dress(it: Ice, id: String) -> void:
	var d: Dictionary = Lines.data()["ices"][id]
	var mat := it.sheet.material_override as ShaderMaterial
	mat.set_shader_parameter("ice", Color(0.17, 0.27, 0.36))  # dark all over: this ice rings, only the white is dead
	mat.set_shader_parameter("frozen_spec", 0.35)
	mat.set_shader_parameter("frost_from", 0.96)
	var spots: Array = []
	for kind: String in ["black", "white"]:
		for p: Array in d[kind]:
			spots.append([Vector2(p[0], p[1]), float(p[2]), kind])
	it.add_child(Props.patches(spots, it.radius))
	for r: Array in d["ridges"]:
		_solid(it, Props.ridge(PackedVector2Array(r.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))))
	for h: Array in d["heaps"]:
		var heap: Node3D = Props.heap(float(h[2]) * 2.0)
		heap.position = Vector3(h[0], 0.0, h[1])
		heap.rotation.y = float(h[0])
		_solid(it, heap)
	var landing: Node3D = Props.dress(it.radius, hash(id) & 0xFFFF)
	_solid(it, landing)
	var n: Dictionary = {"holes": {}, "gates": []}
	_nodes[id] = n
	var rack: Node3D = Props.skate_rack()
	rack.transform = _shore(it, id, landing, it.radius - 1.7, [])
	_solid(it, rack)
	n["rack"] = rack
	usable(rack, 3.0, func() -> String: return tr("take the skates off") if state["on"] else tr("put the skates on"), _use_rack)
	if id == "cut":
		for k: int in Lines.data()["gates"].size():
			(n["gates"] as Array).append(null)
			_set_gate(it, k)
	if id == "big":
		var bench: Node3D = Props.bench()
		bench.transform = _shore(it, id, landing, it.radius - 1.6, [rack.position])
		_solid(it, bench)
		n["bench"] = bench
		usable(bench, 3.0, func() -> String: return tr("sit down and listen"), _voice, func() -> bool: return _now() == "rime_lake_voice" and not _busy)


func _undress(id: String) -> void:
	_nodes.erase(id)
	for key: String in _marks.keys():
		if ice_of_line(key) == id:
			_marks.erase(key)
	if id == "big":
		_channel = null
		_glide_mesh = null
	if _on_ice == id:
		_leave_ice()


## Adds a thing to the ice with the boxes it stands in the way with.
func _solid(it: Ice, thing: Node3D) -> void:
	it.add_child(thing)
	var boxes: Array = thing.get_meta("solid", [])
	if boxes.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for b: Array in boxes:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[1]
		shape.shape = box
		shape.transform = b[0]
		body.add_child(shape)
	thing.add_child(body)


## A free place on the shore on the base's side, looking over the ice.
func _shore(it: Ice, id: String, landing: Node3D, r: float, taken: Array) -> Transform3D:
	var to: Vector2 = it.on(hubs[trail_site_of(id)] * terrain.R)
	var a0: float = to.angle() + 0.3  # beside the way he comes, not in it
	var ground := Vector2.ZERO
	for k: int in 60:
		@warning_ignore("integer_division")
		var a: float = a0 + (k + 1) / 2 * 0.1 * (1.0 if k % 2 == 0 else -1.0)
		var q: Vector2 = Vector2.from_angle(a) * r
		var free: bool = Lines.to_white(id, q) > 1.5
		for b: Array in landing.get_meta("solid", []):
			var o: Vector3 = (b[0] as Transform3D).origin
			free = free and Vector2(o.x, o.z).distance_to(q) > 2.4 + maxf((b[1] as Vector3).x, (b[1] as Vector3).z) * 0.5
		for t: Vector3 in taken:
			free = free and Vector2(t.x, t.z).distance_to(q) > 5.0
		for key: String in ["rime_lake_2", "rime_lake_3", "rime_lake_7"]:
			if free and ICE_OF[key] == id:
				free = Lines.lines_of(key, id).all(func(l: Lines.Line) -> bool: return l.at(q, Vector2.ZERO, 2.2) < 0)
		ground = q
		if free:
			break
	return Transform3D(Basis.looking_at(Vector3(ground.x, 0.0, ground.y)), Vector3(ground.x, 0.0, ground.y))


static func trail_site_of(id: String) -> int:
	return int(Lines.data()["ices"][id]["site"])


func _use_rack() -> void:
	state["on"] = not bool(state["on"])
	Audio.play("click", 0.8, -6.0)
	Audio.play("thunk", 1.5, -16.0)
	count("rime_lake_skates", 1)


## The two poles of a gate, dark or lit.
func _set_gate(it: Ice, k: int) -> void:
	var gates: Array = _nodes["cut"]["gates"]
	if gates[k] != null:
		(gates[k] as Node).queue_free()
	var g: Array = Lines.data()["gates"][k]
	var n := Node3D.new()
	n.name = "Gate%d" % k
	n.position = Vector3(g[0], 0.0, g[1])
	n.rotation.y = -deg_to_rad(float(g[2]))  # +X the way through
	it.add_child(n)
	for side: float in [-1.0, 1.0]:
		var pole: Node3D = Props.pole(state["gates"][k] == "1")
		pole.position.z = side * POLE_OUT
		pole.rotation.y = side * PI * 0.5
		_solid_in(n, pole)
	gates[k] = n


func _solid_in(parent: Node3D, thing: Node3D) -> void:
	parent.add_child(thing)
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var post := CylinderShape3D.new()  # round, so that he slides off it
	post.radius = 0.11
	post.height = 2.2
	shape.shape = post
	shape.position.y = 1.1
	body.add_child(shape)
	thing.add_child(body)


func _mark_line(key: String) -> void:
	var it: Ice = standing(ice_of_line(key))
	if it == null:
		return
	var l: Lines.Line = _lines[key]
	if not _marks.has(key):
		var mi: MeshInstance3D = Props.line_mesh(l.points, LINE_W)
		Props.set_line(mi, l.done, 0.0)
		it.add_child(mi)
		_marks[key] = mi


func _drop_line(key: String) -> void:
	if key == _under:
		_under = ""  # this very tick still asks for the line under him (_physics_process)
	_lines.erase(key)
	(state["cut"] as Dictionary).erase(key)
	if _marks.has(key):
		var mi: MeshInstance3D = _marks[key]
		_marks.erase(key)
		var tw: Tween = mi.create_tween()
		tw.tween_property(mi, "transparency", 1.0, 1.5)
		tw.tween_callback(mi.queue_free)


func _tend_holes() -> void:
	if not _reached("rime_lake_6"):
		return
	var it: Ice = standing("big")
	var holes: Dictionary = _nodes["big"]["holes"]
	for r: int in Lines.data()["holes"].size():
		if r > int(state["holes"]):
			break
		for i: int in Lines.data()["holes"][r].size():
			var open: bool = r < int(state["holes"]) or (state["joined"] as Array).has(i)
			var key := "%d:%d" % [r, i]
			if holes.has(key) and holes[key][1] == open:
				continue
			if holes.has(key):
				(holes[key][0] as Node).queue_free()
			var n: Node3D = Props.hole(open)
			var q: Vector2 = _hole(r, i)
			n.position = Vector3(q.x, 0.0, q.y)
			n.rotation.y = q.x
			it.add_child(n)
			holes[key] = [n, open]
	var ways: Array = state["ways"]
	for k: int in ways.size():
		if not holes.has("way%d" % k):
			holes["way%d" % k] = [_own_line(it, _unpack(ways[k])), true]
	if _glide_mesh == null and not (state["way"] as Array).is_empty():  # the ice was laid again
		_draw_glide(true)


## A line of his own, cracked all along.
func _own_line(it: Ice, pts: PackedVector2Array) -> MeshInstance3D:
	var mi: MeshInstance3D = Props.line_mesh(pts, LINE_W)
	var done := PackedByteArray()
	done.resize(8)
	done.fill(1)
	Props.set_line(mi, done, 0.0)
	it.add_child(mi)
	return mi


static func _hole(r: int, i: int) -> Vector2:
	var h: Array = Lines.data()["holes"][r][i]
	return Vector2(h[0], h[1])


func _tend_channel() -> void:
	if _channel == null and _lines.has("rime_lake_7:0"):
		_channel = Props.channel((_lines["rime_lake_7:0"] as Lines.Line).points, CHANNEL_W)
		_open = 0.0
		_upto = 0.0
		standing("big").add_child(_channel)
		if (_lines["rime_lake_7:0"] as Lines.Line).is_done():
			_open = 1.0
			_upto = 1000.0
		Props.set_channel(_channel, _open, _upto)


# --- Skating ----------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _asleep or world == null:
		return
	var p: Patch = lumi() as Patch
	if p == null or not p.is_inside_tree():
		return
	var on: String = ""
	for id: String in _ices:
		if (_ices[id] as Ice).holds(p.global_position):
			on = id
	var may: bool = on != "" and bool(state["on"]) and not p.cine_hold and not _busy and p.can_process() \
		and p.get_node_or_null("HoverSled") == null and get_tree().get_nodes_in_group(StoryScene.FILMS).is_empty()
	if not may:
		if on != "" and _now() != "" and on == ICE_OF[_now()] and p.get_node_or_null("HoverSled") != null:
			_tell("sled", tr("The sled leaves no mark on this ice. Get off and skate."), 40.0)
		if skates.on:
			skates.take_off()
		_leave_ice()
		return
	if not skates.on:
		skates.put_on(p)
	if on != _on_ice:
		_leave_ice()
		_on_ice = on
	var it: Ice = _ices[on]
	var q: Vector2 = it.on(p.global_position)
	_speed = p.sphere_motor.hv.length()
	if _was == Vector2.INF or _was.distance_to(q) > maxf(3.0, 30.0 * delta):  # set down here
		_was = q
	var down: bool = p.sphere_motor.grounded
	if down:
		glide(on, _was, q, _speed, delta)
	_draw_track(it, q, down)
	var groove := Vector3.ZERO
	if _under != "" and _speed > 0.6:
		var l: Lines.Line = _lines[_under]
		var w: Vector2 = l.way_at(_under_i)
		var hv: Vector3 = it.global_basis.inverse() * p.sphere_motor.hv
		w *= 1.0 if w.dot(Vector2(hv.x, hv.z)) > 0.0 else -1.0
		w += (l.points[_under_i] + w * 0.8 - q).slide(w) * 0.6
		groove = it.global_basis * Vector3(w.x, 0.0, w.y)
	skates.tick(delta, Lines.is_white(on, q), groove)
	_was = q


func _leave_ice() -> void:
	_on_ice = ""
	_was = Vector2.INF
	_under = ""
	_speed = 0.0
	_end_track()
	if _glide.size() > 1:
		_break_glide("")


## He went from a to b on an ice at `speed` (m/s). All the play is here; the tests call it as well.
func glide(id: String, a: Vector2, b: Vector2, speed: float, delta: float) -> void:
	var now: String = _now()
	if now == "" or ICE_OF[now] != id:
		_under = ""
		return
	_idle += delta if speed > 0.5 else delta * 0.5
	match now:
		"rime_lake_1": _gates(b)
		"rime_lake_2", "rime_lake_3", "rime_lake_5", "rime_lake_7": _carve(now, now, a, b, speed)
		"rime_lake_4": _carve(now, "read_%d" % (int(state["round"]) + 1), a, b, speed)
		"rime_lake_6": _join(a, b, speed, delta)


func _progress() -> void:
	_idle = 0.0
	if _shimmer != null and is_instance_valid(_shimmer):
		_shimmer.queue_free()
	_shimmer = null


func _gates(q: Vector2) -> void:
	for k: int in state["gates"].length():
		if state["gates"][k] == "1":
			continue
		var g: Array = Lines.data()["gates"][k]
		var l: Vector2 = (q - Vector2(g[0], g[1])).rotated(-deg_to_rad(float(g[2])))
		if absf(l.x) < 0.7 and absf(l.y) < POLE_OUT:
			var bits: String = state["gates"]
			bits[k] = "1"
			state["gates"] = bits
			_progress()
			_play("lamp_on", "ding", 1.0, -9.0)
			_ring(q, 5.0)
			if standing("cut") != null and _nodes.has("cut"):
				_set_gate(standing("cut"), k)
			count("rime_lake_1", bits.count("1"))
			if not bits.contains("0"):
				_finish("rime_lake_1")
			return


func _carve(id: String, prefix: String, a: Vector2, b: Vector2, speed: float) -> void:
	var best: Dictionary = {}
	var best_key: String = ""
	var fresh: int = 0
	var whole: String = ""  # a line this stroke cut through; beside it another one may lie nearer to him
	for key: String in _lines.keys():
		if not key.begins_with(prefix + ":"):
			continue
		var l: Lines.Line = _lines[key]
		var r: Dictionary = l.carve(a, b, speed)
		if int(r["at"]) < 0:
			continue
		if int(r["cut"]) > 0:
			fresh += int(r["cut"])
			state["cut"][key] = l.bits()
			if l.is_done():
				whole = key
			if _marks.has(key):
				Props.set_line(_marks[key], l.done, 0.0)
		if best.is_empty() or int(r["cut"]) > int(best["cut"]) or (l.done[int(r["at"])] == 0 and best["why"] == ""):
			best = r
			best_key = key
	_under = best_key
	_under_i = int(best.get("at", -1))
	if best.is_empty():
		return
	if fresh > 0:
		_slow = 0
		_progress()
		_ring_m += fresh * Lines.STEP_M
		if _ring_m > RING_M:
			_ring_m = 0.0
			_ring(b, speed)
			_chips()
		_count_lines(id)
		if id == "rime_lake_5":
			_ring_crossings()
		if whole != "":
			_ends(id, b)
		return
	if (_lines[best_key] as Lines.Line).done[_under_i] == 1:
		return
	match str(best["why"]):
		"slow":
			_slow += 1
			if _slow > 150:  # not while he only gathers speed
				_slow = 0
				_tell("slow", tr("Too slow. This ice only lets go at speed."), 14.0)
		"white":
			_tell("white", tr("White ice. This line is dead from here on.") if id == "rime_lake_4" else tr("White ice. The blades find nothing here."), 14.0)


## A line cut through: one deep crack. The last of a step: the whole sheet sings.
func _ends(id: String, q: Vector2) -> void:
	_crack(q)
	if id == "rime_lake_4":
		_next_round()
		if int(state["round"]) >= Lines.data()["rounds"].size():
			_finish(id)
	elif counted(id) >= _targets(id):
		for k: String in (state["cut"] as Dictionary).keys():
			if k.begins_with(id):
				(state["cut"] as Dictionary).erase(k)
		_finish(id)
	keep()


func _finish(id: String) -> void:
	_under = ""
	_play("ice_sing", "chime", 1.0, -5.0)
	if id == "rime_lake_1":
		_ring(Vector2.ZERO, 8.0)
	_catch_up()
	_wait = 0.0


func _rings(k: int) -> bool:
	var l: Lines.Line = _lines["rime_lake_5:0"]
	return l.done[_knot[k].x] == 1 and l.done[_knot[k].y] == 1


## Where the knot runs over itself, the second cut makes both ring.
func _ring_crossings() -> void:
	for k: int in _knot.size():
		if _crossed.has(k) or not _rings(k):
			continue
		_crossed[k] = true
		var pitch: float = SCALE[_crossed.size() % SCALE.size()]
		_play("ice_ring", "chime", pitch * 0.5, -3.0)
		_echoes.append([0.22, "ice_ring", pitch * 0.75, -6.0])
		_echoes.append([0.9, "ice_ring", pitch * 0.5, -15.0])
		var q: Vector2 = (_lines["rime_lake_5:0"] as Lines.Line).points[_knot[k].x]
		if standing("old") != null:
			Vfx.burst("puff", standing("old").at(q, 0.15), Color(0.75, 0.93, 1.0, 0.55), 1.3)


# --- Joining the holes ------------------------------------------------------------------------------

func _join(a: Vector2, b: Vector2, speed: float, delta: float) -> void:
	var r: int = int(state["holes"])
	var joined: Array = state["joined"]
	var white: bool = Lines.is_white("big", b)
	_still = _still + delta if speed < GLIDE else 0.0
	if not _glide.is_empty():
		if white:
			return _break_glide(tr("White ice. The crack ends here."))
		if _still > GLIDE_S:
			return _break_glide(tr("The glide ended. Go on from the last hole."))
		if _glide[_glide.size() - 1].distance_to(b) > 0.5:
			_glide.append(b)
			_ring_m += 0.5
			if _ring_m > RING_M * 1.6:
				_ring_m = 0.0
				_ring(b, speed)
			_draw_glide()
	if white or speed < GLIDE:
		return
	for i: int in Lines.data()["holes"][r].size():
		var h: Vector2 = _hole(r, i)
		if Geometry2D.get_closest_point_to_segment(h, a, b).distance_to(h) > HOLE_M:
			continue
		if joined.has(i):
			if _glide.is_empty() and i == int(joined[-1]):  # on from the last one
				_glide = PackedVector2Array([h, b])
				_still = 0.0
			continue
		if not joined.is_empty() and _glide.is_empty():
			_tell("last", tr("Start at the last open hole. Its water is blue."), 14.0)
			continue
		if _glide.is_empty():
			_glide.append(h)
		else:
			_glide.append(h)
			state["way"].append_array(_pack(_glide, not (state["way"] as Array).is_empty()))
			_glide = PackedVector2Array([h])
			_glide_drawn = 0
		joined.append(i)
		_progress()
		_crack(h, -8.0)
		_ring(h, speed)
		if joined.size() == Lines.data()["holes"][r].size():
			state["ways"].append(state["way"].duplicate())
			state["way"] = []
			state["joined"] = []
			state["holes"] = r + 1
			_glide = PackedVector2Array()
			_play("ice_sing", "chime", 1.12, -9.0)
			if _glide_mesh != null:
				_glide_mesh.queue_free()
				_glide_mesh = null
		_count_holes()
		if int(state["holes"]) >= Lines.data()["holes"].size():
			state["holes"] = Lines.data()["holes"].size()
			_finish("rime_lake_6")
		_wait = 0.0
		return


func _count_holes() -> void:
	var n: int = (state["joined"] as Array).size()
	for r: int in mini(int(state["holes"]), Lines.data()["holes"].size()):
		n += Lines.data()["holes"][r].size()
	count("rime_lake_6", n)


## His crack stops here and closes back to the last hole.
func _break_glide(why: String) -> void:
	_glide = PackedVector2Array()
	_glide_drawn = 0
	_still = 0.0
	if why != "":
		_tell("glide", why, 8.0)
		Audio.play("thud", 1.3, -18.0)
	_draw_glide(true)


## The glide of the open round, up to where he is.
func _draw_glide(all: bool = false) -> void:
	var it: Ice = standing("big")
	if it == null or (not all and _glide.size() - _glide_drawn < 2):
		return
	_glide_drawn = _glide.size()
	if _glide_mesh != null:
		_glide_mesh.queue_free()
		_glide_mesh = null
	var pts: PackedVector2Array = _unpack(state["way"])
	pts.append_array(_glide)
	if pts.size() > 2:
		_glide_mesh = _own_line(it, pts)


## A glide in whole decimetres, a point for each metre or so. more: its first point is there already.
static func _pack(pts: PackedVector2Array, more: bool = false) -> Array:
	var out: Array = []
	var last := Vector2.INF
	for i: int in pts.size():
		if i == pts.size() - 1 or last == Vector2.INF or last.distance_to(pts[i]) > 0.95:
			last = pts[i]
			if i > 0 or not more:
				out.append_array([roundi(last.x * 10.0), roundi(last.y * 10.0)])
	return out


static func _unpack(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in range(0, a.size() - 1, 2):
		out.append(Vector2(float(a[i]), float(a[i + 1])) * 0.1)
	return out


# --- What is seen and heard -------------------------------------------------------------------------

func _live(delta: float) -> void:
	_clock += delta
	for i: int in range(_echoes.size() - 1, -1, -1):
		_echoes[i][0] -= delta
		if _echoes[i][0] <= 0.0:
			_play(_echoes[i][1], "chime", _echoes[i][2], _echoes[i][3])
			_echoes.remove_at(i)
	var white: bool = _on_ice != "" and _was != Vector2.INF and Lines.is_white(_on_ice, _was)
	Audio.loop("skate_glide", clampf(_speed / 9.0, 0.0, 1.0) * (0.5 if white else 0.9) if skates.on and _speed > 0.4 else 0.0, 0.6 if white else 0.8 + _speed * 0.04)
	_light_line()
	_hint()
	_run_channel(delta)


## The line under him brightens with his speed: how near he is to what this ice asks for.
func _light_line() -> void:
	for key: String in _marks:
		if key == _under and _under_i >= 0 and _lines.has(key):
			var l: Lines.Line = _lines[key]
			var m := (_marks[key] as MeshInstance3D).material_override as ShaderMaterial
			var hv: Vector3 = standing(_on_ice).global_basis.inverse() * (lumi() as Patch).sphere_motor.hv if standing(_on_ice) != null and lumi() is Patch else Vector3.ZERO
			var s: float = _under_i * Lines.STEP_M
			var ahead: bool = l.way_at(_under_i).dot(Vector2(hv.x, hv.z)) >= 0.0
			m.set_shader_parameter("hint", Vector2(s, s + 7.0) if ahead else Vector2(s - 7.0, s))
			m.set_shader_parameter("glow", clampf(_speed / maxf(l.need, 2.0), 0.0, 1.0) ** 3 * 0.8)
			(_marks[key] as MeshInstance3D).set_meta("lit", true)
		elif (_marks[key] as MeshInstance3D).get_meta("lit", false):
			(_marks[key] as MeshInstance3D).set_meta("lit", false)
			((_marks[key] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("glow", 0.0)


## After a while without progress the next few metres shimmer: a piece of old line, or the way to a hole.
func _hint() -> void:
	var id: String = _now()
	if _shimmer != null or _idle < HINT_S * (2.0 if id == "rime_lake_4" else 1.0) or id == "" or _on_ice != ICE_OF[id] or _was == Vector2.INF:
		return
	var next: PackedVector2Array = _next_way(_was)
	if next.size() < 2:
		return
	var pts: PackedVector2Array = Lines.even(next, 0.5)
	pts = pts.slice(0, 24)
	_shimmer = Props.line_mesh(pts, LINE_W)
	Props.set_line(_shimmer, PackedByteArray([0]), 1.0)
	_ices[_on_ice].add_child(_shimmer)


## Dark water follows him along the long line, some metres behind, and draws in again where he stands.
func _run_channel(delta: float) -> void:
	if _channel == null or not is_instance_valid(_channel) or not _lines.has("rime_lake_7:0"):
		return
	var l: Lines.Line = _lines["rime_lake_7:0"]
	var first: int = l.done.find(0)
	var cut: float = (l.done.size() if first < 0 else first) * Lines.STEP_M
	var near: bool = false
	if _on_ice == "big" and _was != Vector2.INF:
		var i: int = l.at(_was, Vector2.ZERO, CHANNEL_W * 0.5 + 1.0)
		near = i >= 0 and i * Lines.STEP_M < _upto
	var to: float = 1000.0 if first < 0 else maxf(0.0, cut - 5.0)
	if absf(_upto - to) < 0.01 and absf(_open - (0.3 if near else 1.0)) < 0.005:
		return
	_upto = move_toward(_upto, minf(to, l.length() + 6.0) if first < 0 else to, delta * 9.0)
	if first < 0 and _upto >= l.length() + 5.9:
		_upto = to
	_open = move_toward(_open, 0.3 if near else 1.0, delta * (0.9 if near else 0.4))
	Props.set_channel(_channel, _open, _upto)


## Two fine white lines behind his blades; the oldest go.
func _draw_track(it: Ice, q: Vector2, down: bool) -> void:
	if not down:
		return _end_track()
	if not _track.is_empty() and _track[_track.size() - 1].distance_to(q) < 0.3:
		return
	_track.append(q)
	if _track.size() < 2:
		return
	if _track.size() == 2:
		_tracks.append(Props.trace(_track))
		it.add_child(_tracks[-1])
	if not is_instance_valid(_tracks[-1]):
		return _end_track()
	Props.set_trace(_tracks[-1], _track)
	if _track.size() >= TRACE_POINTS:
		_end_track()
		_track.append(q)


func _end_track() -> void:
	_track = PackedVector2Array()
	_tracks = _tracks.filter(func(t: Variant) -> bool: return is_instance_valid(t))
	while _tracks.size() > TRACE_PIECES:
		(_tracks.pop_front() as Node).queue_free()


func _tell(what: String, words: String, every: float) -> void:
	if _clock < float(_told.get(what, -INF)):
		return
	_told[what] = _clock + every
	EventBus.toast.emit(words, "info")


## A sound of this chapter, or what stands in for it.
func _play(sound: String, instead: String, pitch: float, db: float) -> void:
	if Audio.has_sound(sound):
		Audio.play(sound, pitch, db)
	elif instead != "":
		Audio.play(instead, pitch, db - 12.0)


## The ice rings: higher with his speed and where it is thin, and the far shore answers.
func _ring(q: Vector2, speed: float) -> void:
	var note: float = SCALE[posmod(int(floorf(q.x / 5.0)) + int(floorf(q.y / 7.0)), SCALE.size())]
	var pitch: float = note * lerpf(0.85, 1.15, clampf(speed / 10.0, 0.0, 1.0))
	_play("ice_ring", "chime", pitch, -7.0)
	_echoes.append([0.55 + q.length() * 0.012, "ice_ring", pitch, -19.0])


func _crack(q: Vector2, db: float = -2.0) -> void:
	Audio.play("lake_crack", 0.8, db)
	_echoes.append([1.3 + q.length() * 0.02, "lake_crack", 0.7, db - 14.0])


## Shaved ice from the blades.
func _chips() -> void:
	if _on_ice != "" and standing(_on_ice) != null and _was != Vector2.INF:
		Vfx.burst("puff", standing(_on_ice).at(_was, 0.08), Color(0.85, 0.96, 1.0, 0.35), 0.5)


# --- Where to go ------------------------------------------------------------------------------------

func _mark(def: Dictionary) -> Variant:
	var id: String = str(def["id"])
	var name_: String = ICE_OF[id]
	var it: Ice = standing(name_)
	if it == null or not _nodes.has(name_):
		return place_of(name_)
	if id == "rime_lake_voice":
		return (_nodes[name_]["bench"] as Node3D).global_position
	if not bool(state["on"]) or id == "rime_lake_skates":
		return (_nodes[name_]["rack"] as Node3D).global_position
	var q: Vector2 = it.on(lumi().global_position)
	match id:
		"rime_lake_1": return it.at(_near_gate(q))
		"rime_lake_4": return it.at((_lines["read_%d:0" % mini(int(state["round"]) + 1, 3)] as Lines.Line).points[0]) if int(state["round"]) < 3 else it.global_position
		"rime_lake_6":
			var h: int = _near_hole(q)
			return it.at(_hole(int(state["holes"]), h)) if h >= 0 else it.global_position
	var key: String = _near_line(id, q)
	if key == "":
		return it.global_position
	var l: Lines.Line = _lines[key]
	var gap: Vector2i = _gap(l, q)
	var ends: Array[Vector2] = [l.points[gap.x], l.points[gap.y + 1]]
	return it.at(ends[0] if ends[0].distance_to(q) <= ends[1].distance_to(q) else ends[1])


func _near_gate(q: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var m: float = INF
	for k: int in state["gates"].length():
		var g: Array = Lines.data()["gates"][k]
		var at := Vector2(g[0], g[1])
		if state["gates"][k] == "0" and at.distance_to(q) < m:
			m = at.distance_to(q)
			best = at
	return best


## The hole to go to: any of a new round, the last joined when his glide was broken, else the nearest left.
func _near_hole(q: Vector2) -> int:
	var r: int = int(state["holes"])
	if r >= Lines.data()["holes"].size():
		return -1
	var joined: Array = state["joined"]
	if not joined.is_empty() and _glide.is_empty():
		return int(joined[-1])
	var best: int = -1
	var m: float = INF
	for i: int in Lines.data()["holes"][r].size():
		if not joined.has(i) and _hole(r, i).distance_to(q) < m:
			m = _hole(r, i).distance_to(q)
			best = i
	return best


## The line with something left to cut that is nearest to q.
func _near_line(prefix: String, q: Vector2) -> String:
	var best: String = ""
	var m: float = INF
	for key: String in _lines:
		if not key.begins_with(prefix + ":") or (_lines[key] as Lines.Line).is_done():
			continue
		var l: Lines.Line = _lines[key]
		var g: Vector2i = _gap(l, q)
		var d: float = minf(l.points[g.x].distance_to(q), l.points[g.y + 1].distance_to(q))
		if key == _under:
			d = 0.0
		if d < m:
			m = d
			best = key
	return best


## The run of stretches not cut that is nearest to q: its first and last.
static func _gap(l: Lines.Line, q: Vector2) -> Vector2i:
	var best := Vector2i(0, 0)
	var m: float = INF
	var i: int = 0
	while i < l.done.size():
		if l.done[i] == 1:
			i += 1
			continue
		var j: int = i
		var d: float = INF
		while j < l.done.size() and l.done[j] == 0:
			d = minf(d, l.points[j].distance_to(q))
			j += 1
		if d < m:
			m = d
			best = Vector2i(i, j - 1)
		i = j
	return best


## The next stretch of the right way from q, for the hint and the test player.
func _next_way(q: Vector2) -> PackedVector2Array:
	var id: String = _now()
	match id:
		"rime_lake_1":
			return PackedVector2Array([q, _near_gate(q)])
		"rime_lake_6":
			var h: int = _near_hole(q)
			if h < 0:
				return PackedVector2Array()
			var out := PackedVector2Array([q])
			out.append_array(Lines.way("big", q, _hole(int(state["holes"]), h)))
			return out
		"rime_lake_2", "rime_lake_3", "rime_lake_4", "rime_lake_5", "rime_lake_7":
			var key: String = _right_line(id, q)
			if key == "":
				return PackedVector2Array()
			var l: Lines.Line = _lines[key]
			var g: Vector2i = _gap(l, q)
			var part: PackedVector2Array = l.points.slice(g.x, g.y + 2)
			if part[part.size() - 1].distance_to(q) < part[0].distance_to(q):
				part.reverse()
			return part
	return PackedVector2Array()


func _right_line(id: String, q: Vector2) -> String:
	if id == "rime_lake_4":
		var r: int = int(state["round"])
		return "read_%d:%d" % [r + 1, int(Lines.data()["rounds"][r]["right"])] if r < Lines.data()["rounds"].size() else ""
	return _near_line(id, q)


func trail_bot(def: Dictionary) -> Dictionary:
	var id: String = str(def.get("id"))
	var it: Ice = standing(ICE_OF.get(id, ""))
	if it == null or not _nodes.has(ICE_OF[id]):
		var far: Variant = place_of(ICE_OF.get(id, "cut"))
		return {"pos": far, "near": 5.0} if far is Vector3 else {}
	var q: Vector2 = it.on(lumi().global_position)
	var stop: String = "rack" if id == "rime_lake_skates" or not bool(state["on"]) else ("bench" if id == "rime_lake_voice" else "")
	if stop != "":
		if _busy:
			return {}
		var n: Node3D = _nodes[ICE_OF[id]][stop]
		var before: Vector2 = Vector2(n.position.x, n.position.z)
		if before.distance_to(q) < 2.4:
			return {"pos": it.at(q), "near": 1.0, "press": true}
		before -= before.normalized() * 1.3
		return _bot_to(it, q, before, 1.0, true)
	if _now() != id:
		return {}
	for what: String in ["rack", "bench"]:  # behind it: round it, onto the ice
		var n: Node3D = _nodes[ICE_OF[id]].get(what)
		if n != null and q.length() > it.radius - 1.9 and Vector2(n.position.x, n.position.z).distance_to(q) < 2.6:
			var side: Vector2 = Vector2(n.position.x, n.position.z).normalized().orthogonal()
			side *= 1.0 if side.dot(q - Vector2(n.position.x, n.position.z)) > 0.0 else -1.0
			return {"pos": it.at(q + side * 3.0), "near": 0.3, "press": false}
	match id:
		"rime_lake_1": return _bot_brake(it, q, _bot_gate(it, q))
		"rime_lake_6": return _bot_hole(it, q)
	if _idle > 18.0 and fmod(_idle, 18.0) < 5.0:  # going round and round beside a short piece: off to the middle, then a fresh start
		return _bot_brake(it, q, _bot_to(it, q, q * 0.4, 1.0, false))
	return _bot_brake(it, q, _bot_line(it, q, id))


## A near mark beside his way: at speed he would circle it for ever, so he brakes first, as anybody does.
func _bot_brake(it: Ice, q: Vector2, move: Dictionary) -> Dictionary:
	if _speed < 2.5 or not move.has("pos") or _under != "":
		return move
	var hv: Vector3 = it.global_basis.inverse() * (lumi() as Patch).sphere_motor.hv
	var to: Vector2 = it.on(move["pos"]) - q
	var ahead := Vector2(hv.x, hv.z)
	if to.length() < 7.0 and absf(ahead.angle_to(to)) > 0.8:
		return {"pos": it.at(q - ahead.normalized() * 5.0), "near": 0.3, "press": false}
	return move


func _bot_to(it: Ice, q: Vector2, to: Vector2, near: float, press: bool) -> Dictionary:
	var next: Vector2 = Lines.way(str(it.name).trim_prefix("Ice_"), q, to)[0] if q.length() < it.radius else to
	return {"pos": it.at(to if next.distance_to(to) < 0.1 else next), "near": near if next.distance_to(to) < 0.1 else 0.3, "press": press and next.distance_to(to) < 0.1}


## Through the gate from the side he is on: first before it, then between the poles.
func _bot_gate(it: Ice, q: Vector2) -> Dictionary:
	var to: Vector2 = _near_gate(q)
	if to.distance_to(q) > 7.0:
		return _bot_to(it, q, to, 6.0, false)
	for g: Array in Lines.data()["gates"]:
		if Vector2(g[0], g[1]).is_equal_approx(to):
			var l: Vector2 = (q - to).rotated(-deg_to_rad(float(g[2])))
			var side: float = 1.0 if l.x > 0.0 else -1.0
			if absf(l.y) > 1.2 and absf(l.x) < 6.0:
				return {"pos": it.at(to + Vector2(side * 3.5, 0.0).rotated(deg_to_rad(float(g[2])))), "near": 0.8, "press": false} if absf(l.x) > 1.0 \
					else {"pos": it.at(q + Vector2(side * 4.0, 0.0).rotated(deg_to_rad(float(g[2])))), "near": 0.5, "press": false}
			return {"pos": it.at(to - Vector2(side * 3.0, 0.0).rotated(deg_to_rad(float(g[2])))), "near": 0.3, "press": false}
	return {}


func _bot_hole(it: Ice, q: Vector2) -> Dictionary:
	var h: int = _near_hole(q)
	if h < 0:
		return {}
	var to: Vector2 = _hole(int(state["holes"]), h)
	var corner: Vector2 = Lines.way("big", q, to)[0]
	if corner.distance_to(q) < 1.2 and corner != to:  # look past a corner he is at, so that he does not stop on it
		corner = Lines.way("big", corner, to)[0]
	return {"pos": it.at(corner + (corner - q).limit_length(1.0) * (2.5 if corner == to else 0.6)), "near": 0.2, "press": false}


## Along the line, some metres ahead of him; to its near end first, with a run-up in the line's own way.
func _bot_line(it: Ice, q: Vector2, id: String) -> Dictionary:
	var key: String = _right_line(id, q)
	if key == "":
		return {}
	var l: Lines.Line = _lines[key]
	const RUN: int = 12  # stretches of run-up
	var p: Patch = lumi() as Patch
	var hv: Vector3 = it.global_basis.inverse() * p.sphere_motor.hv if p != null and p.sphere_motor != null else Vector3.ZERO
	var along: Vector2 = Vector2(hv.x, hv.z).normalized() if hv.length() > 1.5 else Vector2.ZERO
	var i: int = l.at(q, along, 1.8)
	if i >= 0:  # on it: on the way he goes, from a stand toward what is nearest
		var up: int = l.next(i, 1)
		var down: int = l.next(i, -1)
		var way: int = (1 if l.way_at(i).dot(along) > 0.0 else -1) if along != Vector2.ZERO \
			else (1 if up >= 0 and (down < 0 or posmod(up - i, l.done.size()) <= posmod(i - down, l.done.size())) else -1)
		var next: int = up if way > 0 else down
		var off: int = posmod((next - i) * way, l.done.size())
		if next >= 0 and off <= RUN + 4:  # farther along the cut ice he only gets too fast for the bends: walk over
			return {"pos": it.at(_beyond(l, i + 8 * way)), "near": 0.3, "press": false}
	var g: Vector2i = _gap(l, q)
	_bot_way = 1 if l.points[g.x].distance_to(q) <= l.points[g.y + 1].distance_to(q) else -1
	if int(_idle / 18.0) % 2 == 1:  # that end has not worked: from the other one
		_bot_way = -_bot_way
	var from: int = g.x if _bot_way > 0 else g.y
	var run: int = RUN + 6 * (int(_idle / 18.0) % 3)
	while run > 2 and Lines.to_white(ICE_OF[id], _beyond(l, from - run * _bot_way)) < 1.2:
		run -= 1
	var start: Vector2 = _beyond(l, from - run * _bot_way)
	if start.distance_to(q) > 1.6 and not _before(l, q, from):
		return _bot_to(it, q, start, 1.5, false)
	return {"pos": it.at(_beyond(l, from + 3 * _bot_way)), "near": 0.3, "press": false}


## He stands before the first stretch, in line with it.
func _before(l: Lines.Line, q: Vector2, from: int) -> bool:
	var p: Vector2 = _beyond(l, from)
	var w: Vector2 = l.way_at(from) * _bot_way
	return (q - p).dot(w) < 0.0 and (q - p).dot(w) > -7.0 and absf((q - p).cross(w)) < 1.2


## A point of the line, also a little past its ends.
static func _beyond(l: Lines.Line, i: int) -> Vector2:
	var n: int = l.points.size() - 1
	if l.closed:
		return l.points[posmod(i, n)]
	var p: Vector2 = l.points[clampi(i, 0, n)]
	if i < 0:
		p += l.way_at(0) * i * Lines.STEP_M
	elif i > n:
		p += l.way_at(n - 1) * (i - n) * Lines.STEP_M
	return p.limit_length(31.0)


# --- The last scene ---------------------------------------------------------------------------------

## The bench on the shore, at night. The step is done when it ends; closed in it, the bench is there again.
func _voice() -> void:
	if _busy or standing("big") == null:
		return
	_busy = true
	var it: Ice = standing("big")
	var bench: Node3D = _nodes["big"]["bench"]
	var said: Array = PlanetFiles.read("rime", "story.json").get("lake_voice", [])
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.6)
	await film.hold(0.7)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var before: Array = [sky.time_of_day, sky.spin, sky.frozen] if sky != null else []
	if sky != null:
		sky.time_of_day = NIGHT
		sky.spin = sky.phase_for(NIGHT, bench.global_position)
		sky.frozen = true
	var p: Patch = lumi() as Patch
	if p != null and p.sphere_motor != null:
		p.sphere_motor.face(p, it.global_position - p.global_position)
	Audio.hush_music("rime_lake")
	_frame(film.cam, bench, 0)
	await film.hold(0.6)
	film.fade_to(0.0, 1.4)
	await film.hold(1.6)
	_play("ice_sing", "chime", 1.0, -2.0)
	await film.hold(3.2)
	for i: int in said.size():
		if film.skipped:
			break
		film.wren(tr(str(said[i])))
		if await film.hold(3.4):
			break
		if i < said.size() - 1:
			_frame(film.cam, bench, i + 1)
		if i == 0:
			_play("lake_crack", "", 0.75, -3.0)
		elif i == 1:
			_play("lake_lap", "", 1.0, -4.0)
		if await film.hold(2.6):
			break
	await film.hold(2.0)
	count("rime_lake_voice", 1)
	film.fade_to(1.0, 0.5)
	await film.hold(0.6)
	if sky != null and is_instance_valid(sky):
		sky.frozen = before[2]
		sky.time_of_day = before[0]
		sky.spin = before[1]
	Audio.unhush_music("rime_lake")
	await film.end()
	_busy = false


func _exit_tree() -> void:
	Audio.loop("skate_glide", 0.0)
	if _busy:
		Audio.unhush_music("rime_lake")


## Three slow shots: from behind the bench over the ice; low over the water; from high up, all of it.
func _frame(cam: Camera3D, bench: Node3D, shot: int) -> void:
	var it: Ice = standing("big")
	var f: Transform3D = bench.global_transform
	var up: Vector3 = it.global_basis.y
	var a: Vector3
	var z: Vector3
	var look: Vector3
	match shot:
		0:
			a = f * Vector3(-3.0, 1.8, -4.0)
			z = f * Vector3(-1.6, 2.3, -5.2)
			look = f * Vector3(1.0, 0.4, 12.0)
		1:
			var l: PackedVector2Array = (_lines["rime_lake_7:0"] as Lines.Line).points
			a = it.at(l[212] + Vector2(0.5, 0.0), 0.75)
			z = it.at(l[236], 1.05)
			look = it.at(l[290], 0.1)
		_:
			a = f * Vector3(-7.0, 9.0, -9.0)
			z = f * Vector3(-3.0, 17.0, -16.0)
			look = f * Vector3(0.0, 0.0, 24.0)
	cam.fov = 52.0
	cam.look_at_from_position(a, look, up)
	cam.create_tween().tween_method(func(k: float) -> void:
		cam.look_at_from_position(a.lerp(z, k), look, up), 0.0, 1.0, 11.0).set_trans(Tween.TRANS_SINE)


# --- Pictures ---------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var set_to := func(id: String, more: Callable = Callable()) -> Callable:
		return func() -> void:
			for s: String in STEPS:
				if STEPS.find(s) < STEPS.find(id):
					GameState.stats[s] = target_of(s)
			state["gates"] = "11111111" if id != "rime_lake_1" else "11100000"
			state["round"] = 3 if STEPS.find(id) > 4 else 0
			state["holes"] = 3 if STEPS.find(id) > 6 else 0
			if more.is_valid():
				more.call()
			_lines.clear()
			for m: Variant in _marks.values():
				(m as Node).queue_free()
			_marks.clear()
			for k: int in (8 if standing("cut") != null else 0):
				_set_gate(standing("cut"), k)
			_tend()
			var model: Node3D = lumi()
			if id in ["rime_lake_2", "rime_lake_7"]:
				model.rotate_object_local(Vector3.UP, PI)
			if model.get_node_or_null("Pair") == null:
				var pair: Node3D = Props.skates()
				pair.name = "Pair"
				model.add_child(pair)
	var part := func(id: String, k: int, from: float, to: float) -> Callable:
		return func() -> void:
			var l: Lines.Line = Lines.lines_of(id, ICE_OF.get(id, "old"))[k]
			for i: int in l.done.size():
				l.done[i] = int(i >= from * l.done.size() and i < to * l.done.size())
			state["cut"]["%s:%d" % [id, k]] = l.bits()
	return [
		{"name": "rack", "ice": "cut", "set": set_to.call("rime_lake_skates", func() -> void: _stage_rack("cut")), "eye": Vector3(0, 1.9, 0), "look": Vector3(0, 1, -30), "lumi": Vector2(0, -26)},
		{"name": "gates", "ice": "cut", "set": set_to.call("rime_lake_1"), "eye": Vector3(-4, 3.6, 30), "look": Vector3(2, 0, 4), "lumi": Vector2(-1, 23)},
		{"name": "line", "ice": "cut", "set": set_to.call("rime_lake_2", part.call("rime_lake_2", 1, 0.0, 0.42)), "eye": Vector3(17.5, 3.2, -11), "look": Vector3(12, 0, 8), "lumi": Vector2(16.6, -1.5)},
		{"name": "bows", "ice": "cut", "set": set_to.call("rime_lake_3", part.call("rime_lake_3", 1, 0.0, 0.5)), "eye": Vector3(0, 16, 30), "look": Vector3(0, 0, 2), "lumi": Vector2(-6, 0)},
		{"name": "read", "ice": "old", "site": 13, "set": set_to.call("rime_lake_4"), "eye": Vector3(3, 6.5, -37), "look": Vector3(0, 0, -8), "lumi": Vector2(0, -27)},
		{"name": "white", "ice": "old", "site": 13, "set": set_to.call("rime_lake_4"), "eye": Vector3(2, 3.0, -10), "look": Vector3(-6, 0, -26), "lumi": Vector2(-1, -15)},
		{"name": "knot", "ice": "old", "site": 13, "set": set_to.call("rime_lake_5", part.call("rime_lake_5", 0, 0.0, 0.7)), "eye": Vector3(0, 15, 25), "look": Vector3(0, 0, 1), "lumi": Vector2(8.6, 3)},
		{"name": "holes", "ice": "big", "site": 3, "set": set_to.call("rime_lake_6", _stage_holes), "eye": Vector3(18, 7, -28), "look": Vector3(0, 0, -8), "lumi": Vector2(14, -17)},
		{"name": "open", "ice": "big", "site": 3, "set": set_to.call("rime_lake_7", part.call("rime_lake_7", 0, 0.0, 0.66)), "eye": Vector3(12, 3.4, 13), "look": Vector3(-8, 0, 2), "lumi": Vector2(6, 7), "wait": 14.0},
		{"name": "over", "ice": "big", "site": 3, "set": set_to.call("rime_lake_voice", func() -> void: _stage_film(2)), "eye": Vector3(0, 20, 40), "look": Vector3(0, 0, 0), "lumi": Vector2(0, 26), "wait": 1.0},
		{"name": "bench", "ice": "big", "site": 3, "set": set_to.call("rime_lake_voice", func() -> void: _stage_film(0)), "eye": Vector3(0, 20, 40), "look": Vector3(0, 0, 0), "lumi": Vector2(0, 26), "wait": 1.0},
		{"name": "water", "ice": "big", "site": 3, "set": set_to.call("rime_lake_voice", func() -> void: _stage_film(1)), "eye": Vector3(0, 20, 40), "look": Vector3(0, 0, 0), "lumi": Vector2(0, 26), "wait": 1.0},
	]


## Holes joined, the way he may have gone.
func _stage_holes() -> void:
	state["joined"] = [0, 1]
	var way := PackedVector2Array([_hole(0, 0)])
	way.append_array(Lines.way("big", _hole(0, 0), _hole(0, 1)))
	state["way"] = _pack(Lines.even(way, 0.5))
	_draw_glide(true)


## The stage's camera is set after this; a film shot takes it over a moment later.
func _stage_rack(id: String) -> void:
	var n: Node3D = _nodes[id]["rack"]
	lumi().global_transform = n.global_transform * Transform3D(Basis(Vector3.UP, 0.7), Vector3(-1.4, 0.0, 1.6))
	_stage_cam.call_deferred(n.global_transform * Vector3(-1.8, 2.3, 6.2), n.global_transform * Vector3(0.2, 0.7, -0.4))


func _stage_cam(eye: Vector3, look: Vector3) -> void:
	get_viewport().get_camera_3d().look_at_from_position(eye, look, eye.normalized())


func _stage_film(shot: int) -> void:
	_stage_film_now.call_deferred(shot)


func _stage_film_now(shot: int) -> void:
	var bench: Node3D = _nodes["big"]["bench"]
	lumi().global_transform = bench.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(-1.7, 0.0, 0.6))
	_frame(get_viewport().get_camera_3d(), bench, shot)
