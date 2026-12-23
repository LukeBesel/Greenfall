extends "res://planet/planets/rime/fun/piece.gd"
## Ice that answers Lumi on the walks between the bases:
##   plates   short rows of clear ice on the snowcat trail, like stepping stones. Each has its own note of one
##            calm five-note scale (a small plate is high, a large one low). Under his foot it rings softly
##            and a ring of light runs out through the ice.
##   icicles  hang from the pipeline's trestles. When he passes below they tremble, and one, two or three let
##            go and burst in the snow beside him, never on him. After some minutes away they have grown again.
## Nothing to do, nothing to win and nothing saved: the places come from the planet's seed. The two lakes that
## make sounds in a story chapter (bases 13 and 3) are left alone, and so is every base's yard.

const PLATE_SHADER := preload("res://planet/planets/rime/fun/song_ice.gdshader")
const LAKES: Array[int] = [13, 3]
const LAKE_M: float = 380.0
const BASE_M: float = 140.0
const SEE_M: float = 70.0

const ROW_EVERY_M: float = 420.0
const STEP_M: float = 2.15       # from plate to plate
const STRIDE_M: float = 1.15     # he moves this far on one plate before it rings again
const NOTES: Array[int] = [-12, -10, -7, -5, -3, 0, 2]  # semitones from D: D E G A B D E
const TUNES: Array = [[0, 2, 3, 5, 4, 3, 2], [5, 4, 3, 1, 2, 0], [0, 1, 2, 4, 3, 5, 6, 4], [2, 3, 5, 3, 1, 2, 0], [6, 5, 3, 4, 2, 1, 0], [0, 3, 2, 4, 5, 3, 6]]
const RINGS: int = 6

const HEAD_M: float = 2.6        # this near a trestle's line he is below it
const SAFE_M: float = 1.15       # an icicle lands at least this far from him and from where he is going
const DROP_G: float = 11.0
const REGROW_MS: int = 240000
const MAX_ICICLES: int = 320

## Rows of plates: {"mid": Vector3 on the ground, "plates": [[Transform3D, radius, note]]}
var rows: Array[Dictionary] = []

var _placed: bool = false
var _edge: int = 0                # the pipeline's runs looked at so far
var _tune: int = 0
var _plates: MultiMeshInstance3D
var _shown: Array[int] = []       # rows standing now
var _near: Array = []             # their plates
var _on: int = -1                 # the plate he is on
var _was := Vector3.ZERO
var _gone: float = 0.0
var _aloft: bool = false
var _marks := PackedVector4Array()
var _mark: int = 0
var _alive: int = 0               # rings still running
var _voices: Array[AudioStreamPlayer] = []
var _voice: int = 0
var _stops: PackedFloat32Array = []

var _icicles: MultiMeshInstance3D
var _frames: Dictionary = {}      # trestle key -> {"at": Transform3D, "ice": [[Transform3D, instance, ground clearance]], "t": tremble left, "armed": bool}
var _falls: Array[Dictionary] = []
var _down: Dictionary = {}        # trestle key -> {icicle: when it fell}
var _seen_from := Vector3.INF
var _rng := RandomNumberGenerator.new()


func _wake() -> void:
	_rng.randomize()
	_marks.resize(RINGS)
	_marks.fill(Vector4(0, 0, 0, -1))
	_stops.resize(4)


func _tend() -> void:
	if land == null or not bool(land.get("_planned")):
		return
	if not _placed:
		_place_some()
		return
	var here: Vector3 = lumi().global_position
	_tend_plates(here)
	if _seen_from == Vector3.INF or here.distance_to(_seen_from) > 14.0:
		if _falls.is_empty() and not _shaking():
			_seen_from = here
			_hang(here)


func _shaking() -> bool:
	for key: Vector3i in _frames:
		if float(_frames[key]["t"]) > 0.0:
			return true
	return false


# --- The plates -----------------------------------------------------------------------------------

## The same for the same planet; one run of the pipeline a look, so nobody notices.
func _place_some() -> void:
	var edges: Array = land.get("_edges")
	if _edge >= edges.size():
		_placed = true
		return
	var e: Dictionary = edges[_edge]
	_edge += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(land.get("seed_value")), int(e["a"]), int(e["b"]), 5077])
	var room: float = float(e["len"]) - BASE_M * 2.0
	var n: int = maxi(1, int(room / ROW_EVERY_M))
	for k: int in n:
		for turn: int in 8:
			var s: float = BASE_M + room * (k + rng.randf_range(0.1, 0.9)) / n
			var row: Dictionary = _row(e, s, TUNES[_tune % TUNES.size()], rng)
			if not row.is_empty():
				rows.append(row)
				_tune += 1
				break


func place_all() -> void:
	while not _placed:
		_place_some()


func _row(e: Dictionary, s: float, tune: Array, rng: RandomNumberGenerator) -> Dictionary:
	var plates: Array = []
	var side: float = 1.0 if rng.randf() < 0.5 else -1.0
	var lat: float = float(land.get("TRACK_OFF"))
	for k: int in tune.size():
		var note: int = tune[k]
		side = -side
		var dir: Vector3 = land.call("_dir", e, s + (k - tune.size() * 0.5) * STEP_M, lat + side * rng.randf_range(0.25, 0.7))
		if not _may_lie(dir):
			return {}
		var r: float = lerpf(1.18, 0.78, float(note) / (NOTES.size() - 1))
		var n: Vector3 = terrain.ground_normal(dir)
		if n.dot(dir) < 0.985:
			return {}
		var b: Basis = SphereGrid.frame(n).rotated(n, rng.randf() * TAU)
		plates.append([Transform3D(b.scaled_local(Vector3(r, 0.25, r)), terrain.ground(dir) + n * 0.045), r, note])
	return {"mid": (plates[plates.size() / 2][0] as Transform3D).origin, "plates": plates}


func _may_lie(dir: Vector3) -> bool:
	for i: int in hubs.size():
		if hubs[i].angle_to(dir) * terrain.R < (LAKE_M if i in LAKES else BASE_M - 5.0):
			return false
	var c: int = grid.cell_at(dir)
	return cells.state[c] != 5 and not cells.has_flag(c, SphereCells.F_SITE) and not cells.has_flag(c, SphereCells.F_HUB)


func _tend_plates(here: Vector3) -> void:
	var want: Array[int] = []
	for i: int in rows.size():
		var m: float = (rows[i]["mid"] as Vector3).distance_to(here)
		if m < SEE_M or (m < SEE_M + 10.0 and i in _shown):
			want.append(i)
	if want == _shown:
		return
	_shown = want
	_near.clear()
	_on = -1
	for i: int in want:
		_near.append_array(rows[i]["plates"])
	if _near.is_empty():
		_plates.queue_free()
		_plates = null
		return
	if _plates == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plate_mesh()
		_plates = MultiMeshInstance3D.new()
		_plates.name = "Plates"
		_plates.multimesh = mm
		_plates.material_override = plate_mat()
		_plates.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_plates)
	_plates.multimesh.instance_count = _near.size()
	for k: int in _near.size():
		_plates.multimesh.set_instance_transform(k, _near[k][0])


static var _plate_mesh: ArrayMesh
static var _plate_mat: ShaderMaterial


static func plate_mat() -> ShaderMaterial:
	if _plate_mat == null:
		_plate_mat = ShaderMaterial.new()
		_plate_mat.shader = PLATE_SHADER
		var none := PackedVector4Array()
		none.resize(RINGS)
		none.fill(Vector4(0, 0, 0, -1))
		_plate_mat.set_shader_parameter("rings", none)
	return _plate_mat


## One plate, a flat disc a little wider than 1. The shader breaks its outline and lets the snow over its
## edge, each plate another way. UV.x: how far out, 1 = the plate's own radius.
static func plate_mesh() -> ArrayMesh:
	if _plate_mesh != null:
		return _plate_mesh
	const SIDES := 20
	const OUT: float = 1.18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k: int in SIDES:
		for q: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * k / SIDES) * OUT, Vector2.from_angle(TAU * (k + 1) / SIDES) * OUT]:
			st.set_uv(Vector2(q.length(), 0))
			st.add_vertex(Vector3(q.x, 0, q.y))
	_plate_mesh = st.commit()
	return _plate_mesh


## The plate under p: its number among those standing, or -1.
func plate_at(p: Vector3) -> int:
	for k: int in _near.size():
		var d: Vector3 = p - (_near[k][0] as Transform3D).origin
		if d.length_squared() > 4.0:
			continue
		var u: Vector3 = p.normalized()
		if (d - u * d.dot(u)).length() < float(_near[k][1]):
			return k
	return -1


func _steps() -> void:
	var p: Vector3 = lumi().global_position
	var body: Patch = lumi() as Patch
	var up_in_air: bool = body != null and body.sphere_motor != null and not body.sphere_motor.grounded
	var on: int = -1 if up_in_air else plate_at(p)
	_gone += p.distance_to(_was)
	_was = p
	if on < 0:
		_on = -1
		_aloft = up_in_air
		return
	if on != _on:
		_ring(on, p, 2.0 if _aloft else 0.0)
	elif _gone > STRIDE_M:
		_ring(on, p, -5.0)
	_on = on
	_aloft = false


## Plate k sounds under his foot at p.
func _ring(k: int, p: Vector3, louder_db: float) -> void:
	_gone = 0.0
	var xf: Transform3D = _near[k][0]
	var n: Vector3 = xf.basis.y.normalized()
	var at: Vector3 = p - n * (p - xf.origin).dot(n)
	_marks[_mark] = Vector4(at.x, at.y, at.z, 0.0)
	_mark = (_mark + 1) % RINGS
	_alive = RINGS
	_note(NOTES[int(_near[k][2])], louder_db)


## A note without the small random detuning Audio.play() gives everything: a scale has to be in tune. The
## older sound is a bell of 0.9 s followed by others, so only its first stroke is let through.
func _note(semitones: int, louder_db: float) -> void:
	var ours: bool = Audio.has_sound("ri_ice_note")
	var from: Array = Audio.streams_of("ri_ice_note" if ours else "tidewell_lamps")
	if from.is_empty() or _taken():
		return
	if _voices.is_empty():
		for i: int in 4:
			var v := AudioStreamPlayer.new()
			v.bus = SoundCfg.bus_of("ri_ice_note")
			add_child(v)
			_voices.append(v)
	_voice = (_voice + 1) % _voices.size()
	var pitch: float = pow(2.0, semitones / 12.0)
	var p: AudioStreamPlayer = _voices[_voice]
	p.stream = from[0]
	p.pitch_scale = pitch
	p.volume_db = -11.0 + louder_db - maxf(semitones, 0) * 0.5
	p.play()
	_stops[_voice] = 0.0 if ours else 0.84 / pitch


## A film, a flight or a screen has him. (quiet() also counts a story chapter's step on the card, which can
## stand there for a whole walk: ice he walks on has to ring.)
func _taken() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.flying:
		return true
	return StoryScene.busy(world) or Loader.active or (world.has_method("any_modal_open") and bool(world.call("any_modal_open")))


func _fade_rings(delta: float) -> void:
	for i: int in _voices.size():
		if _stops[i] > 0.0:
			_stops[i] -= delta
			if _stops[i] <= 0.12:
				_voices[i].volume_db -= delta * 260.0
			if _stops[i] <= 0.0:
				_voices[i].stop()
	if _alive <= 0:
		return
	_alive = 0
	for i: int in RINGS:
		if _marks[i].w >= 0.0:
			var m: Vector4 = _marks[i]
			m.w += delta
			if m.w > 1.7:
				m.w = -1.0
			else:
				_alive += 1
			_marks[i] = m
	plate_mat().set_shader_parameter("rings", _marks)


# --- The icicles ----------------------------------------------------------------------------------

static var _icicle_mesh: ArrayMesh
static var _icicle_mat: ShaderMaterial


## One metre long, hanging from its origin.
static func icicle_mesh() -> ArrayMesh:
	if _icicle_mesh != null:
		return _icicle_mesh
	const SIDES := 6
	const LINE: Array = [[0.06, 0.085], [-0.05, 0.07], [-0.24, 0.05], [-0.42, 0.041], [-0.66, 0.024], [-0.86, 0.012], [-1.0, 0.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i: int in LINE.size() - 1:
		for k: int in SIDES:
			for q: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1), Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1)]:
				var a: float = TAU * (q.y % SIDES) / SIDES
				var r: float = float(LINE[q.x][1]) * (1.0 + 0.22 * sin(a * 2.0 + q.x * 1.7))
				st.add_vertex(Vector3(cos(a) * r, LINE[q.x][0], sin(a) * r))
	st.index()
	st.generate_normals()
	_icicle_mesh = st.commit()
	_icicle_mat = ShaderMaterial.new()
	_icicle_mat.shader = preload("res://planet/planets/rime/rime_outskirts_ice.gdshader")
	_icicle_mat.set_shader_parameter("snow_top", 0.0)
	_icicle_mat.set_shader_parameter("ice_col", Color(0.74, 0.86, 0.93))
	_icicle_mat.set_shader_parameter("ice_deep", Color(0.36, 0.54, 0.67))
	_icicle_mat.set_shader_parameter("tone", 0.75)
	_icicle_mat.set_shader_parameter("glow", 0.1)
	return _icicle_mesh


## Dresses the trestles within sight. Those left behind forget their trembling; what fell is remembered.
func _hang(here: Vector3) -> void:
	var was: Dictionary = _frames
	_frames = {}
	var all: Array[Transform3D] = []
	var now: int = Time.get_ticks_msec()
	for en: Array in land.call("entries_near", here.normalized(), SEE_M):
		if int(en[0]) != 0:  # K_TRESTLE
			continue
		var xf: Transform3D = en[1]
		if xf.origin.distance_to(here) > SEE_M or all.size() > MAX_ICICLES - 12:
			continue
		var key := Vector3i(xf.origin.round())
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([key, 811])
		if rng.randf() > 0.6 or not _may_hang(xf.origin.normalized()):
			continue
		if not was.has(key) and _down.has(key):  # he has been away: they grow
			var fell: Dictionary = _down[key]
			for k: int in fell.keys():
				if now - int(fell[k]) > REGROW_MS:
					fell.erase(k)
			if fell.is_empty():
				_down.erase(key)
		var ice: Array = []
		for k: int in rng.randi_range(5, 10):
			var beam: bool = rng.randf() < 0.7
			var at := Vector3(rng.randf_range(-1.68, 1.68), -0.67, rng.randf_range(-0.07, 0.07)) if beam else Vector3(rng.randf_range(-0.12, 0.12), -0.4, rng.randf_range(0.5, 4.0) * (1.0 if rng.randf() < 0.5 else -1.0))
			var long: float = lerpf(0.22, 0.95, pow(rng.randf(), 1.6))
			var thick: float = lerpf(0.62, 1.15, long) * rng.randf_range(0.85, 1.2)
			var b: Basis = xf.basis.orthonormalized() * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(thick, long, thick))
			var one := Transform3D(b, xf.orthonormalized() * at)
			var there: bool = not (_down.has(key) and (_down[key] as Dictionary).has(k))
			ice.append([one, all.size(), there])
			all.append(one if there else _nowhere(one))
		_frames[key] = {"at": xf, "ice": ice, "t": 0.0, "wait": 0.0, "armed": bool((was[key] as Dictionary)["armed"]) if was.has(key) else true}
	if all.is_empty():
		if _icicles != null:
			_icicles.queue_free()
			_icicles = null
		return
	if _icicles == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = icicle_mesh()
		_icicles = MultiMeshInstance3D.new()
		_icicles.name = "Icicles"
		_icicles.multimesh = mm
		_icicles.material_override = _icicle_mat
		_icicles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_icicles)
	_icicles.multimesh.instance_count = all.size()
	for k: int in all.size():
		_icicles.multimesh.set_instance_transform(k, all[k])


static func _nowhere(xf: Transform3D) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin)


func _may_hang(dir: Vector3) -> bool:
	for i: int in hubs.size():
		if hubs[i].angle_to(dir) * terrain.R < BASE_M:
			return false
	return true


func _pass_below(delta: float) -> void:
	var p: Vector3 = lumi().global_position
	for key: Vector3i in _frames:
		var f: Dictionary = _frames[key]
		var xf: Transform3D = f["at"]
		if float(f["t"]) > 0.0:
			_tremble(f, delta)
			if float(f["wait"]) > 0.0:
				f["wait"] = float(f["wait"]) - delta
				if float(f["wait"]) <= 0.0:
					_let_go(key, f)
			continue
		var d: Vector3 = p - xf.origin
		if d.length_squared() > 64.0:
			f["armed"] = true
			continue
		if not bool(f["armed"]):
			continue
		var across: float = absf(d.dot(xf.basis.x.normalized()))
		var along: float = absf(d.dot(xf.basis.z.normalized()))
		if across < HEAD_M and along < HEAD_M and d.dot(up_at(p)) < 0.0 and _flat_speed() > 0.4 and not _taken():
			f["armed"] = false
			f["t"] = 1.3
			f["wait"] = 0.3
			sound("ri_icicle_tremble", "sparkle", 1.25, -13.0)


func _flat_speed() -> float:
	return _heading().length()


## Where he is going, m/s.
func _heading() -> Vector3:
	var body: Patch = lumi() as Patch
	return body.sphere_motor.hv if body != null and body.sphere_motor != null else Vector3.ZERO


func _tremble(f: Dictionary, delta: float) -> void:
	f["t"] = float(f["t"]) - delta
	var t: float = f["t"]
	var swing: float = 0.055 * clampf(t / 1.3, 0.0, 1.0)
	if Settings.reduced_motion:
		swing *= 0.3
	for one: Array in f["ice"]:
		if not bool(one[2]):
			continue
		var xf: Transform3D = one[0]
		var k: float = float(one[1])
		if t > 0.0:
			xf.basis = Basis(xf.basis.x.normalized(), sin(t * (41.0 + fmod(k * 3.7, 9.0)) + k) * swing) * xf.basis
		_icicles.multimesh.set_instance_transform(one[1], xf)


## One to three of them let go: only such as come down clear of him and of his way.
func _let_go(key: Vector3i, f: Dictionary) -> void:
	var p: Vector3 = lumi().global_position
	var ahead: Vector3 = p + _heading() * 1.2
	var may: Array[int] = []
	var left: int = 0
	var ice: Array = f["ice"]
	for k: int in ice.size():
		if not bool(ice[k][2]):
			continue
		left += 1
		var at: Vector3 = ground((ice[k][0] as Transform3D).origin)
		if Geometry3D.get_closest_point_to_segment(at, ground(p), ground(ahead)).distance_to(at) > SAFE_M:
			may.append(k)
	var n: int = mini(mini(_rng.randi_range(1, 3), may.size()), left - 2)  # a trestle is never stripped bare
	for turn: int in n:
		var k: int = may.pop_at(_rng.randi() % may.size())
		ice[k][2] = false
		if not _down.has(key):
			_down[key] = {}
		(_down[key] as Dictionary)[k] = Time.get_ticks_msec()
		var xf: Transform3D = ice[k][0]
		_falls.append({"i": int(ice[k][1]), "xf": xf, "v": 0.0, "wait": turn * _rng.randf_range(0.12, 0.3), "long": xf.basis.y.length()})


func _fall(delta: float) -> void:
	for j: int in range(_falls.size() - 1, -1, -1):
		var d: Dictionary = _falls[j]
		d["wait"] = float(d["wait"]) - delta
		if float(d["wait"]) > 0.0:
			continue
		var xf: Transform3D = d["xf"]
		var u: Vector3 = up_at(xf.origin)
		d["v"] = float(d["v"]) + DROP_G * delta
		xf.origin -= u * float(d["v"]) * delta
		# Should he turn round and run under it after all, it slips past him.
		var off: Vector3 = xf.origin - lumi().global_position
		off -= u * off.dot(u)
		if off.length() < SAFE_M:
			xf.origin += (off.normalized() if off.length() > 0.01 else xf.basis.x.normalized()) * (SAFE_M - off.length())
		d["xf"] = xf
		var floor_: Vector3 = ground(xf.origin)
		if (xf.origin - floor_).dot(u) < float(d["long"]) * 0.8:
			_icicles.multimesh.set_instance_transform(d["i"], _nowhere(xf))
			Vfx.burst("puff", floor_, Color(0.9, 0.96, 1.0, 0.55), 0.8)
			Vfx.burst("bits", floor_ + u * 0.1, Color(0.72, 0.87, 0.95), 0.5)
			sound("ri_icicle_break", "crunch", 1.7, -15.0)
			_falls.remove_at(j)
			continue
		_icicles.multimesh.set_instance_transform(d["i"], xf)


# --- Every frame ----------------------------------------------------------------------------------

func _live(delta: float) -> void:
	if not _near.is_empty():
		_steps()
	_fade_rings(delta)
	if not _frames.is_empty():
		_pass_below(delta)
		if not _falls.is_empty():
			_fall(delta)


# --- Dev ------------------------------------------------------------------------------------------

## Puts Lumi before a row of plates (--rime-row=N) and walks two rings into it; --rime-icicles: below a trestle.
func dev_show() -> void:
	place_all()
	print("[rime-fun] %d rows of plates" % rows.size())
	if rows.is_empty():
		return
	var put: GDScript = load("res://planet/planets/rime/fun/geysers.gd")
	var row: Array = rows[int(DevHooks.get_f("rime-row", 0.0)) % rows.size()]["plates"]
	var a: Vector3 = (row[0][0] as Transform3D).origin
	var b: Vector3 = (row[1][0] as Transform3D).origin
	var way: Vector3 = ((row[row.size() - 1][0] as Transform3D).origin - a).normalized()
	if DevHooks.has("rime-icicles"):
		put.call("dev_put", self, a - way * 3.0, way)
		await get_tree().create_timer(5.0).timeout
		var best := Vector3.INF
		for key: Vector3i in _frames:
			var at: Transform3D = _frames[key]["at"]
			if best == Vector3.INF or at.origin.distance_to(a) < best.distance_to(a):
				best = at.origin
		if best != Vector3.INF:
			put.call("dev_put", self, best - way * 3.4, way)
		return
	put.call("dev_put", self, b, way)
	while is_inside_tree():
		await get_tree().create_timer(1.2).timeout
		if not _near.is_empty():
			_ring(0, a, 0.0)
			_ring(1, lumi().global_position, 0.0)
