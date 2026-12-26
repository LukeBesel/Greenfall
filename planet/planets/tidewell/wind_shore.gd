extends Node3D
## The morning after the big wind (wind_run.gd): the sea has left six things along the home island's
## beach. Gulls circle over each, kelp and shells lie in a line on the wet sand, and Lumi sees to
## them in any order. What lies where is settled as he comes near, so that Ruth's log book is always
## the fifth find and her lantern the last. Then her lantern goes on the storm board's hook, for good.
##
## Models: wind_shore_props.gd, texts: wind_words.gd, numbers: wind_shore.json.
## Saved in run.state: beach: [[x, y, z, hex] ..] the six places, finds: [place ..] in the order
## found, kinds: {place: what lies there}. The card counts GameState.stats tw_wind_shore.

const Props := preload("res://planet/planets/tidewell/wind_shore_props.gd")
const BoardProps := preload("res://planet/planets/tidewell/wind_board_props.gd")
const Words := preload("res://planet/planets/tidewell/wind_words.gd")
const PATH: String = "res://planet/planets/tidewell/wind_shore.json"
const SHORE: String = "tw_wind_shore"
const KINDS: Array[String] = ["crate", "boat", "boots", "cup", "log", "lantern"]
const POLL_S: float = 0.3
const LOOK_USEC: int = 4000
const PIECE_M: float = 3.2
const ROUND_M: float = 2.6       # Pim's boat sails in rounds this wide
const SAIL_MPS: float = 0.45
const LAUNCH_S: float = 9.0
const LEAVE_S: float = 7.0       # a found thing's gulls fly off
const KEEP_M: float = 14.0       # so much nearer another find must be to take the marker
const RIDGE := Vector3(-0.7, 1.13, -0.06)  # the storm board's roof, from its hook
const GULL_POSE := 100.396       # the fauna shader's head turn and nod, packed: straight ahead

## One of the six places.
class Place:
	extends RefCounted
	var root: Node3D
	var thing: Node3D
	var kind: String = ""
	var glint: MeshInstance3D
	var gulls: MultiMeshInstance3D
	var pieces: int = 0
	var away_s: float = -1.0     # since its thing was found, -1 before
	var cry_s: float = 4.0

var run: Node3D
var hanging: bool = false        # Lumi is hanging the lantern up
var cfg: Dictionary = {}
var _places: Array[Place] = []
var _wait: float = 0.0
var _t: float = 0.0
var _planning: bool = false
var _busy: int = -1              # the place whose thing Lumi is lifting: nothing else is settled then
var _is_right: bool = false      # the saved kinds were looked through (_set_right)
var _aim: int = -1
var _held: Node3D                # Ruth's lantern in Lumi's hand
var _hung: Node3D
var _gull: Node3D
var _home: TideSite
var _boat: Node3D                # Pim's, off the beach
var _boat_t: float = 0.0
var _boat_put: Transform3D       # where Lumi let it go
var _boat_round: Vector3         # the middle of its round, in the islet's metres
var _kept: Node3D                # what stays by the board
var _just: bool = false          # hung on this visit: the rest is put there while Lumi is away


func _init() -> void:
	name = "WindShore"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for k: int in KINDS.size():
		_places.append(Place.new())


func count() -> int:
	return KINDS.size()


func _process(delta: float) -> void:
	_t += delta
	for k: int in _places.size():
		if _places[k].root != null:
			_breathe(_places[k], delta)
	_carry()
	_float_boat(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if not run.ready_ or run.mail._hopping():
		return
	var phase: String = run.phase()
	if "golden" in run.sky:
		run.sky.set("golden", 1.0 if phase in ["shore", "lamp"] else 0.0)
	if (run.state["beach"] as Array).size() < count():
		if phase in ["watch", "shore"] and not _planning and run.at_home() and _isle() != null:
			_lay_out()
	else:
		if not _is_right:
			_set_right()
		for k: int in count():
			_tend(k, phase)
		_tend_boat()
	_tend_lantern(phase)


# --- The six places -------------------------------------------------------------------------------

## The home base's islet (sites.gd): the only sand beach there is, its own ground in its own metres,
## y up, the sea at SEA_Y. Null until it stands.
func _isle() -> TideSite:
	if is_instance_valid(_home):
		return _home
	var pad: Vector3 = run.purpose().sm.pad_xf(0).origin
	for n: Node in get_tree().get_nodes_in_group("tide_sites"):
		var isle: TideSite = n as TideSite
		if isle != null and not isle.land.is_empty() and isle.global_position.distance_to(pad) < 30.0 and isle.find_child("LandBody", true, false) != null:
			_home = isle
			return isle
	return null


func _lay_out() -> void:
	_planning = true
	var found: Array = await _plan()
	if found.size() == count():
		run.state["beach"] = found
		run.save()
	_planning = false


## Six places above the waterline, spread round the islet as far apart as they go.
func _plan() -> Array:
	var isle: TideSite = _isle()
	var hall: Rect2 = Museum.ground("tidewell").grow(3.5)
	var step: float = float(cfg["step_m"])
	var n: int = int(float(cfg["half_m"]) / step)
	var good: Array[Vector3] = []
	var light: Vector3 = isle.global_transform.affine_inverse() * (run.light().get("pos", Vector3.INF) as Vector3)
	light.y = 0.0
	var t0: int = Time.get_ticks_usec()
	for loose: float in [1.0, 0.6]:  # a crowded beach: a little less room round each
		for iz: int in range(-n, n + 1):
			for ix: int in range(-n, n + 1):
				if Time.get_ticks_usec() - t0 > LOOK_USEC:
					await get_tree().process_frame
					if not is_instance_valid(isle):
						return []
					t0 = Time.get_ticks_usec()
				var p := Vector3(ix * step, 0, iz * step)
				if not p.distance_to(light) < float(cfg["light_m"]) and not hall.has_point(Vector2(p.x, p.z)) and _is_beach(isle, p, float(cfg["room_m"]) * loose):
					good.append(p)
		if good.size() >= count() * 3:
			break
	var took: Array[Vector3] = []
	while took.size() < count():
		var best: Vector3 = Vector3(0, 0, 20.0).rotated(Vector3.UP, TAU * took.size() / count())  # never a morning that cannot end
		var best_m: float = 0.0
		for p: Vector3 in good:
			var m: float = 1.0 + p.length() if took.is_empty() else INF
			for q: Vector3 in took:
				m = minf(m, p.distance_to(q))
			if m > best_m:
				best_m = m
				best = p
		if best_m < float(cfg["apart_m"]):
			push_warning("[tw-wind] the beach is short: place %d is %.0f m from the next" % [took.size(), best_m])
		took.append(best)
	return took.map(func(p: Vector3) -> Array:
		var dir: Vector3 = (isle.global_transform * p).normalized()
		return [dir.x, dir.y, dir.z, run.mail.lane.grid.cell_at_exact(dir * run.mail.lane.radius)])


## Dry sand close to the water, nothing in the way.
func _is_beach(isle: TideSite, p: Vector3, room: float) -> bool:
	var h: float = isle.bed_at(p.x, p.z).x - TidewellEnv.SEA_Y
	if h < 0.08 or h > 0.34:
		return false
	var out: Vector3 = _seaward(isle, p)
	var along := Vector3(out.z, 0, -out.x) * 3.5
	if [p, p + along, p - along].any(isle._on_deck):  # nor in the yard, whose rim also dips inwards
		return false
	for m: float in [3.2, 6.5]:  # open water there, no deck or raft over it
		var wet: Vector3 = p + out * m
		if isle.bed_at(wet.x, wet.z).x > TidewellEnv.SEA_Y - 0.12 or isle._on_deck(wet):
			return false
		var over: Dictionary = _ray(isle, wet)
		if not over.is_empty() and (isle.global_transform.affine_inverse() * (over["position"] as Vector3)).y > TidewellEnv.SEA_Y:
			return false
	var hit: Dictionary = _ray(isle, p)
	if hit.is_empty() or str((hit["collider"] as Node).name) != "LandBody":
		return false
	var box := BoxShape3D.new()
	box.size = Vector3(room * 2.0, 1.4, room * 2.0)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.transform = isle.global_transform * Transform3D(Basis(), Vector3(p.x, h + TidewellEnv.SEA_Y + 1.15, p.z))
	ask.collision_mask = PhysLayers.SOLID
	ask.exclude = [(hit["collider"] as CollisionObject3D).get_rid(), run.lumi().get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


## Down the beach, level, in the islet's own frame.
func _seaward(isle: TideSite, p: Vector3) -> Vector3:
	var down := Vector3(isle.bed_at(p.x - 1.5, p.z).x - isle.bed_at(p.x + 1.5, p.z).x, 0, isle.bed_at(p.x, p.z - 1.5).x - isle.bed_at(p.x, p.z + 1.5).x)
	return down.normalized() if down.length() > 0.02 else Vector3(p.x, 0, p.z).normalized()


func _ray(isle: TideSite, p: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(isle.global_transform * Vector3(p.x, 6.0, p.z), isle.global_transform * Vector3(p.x, -1.5, p.z), PhysLayers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(ray)


## The sand's height at a place of the islet (its own metres).
func _sand(isle: TideSite, x: float, z: float) -> float:
	var hit: Dictionary = _ray(isle, Vector3(x, 0, z))
	if hit.is_empty() or str((hit["collider"] as Node).name) != "LandBody":
		return isle.bed_at(x, z).x
	return (isle.global_transform.affine_inverse() * (hit["position"] as Vector3)).y


func _dir(k: int) -> Vector3:
	var v: Array = run.state["beach"][k]
	return Vector3(v[0], v[1], v[2]).normalized()


func _hex(k: int) -> int:
	return int(run.state["beach"][k][3])


## A place in the islet's own frame: on the sand, y up, -z the sea.
func _frame(isle: TideSite, k: int) -> Transform3D:
	var inv: Transform3D = isle.global_transform.affine_inverse()
	var p: Vector3 = inv * run.work.terrain().ground(_dir(k))
	p.y = _sand(isle, p.x, p.z)
	return Transform3D(Basis.looking_at(_seaward(isle, p), Vector3.UP), p)


func _finds() -> Array:
	return run.state["finds"]


func _is_found(k: int) -> bool:
	return _finds().any(func(v: Variant) -> bool: return int(v) == k)


func _is_clean(k: int) -> bool:
	var field: HexField = run.world().get("field") as HexField
	return field == null or field.is_clean(_hex(k))


# --- What stands there ----------------------------------------------------------------------------

func _tend(k: int, phase: String) -> void:
	var p: Place = _places[k]
	var isle: TideSite = _isle()
	var m: float = _dir(k).angle_to(run.lumi().global_position) * run.mail.lane.radius
	var here: bool = isle != null and (phase in ["shore", "lamp"] and m < float(cfg["see_m"]) or p.root != null and m < float(cfg["beach_m"]))
	if not here:
		if p.root != null and k != _busy:
			_drop(k)
		return
	if p.root == null:
		p.root = Node3D.new()
		add_child(p.root)
		p.root.global_transform = isle.global_transform * _frame(isle, k)
		p.away_s = 0.0 if _is_found(k) else -1.0
		if not _is_found(k):
			p.gulls = _flock()
			p.root.add_child(p.gulls)
	elif m < float(cfg["beach_m"]) and p.pieces <= Props.PIECES:
		_strew(p, k)
	elif p.kind == "" and _busy < 0 and m < float(cfg["beach_m" if (run.state.get("kinds", {}) as Dictionary).has(str(k)) else "near_m"]):
		_put(p, k)


func _drop(k: int) -> void:
	var p: Place = _places[k]
	if p.thing != null:
		run.free_spot(p.thing)
	p.root.queue_free()
	_places[k] = Place.new()


## Until 25 Dec 2026 a place could be settled while Lumi was lifting the thing at another one: that
## thing was given away, so the log book was found twice and the lantern never. In a save from then
## the fifth find is the log book and the sixth the lantern again, and no found place is without its
## thing.
func _set_right() -> void:
	_is_right = true
	var kinds: Dictionary = run.state.get("kinds", {})
	var had: Dictionary = kinds.duplicate()
	var seen: Array[String] = []
	for n: int in _finds().size():
		var key: String = str(int(_finds()[n]))
		var kind: String = str(kinds.get(key, ""))
		if n >= count() - 2:
			kind = KINDS[n]
		elif kind == "" or kind in seen or kind in KINDS.slice(count() - 2):
			var free: Array = KINDS.slice(0, count() - 2).filter(func(s: String) -> bool: return not s in seen)
			var nowhere: Array = free.filter(func(s: String) -> bool: return not s in kinds.values())
			kind = free[0] if nowhere.is_empty() else nowhere[0]
		for other: String in kinds.keys():
			if other != key and str(kinds[other]) == kind:
				kinds.erase(other)
		kinds[key] = kind
		seen.append(kind)
	if kinds != had:
		run.state["kinds"] = kinds
		run.save()


## The beach round a find, a piece at a time.
func _strew(p: Place, k: int) -> void:
	var isle: TideSite = _isle()
	var at: Transform3D = _frame(isle, k)
	var shift: float = (p.pieces - 1 - (Props.PIECES - 1) * 0.5) * PIECE_M
	var rise := func(x: float, z: float) -> float:
		var q: Vector3 = at * Vector3(x, 0, z)
		return _sand(isle, q.x, q.z) - at.origin.y
	if p.pieces == 0:
		p.root.add_child(Props.wet_sand(Vector2(Props.PIECES * PIECE_M + 3.0, 4.6), rise))
	else:
		var part: Node3D = Props.drift(k * Props.PIECES + p.pieces - 1, PIECE_M,
			func(x: float, z: float) -> float: return rise.call(x + shift, z),
			func(x: float) -> float: return _tide_line(isle, at, x + shift))
		part.position.x = shift
		p.root.add_child(part)
	p.pieces += 1


## How far towards the sea (-z) the sand is still just dry.
func _tide_line(isle: TideSite, at: Transform3D, x: float) -> float:
	var z: float = 2.5
	while z > -3.5:
		var q: Vector3 = at * Vector3(x, 0, z)
		if isle.bed_at(q.x, q.z).x < TidewellEnv.SEA_Y + 0.1:
			break
		z -= 0.25
	return z + 0.15


func _put(p: Place, k: int) -> void:
	var found: bool = _is_found(k)
	p.kind = str((run.state["kinds"] as Dictionary).get(str(k), "")) if found else _settle(k)
	p.root.add_child(Props.heap(Props.heap_m(p.kind)))
	if found and p.kind in ["boat", "lantern"]:
		return  # she sails, and it hangs at the light
	p.thing = Props.find(p.kind)
	p.root.add_child(p.thing)
	if found:
		Props.rest(p.thing, p.kind)
		return
	Props.lay(p.thing, p.kind)
	p.glint = Props.glint()
	p.glint.position = Vector3(0, 0.45, 0)
	p.root.add_child(p.glint)
	run.use_spot(p.thing, float(cfg["use_m"]), Words.do(p.kind) % "E", _take.bind(k),
		func() -> bool: return _busy < 0 and run.phase() == "shore" and _is_clean(k))


## What lies at a place Lumi comes to: the next thing nobody has seen yet. The log book waits until
## four are found and the lantern until five are; when all that may be shown lie elsewhere already,
## the farthest of those places gives its thing up.
func _settle(k: int) -> String:
	if not run.state.has("kinds"):
		run.state["kinds"] = {}
	var kinds: Dictionary = run.state["kinds"]
	var n: int = _finds().size()
	if n >= count() - 2:
		for q: int in count():
			if q != k and not _is_found(q) and kinds.has(str(q)):
				_give_up(q)
		kinds[str(k)] = KINDS[n]
	elif not kinds.has(str(k)):
		var free: Array = KINDS.slice(0, count() - 2).filter(func(s: String) -> bool: return not s in kinds.values())
		if free.is_empty():
			var from: int = -1
			var most: float = -1.0
			for q: int in count():
				var a: float = _dir(q).angle_to(_dir(k))
				if q != k and not _is_found(q) and kinds.has(str(q)) and a > most:
					most = a
					from = q
			free.append(kinds[str(from)])
			_give_up(from)
		kinds[str(k)] = free[0]
	run.save()
	return kinds[str(k)]


func _give_up(k: int) -> void:
	(run.state["kinds"] as Dictionary).erase(str(k))
	if _places[k].root != null:
		_drop(k)


# --- Gulls and the glint ----------------------------------------------------------------------------

func _flock() -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # without them the Compatibility renderer draws the birds black
	mm.mesh = FaunaModels.mesh("gull_fly")
	mm.instance_count = int(cfg["gulls"])
	for i: int in mm.instance_count:
		mm.set_instance_color(i, Color.WHITE)
	var flock := MultiMeshInstance3D.new()
	flock.multimesh = mm
	flock.material_override = _feathers()
	FaunaModels.dress(flock.material_override, mm.mesh)
	flock.custom_aabb = AABB(Vector3(-30, 0, -30), Vector3(60, 45, 60))
	flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flock.visibility_range_end = float(cfg["see_m"]) + 20.0
	return flock


static func _feathers() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/fauna.gdshader")
	var coats := PackedVector3Array()
	coats.resize(8)
	coats.fill(Vector3.ONE)
	mat.set_shader_parameter("coats", coats)
	return mat


func _breathe(p: Place, delta: float) -> void:
	if p.away_s >= 0.0:
		p.away_s += delta
	if p.gulls != null:
		if p.away_s > LEAVE_S:
			p.gulls.queue_free()
			p.gulls = null
		else:
			_fly(p)
			_cry(p, delta)
	if p.glint != null:
		var soft: float = 0.5 if Settings.reduced_motion else 0.5 + 0.5 * sin(_t * 1.5)
		(p.glint.material_override as StandardMaterial3D).albedo_color.a = 0.16 + 0.42 * soft if p.away_s < 0.0 and _busy < 0 else 0.0
	if p.kind == "cup" and p.away_s < 0.0 and _busy < 0:
		p.thing.position.x = 0.05 * sin(_t * 0.9) * smoothstep(0.0, 0.5, sin(_t * 0.45))  # it creeps about


## They circle, mostly on still wings; once the thing is found the circle opens and they are off.
func _fly(p: Place) -> void:
	var off: float = maxf(p.away_s, 0.0)
	var mm: MultiMesh = p.gulls.multimesh
	for i: int in mm.instance_count:
		var a: float = _t * (0.62 + 0.05 * i) + i * 2.3
		var r: float = float(cfg["circle_m"]) * (1.0 + 0.22 * i) + off * off * 0.4
		var tall: float = float(cfg["high_m"]) + 1.7 * i + 0.8 * sin(_t * 0.5 + i * 1.9) + off * 2.6
		var on := Vector3(-sin(a), 0.04 * cos(_t * 0.5 + i * 1.9), cos(a))
		var lean := Vector3(-cos(a) * 0.32, 1.0, -sin(a) * 0.32)
		var beat: float = maxf(smoothstep(0.35, 0.8, sin(_t * 0.7 + i * 2.6)), minf(off, 1.0))
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(on, lean).scaled_local(Vector3.ONE * float(cfg["gull_size"]) * (1.0 - smoothstep(LEAVE_S - 1.5, LEAVE_S, off))), Vector3(cos(a) * r, tall, sin(a) * r)))
		mm.set_instance_custom_data(i, Color(_t * 9.0 + i, 0.06 + 0.5 * beat, GULL_POSE, 0.5))


func _cry(p: Place, delta: float) -> void:
	p.cry_s -= delta
	if p.cry_s > 0.0:
		return
	p.cry_s = randf_range(float(cfg["cry_s"][0]), float(cfg["cry_s"][1]))
	if not bool(run.world().call("any_modal_open")):
		Audio.play_at("gull", p.root.global_position + p.root.global_basis.y * float(cfg["high_m"]), randf_range(0.92, 1.08), -9.0, 0.04, "", 25.0, 190.0)


# --- Seeing to a find -------------------------------------------------------------------------------

func _take(k: int) -> void:
	if _busy >= 0 or _is_found(k) or not _is_clean(k):
		return
	_busy = k
	var p: Place = _places[k]
	run.free_spot(p.thing)
	_controls(false)
	run.lumi().model.scoop_take(0.6, 0.5)
	Audio.play("sweep", 0.85, -4.0)
	Vfx.burst("dust", p.root.global_position + p.root.global_basis.y * 0.2, FxPalette.dust(0.35), 0.5)
	await _lift(p)
	_finds().append(k)
	GameState.stats[SHORE] = _finds().size()
	run.save()
	p.away_s = 0.0
	await _screen_free()
	if not is_inside_tree():
		return
	_busy = -1
	_controls(true)
	if p.kind == "cup":
		_crab_home(p)
	elif p.kind == "lantern":
		p.thing.visible = false  # in Lumi's hand from now on
	var page: Dictionary = Words.page(p.kind)
	var viewer: DocumentView = run.world().get("doc_view") as DocumentView
	if not page.is_empty() and viewer != null:
		_controls(false)
		viewer.show_doc(page)
		await viewer.closed
	EventBus.toast.emit(Words.done(p.kind), "story")
	if p.kind == "boat":
		_sail(p)


func _controls(on: bool) -> void:
	(run.world().get("orbit") as Node).call("set_input", on)


## The map opens while Lumi is busy here, and it does not stop the game: his legs came back under it and
## the letter lay on top. The same for Juno's pages and a flight. What is found is saved before this.
func _screen_free() -> void:
	while is_inside_tree() and (StoryScene.taken(run.world()) or run.mail._hopping()):
		await StoryScene.frame(self)


## Each comes out of the sand in its own way.
func _lift(p: Place) -> void:
	var it: Node3D = p.thing
	var up := Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.05, 0))
	match p.kind:
		"boots":
			await _pause(0.3)
			for b: int in 2:
				_move(it.get_node("Boot%d" % b) as Node3D, Props.boot_xf(b, false), 0.45, 0.3)
				Audio.play("rubber_duck", 0.62 + 0.09 * b, -11.0)
				await _pause(0.75)
		"cup":
			await _pause(0.25)
			Audio.play("clunk", 1.7, -12.0)
			_move(it.get_node("Cup") as Node3D, Props.cup_xf(false), 0.9, 0.35)
			await _pause(1.5)
		"crate":
			_move(it, up, 1.1, 0.12)
			await _pause(1.1)
			Audio.play("thud", 1.1, -6.0)
			await _pause(0.25)
			_move(it.get_node("Lid") as Node3D, Props.lid_xf(), 0.7, 0.18)
			await _pause(0.6)
			Audio.play("clunk", 0.9, -9.0)
			await _pause(0.5)
		"log":
			_move(it, up, 0.8, 0.15)
			await _pause(0.95)
			Audio.play("sweep", 1.3, -8.0)
			(it.get_node("Shut") as Node3D).visible = false
			var open: Node3D = it.get_node("Open")
			open.visible = true
			open.scale = Vector3(0.55, 1.0, 0.55)
			open.create_tween().tween_property(open, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			await _pause(0.8)
		"lantern":
			_move(it, Transform3D(up.basis, Vector3(0, 0.55, 0)), 1.6, 0.0)
			await _pause(1.0)
			Audio.play("ding", 0.6, -8.0)
			await _pause(1.2)
		_:
			_move(it, up, 1.0, 0.25)
			await _pause(1.2)


## From where it is to `to` in an arc `high` metres up.
func _move(it: Node3D, to: Transform3D, time: float, high: float) -> void:
	var from: Transform3D = it.transform
	it.create_tween().tween_method(func(f: float) -> void:
		it.transform = from.interpolate_with(to, f).translated(Vector3(0, high * sin(PI * f), 0)), 0.0, 1.0, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _pause(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


## The crab goes home sideways, stops once to look back at its cup, and is gone in the water.
func _crab_home(p: Place) -> void:
	var it: Node3D = p.thing.get_node("Crab")
	it.reparent(p.root)
	var from: Vector3 = it.position
	var base: Basis = it.basis.orthonormalized()
	var to: Basis = Basis(Vector3.UP, PI * 0.5)  # its side to the sea
	var walk: Tween = it.create_tween()
	walk.tween_method(func(f: float) -> void: it.basis = base.slerp(to, f), 0.0, 1.0, 0.6)
	walk.tween_method(_crawl.bind(it, from, p.root), 0.0, 2.2, 3.0)
	walk.tween_interval(1.3)
	walk.tween_method(_crawl.bind(it, from, p.root), 2.2, 6.5, 5.0)
	walk.tween_callback(it.queue_free)


func _crawl(m: float, it: Node3D, from: Vector3, root: Node3D) -> void:
	var at: Vector3 = from + Vector3(0, 0, -m)
	var isle: TideSite = _isle()
	if isle != null:
		var here: Transform3D = isle.global_transform.affine_inverse() * root.global_transform
		var q: Vector3 = here * at
		at.y = _sand(isle, q.x, q.z) - here.origin.y + 0.02
	it.position = at
	for s: int in 2:
		(it.get_node("Legs%d" % s) as Node3D).rotation = Vector3(0.12 * sin(m * 26.0 + PI * s), 0.1 * cos(m * 26.0 + PI * s), 0)


## Pim's boat is put back in the water, and from then on it goes its rounds off the beach.
func _sail(p: Place) -> void:
	_boat = p.thing
	p.thing = null
	_boat.reparent(self)
	var isle: TideSite = _isle()
	if isle == null:
		return  # _tend_boat() puts it out later
	_boat_put = isle.global_transform.affine_inverse() * _boat.global_transform
	_boat_round = _open_water(isle, _finds()[-1])
	_boat_t = 0.0
	Audio.play_at("lake_lap", _boat.global_position, 1.2, -10.0)


func _tend_boat() -> void:
	var isle: TideSite = _isle()
	if isle == null:
		if _boat != null:
			_boat.queue_free()
			_boat = null
		return
	if _boat != null or _busy >= 0:
		return
	for k: int in count():
		if _is_found(k) and str((run.state["kinds"] as Dictionary).get(str(k), "")) == "boat" and (_places[k].thing == null):
			_boat = Props.boat()
			add_child(_boat)
			_boat_round = _open_water(isle, k)
			_boat_t = LAUNCH_S


## The middle of a round of open water before a place, the nearest there is.
func _open_water(isle: TideSite, k: int) -> Vector3:
	var at: Transform3D = _frame(isle, k)
	for m: float in [6.0, 7.5, 9.0, 11.0, 13.0, 16.0]:
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var mid: Vector3 = at * (Vector3(0, 0, -m).rotated(Vector3.UP, turn))
			var free: bool = Vector2(mid.x, mid.z).length() < isle.radius - ROUND_M - 1.0
			for q: int in 8:
				var e: Vector3 = mid + Vector3(ROUND_M + 0.4, 0, 0).rotated(Vector3.UP, TAU * q / 8.0)
				free = free and isle.bed_at(e.x, e.z).x < TidewellEnv.SEA_Y - 0.25 and not isle._on_deck(e)
			if free:
				return mid
	return at * Vector3(0, 0, -8.0)


func _float_boat(delta: float) -> void:
	var isle: TideSite = _isle()
	if _boat == null or isle == null or _boat_round == Vector3.ZERO:
		return
	_boat_t += delta
	var a: float = (_boat_t - LAUNCH_S) * SAIL_MPS / ROUND_M
	var on := Vector3(-sin(a), 0, cos(a))
	var bob: Basis = Basis.from_euler(Vector3(0.05 * sin(_t * 1.3), 0, 0.1 + 0.07 * sin(_t * 1.7)))
	var at := Transform3D(Basis.looking_at(-on, Vector3.UP) * bob, Vector3(_boat_round.x + cos(a) * ROUND_M, TidewellEnv.SEA_Y - 0.06 + 0.025 * sin(_t * 1.7), _boat_round.z + sin(a) * ROUND_M))
	if _boat_t < LAUNCH_S:
		var f: float = smoothstep(0.0, LAUNCH_S, _boat_t)
		at = _boat_put.interpolate_with(at, f)
		at.origin.y = maxf(at.origin.y, isle.bed_at(at.origin.x, at.origin.z).x + 0.04)
	_boat.global_transform = isle.global_transform * at


# --- Ruth's lantern ---------------------------------------------------------------------------------

## In the hand while it is on its way home, on its hook ever after.
func _tend_lantern(phase: String) -> void:
	var held: bool = phase == "lamp" and not hanging
	if held and _held == null:
		_held = Props.lantern(0.0)
		add_child(_held)
	elif not held and _held != null:
		_held.queue_free()
		_held = null
	if hanging:
		return
	var there: bool = phase == "over" and run.at_home() and _hook() != Transform3D.IDENTITY
	if there and _hung == null:
		_hang(1.0)
	if there and _kept == null and (not _just or _hook().origin.distance_to(run.lumi().global_position) > 60.0):
		_keep()
	elif not there and _hung != null:
		_hung.queue_free()
		_hung = null
		if _kept != null:
			_kept.queue_free()
			_kept = null
		if _gull != null:
			_gull.queue_free()
			_gull = null


func _carry() -> void:
	if _held == null:
		return
	var lumi: Patch = run.lumi()
	_held.visible = lumi.is_visible_in_tree() and not run.mail._hopping()
	var up: Vector3 = lumi.up()
	var look: Basis = SphereMath.basis_from_up_fwd(up, lumi.forward().slide(up).normalized())
	look = look * Basis(Vector3.RIGHT, 0.07 * sin(_t * 2.1))
	_held.global_transform = Transform3D(look.scaled_local(Vector3.ONE * 0.8), lumi.model.claw_point_l() - look.y * Props.LANTERN_TOP * 0.8)


## Where the lantern hangs: the storm board's hook, IDENTITY until the board stands.
func _hook() -> Transform3D:
	return run.board.call("hook_xf")


## The lantern on its hook; it turns about the hook, so it can swing.
func _hang(lit: float) -> Node3D:
	_hung = Node3D.new()
	add_child(_hung)
	_hung.global_transform = _hook().orthonormalized()
	var it: Node3D = Props.lantern(lit)
	it.name = "Lantern"
	it.position.y = -Props.LANTERN_TOP
	_hung.add_child(it)
	return it


## E at the storm board: it goes on the hook, swings to rest, lights up, and a gull comes to look.
func hang_lantern() -> void:
	if hanging or run.phase() != "lamp" or _hook() == Transform3D.IDENTITY:
		return
	hanging = true
	_just = true
	_controls(false)
	_tend_lantern("lamp")
	var it: Node3D = _hang(0.0)
	var still: Basis = _hung.basis
	Audio.play("clunk", 1.3, -8.0)
	var swing: Tween = create_tween()
	swing.tween_method(func(s: float) -> void:
		_hung.basis = still * Basis(Vector3.FORWARD, 0.3 * exp(-s * 0.75) * cos(s * 3.4)), 0.0, 6.0, 6.0)
	await _pause(1.6)
	Audio.play("tidewell_lamps", 1.0, -8.0)
	create_tween().tween_method(func(f: float) -> void: Props.light(it, f), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	await _pause(0.9)
	_land_gull()
	await _pause(3.6)
	EventBus.toast.emit(Words.hung(), "story")
	await _pause(0.6)
	run.finish()
	await _screen_free()
	if not is_inside_tree():
		return
	_controls(true)
	hanging = false


## The crate of tea, the boots and the cup stand under the lantern from then on.
func _keep() -> void:
	_kept = Node3D.new()
	add_child(_kept)
	_kept.global_transform = _hook().orthonormalized().translated_local(Vector3(0, -BoardProps.HOOK.y, 0))
	var tea: Node3D = Props.crate()
	tea.position = Vector3(0.18, 0.01, -0.12)
	tea.rotation.y = 0.06
	_kept.add_child(tea)
	var pair: Node3D = Props.boots()
	pair.position = Vector3(0.05, -0.02, 0.72)
	pair.rotation.y = PI + 0.25
	_kept.add_child(pair)
	var tin: Node3D = Props.cup()
	Props.rest(tin, "cup")
	tin.position = Vector3(0.08, 0.455, -0.75)
	_kept.add_child(tin)


## One gull glides in and sits down on the board.
func _land_gull() -> void:
	var hook: Transform3D = _hook().orthonormalized()
	var seat: Transform3D = hook.translated_local(RIDGE)
	_gull = Node3D.new()
	add_child(_gull)
	var flying: MultiMeshInstance3D = _flock()
	flying.multimesh.instance_count = 1
	flying.multimesh.set_instance_color(0, Color.WHITE)
	flying.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	_gull.add_child(flying)
	var from: Vector3 = seat.origin + seat.basis.x * 13.0 + seat.basis.y * 6.0 + seat.basis.z * 7.0
	var on: Vector3 = (seat.origin - from).slide(seat.basis.y).normalized()
	var size: Vector3 = Vector3.ONE * float(cfg["gull_size"])
	var glide: Tween = _gull.create_tween()
	glide.tween_method(func(f: float) -> void:
		var at: Vector3 = from.lerp(seat.origin, f) + seat.basis.y * 0.7 * sin(PI * f)
		_gull.global_transform = Transform3D(SphereMath.basis_from_up_fwd(seat.basis.y, on) * Basis(Vector3.RIGHT, 0.45 * smoothstep(0.75, 1.0, f)), at).scaled_local(size)
		flying.multimesh.set_instance_custom_data(0, Color(f * 34.0, 0.12 + 0.6 * smoothstep(0.7, 0.95, f), GULL_POSE, 0.5)), 0.0, 1.0, 2.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	glide.tween_callback(func() -> void:
		flying.multimesh.mesh = FaunaModels.mesh("gull")
		FaunaModels.dress(flying.material_override, flying.multimesh.mesh)
		flying.multimesh.set_instance_custom_data(0, Color(0, 0, GULL_POSE, 0))
		_gull.global_transform = Transform3D(SphereMath.basis_from_up_fwd(seat.basis.y, on), seat.origin).scaled_local(size)
		Audio.play("gull", 1.0, -10.0))


# --- For the card and the test player ---------------------------------------------------------------

## The nearest find still lying there; the marker does not flit between two.
func focus() -> Dictionary:
	if (run.state["beach"] as Array).size() < count():
		return {}
	if _busy < 0:
		var here: Vector3 = run.lumi().global_position
		var best: int = -1
		var best_m: float = INF
		for k: int in count():
			var m: float = _dir(k).angle_to(here) * run.mail.lane.radius - (KEEP_M if k == _aim else 0.0)
			if not _is_found(k) and m < best_m:
				best_m = m
				best = k
		_aim = best
	if _aim < 0:
		return {}
	return {"pos": _places[_aim].root.global_position if _places[_aim].root != null else run.work.terrain().ground(_dir(_aim)), "hex": -1 if _is_clean(_aim) else _hex(_aim)}
