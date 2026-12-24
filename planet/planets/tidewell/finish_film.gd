extends Node3D
## [tw-finish] Tidewell at 100% clean: the tide comes in clean and the reef lights up.
## A short letterboxed film in the live world, at the base Lumi is at, on that base's own water
## (the round sea patch every Tidewell base stands in: sites.gd "SiteSea"). No words. Five shots:
##   1. lift    behind Lumi; the camera rises until the water lies open. A last grey film on it.
##   2. tide    high and wide: a clear tide line comes in across the water and the film draws back.
##   3. reef    low over the water: under the surface the reef lights up, a wave of soft colour
##              spreading out from the base; fish come back in small schools.
##   4. lights  from out on the water, looking back: the bell buoy tolls once, the base's lamps
##              come on, and far lights wake one after another along the horizon.
##   5. watch   behind Lumi again, where the film began, now over lit water. A dip to black, and
##              the game has the screen back; the reef's light stays a few seconds and fades.
## Everything the film shows is its own (finish_tide.gdshader on a copy of the sea's mesh, a
## MultiMesh of far lights, one lamp) and is gone with it: the world is not changed.
##
## Called by planet/planets/tidewell/hooks.gd:
##   static func finish(world: Node, ctx: Dictionary) -> Node:
##       return load("res://planet/planets/tidewell/finish_film.gd").play(world, ctx)
## ctx: planet, index, lumi, site (all optional here: Lumi is world.patch, the water is the nearest
## SiteSea). The node has `signal finished`, emitted once: when the film has played through, when
## it was skipped (Esc / B; Space / A pauses, as in the other films), or at once when there is
## nothing to play in. It is not emitted when the tree goes away under the film; the camera, the
## HUD, the controls, the music and the planet's clock are still handed back then.
## Numbers: planet/planets/tidewell/finish.json. Dev: tools/tw_finish_preview.gd (--tw-finish).

signal finished

const DIR := "res://planet/planets/tidewell/"
const DATA := "res://planet/planets/tidewell/finish.json"
const TIDE_SHADER := DIR + "finish_tide.gdshader"
const GLINT_SHADER := DIR + "finish_glint.gdshader"
const BELL := "amb_buoy"  ## the bell buoy's toll (audio/ambience.gd, Tidewell's own bed)
const SEA_NODE := "SiteSea"
const SEA_REACH_M: float = 130.0  ## a sea patch counts as Lumi's base within this of its middle
const SIDE_CLEAR_M: float = 0.2  ## a close camera stands over water or beach: ground no higher than this over the sea
const SUNSET_M: float = 14.0  # what facing the sunset is worth, in metres of open water
const SHORE_MAX_M: float = 34.0  # a shore farther off than this is not moved to in full
const SIDE_HIGH_M: float = 3.0
const BUSY_WAIT_S: float = 12.0  ## how long the film waits for another story picture to end

## True while the film owns the screen.
static var playing: bool = false
## The film that is being made ready, is playing or is fading its last light (else null).
static var current: Node = null
static var _data: Dictionary = {}

var world: Node
var ctx: Dictionary = {}
## "prep" building, "film" on screen, "after" the game has the screen back, "done".
var stage: String = "prep"
var skipped: bool = false
var emitted: int = 0  ## how often `finished` went out (never more than once)

var _t: float = 0.0
var _d: Dictionary = {}
var _shots: Array = []
var _total: float = 34.0
var _lumi: Node3D
var _c := Vector3.ZERO      # Lumi, when the film began
var _fb := Basis()          # x right, y up, -z out over the water
var _sea: MeshInstance3D    # the base's sea patch (null: no water here, the shots still play)
var _sea_inv := Transform3D()
var _sea_r: float = 48.0
var _reach: float = 40.0    # metres of water in front of the shore
var _yard := false           # the base stands on land inside its sea, not on decks
var _sunset := Vector2.ZERO    # where the sun goes down in the film, in the sea's plane
var _out: float = 0.0       # metres from Lumi to the shot's own ground: 0 on a deck over the water, more on a yard
var _bed: Image             # the sea's own bed map (R = metres of ground, in the site's plane)
var _bed_size: float = 1.0
var _sea_y: float = 0.14
var _side: Dictionary = {}  # shot index -> radians the camera is swung round Lumi
var _sheet: MeshInstance3D
var _mat: ShaderMaterial
var _schools: Array[Dictionary] = []
var _glints: MultiMeshInstance3D
var _glint_on := PackedFloat32Array()   # second each far light starts to come on
var _glint_col: Array[Color] = []
var _lamp: OmniLight3D
var _bell: AudioStreamPlayer
var _bell_task: int = -1
var _bell_made: Array = []
var _cam: Camera3D
var _prev_cam: Camera3D
var _layer: CanvasLayer
var _bars: Array[ColorRect] = []
var _fade: ColorRect
var _hint: Label
var _pauser: StoryPause
var _restored: bool = true  # nothing taken yet
var _hud_was: bool = true
var _hold_was: bool = false
var _hidden: Array[Array] = []  # [node, was visible, its process mode]
var _sky: SkyDirector
var _sky_spin: float = 0.0
var _sky_frozen: bool = false
var _cues: Dictionary = {}
var _low: bool = false


## Plays the film in `w` (the round world's scene). Always returns a node with `finished`: the one
## already playing if there is one.
static func play(w: Node, p_ctx: Dictionary = {}) -> Node:
	if current != null and is_instance_valid(current) and not current.is_queued_for_deletion() and str(current.get("stage")) in ["prep", "film"]:
		return current
	var f: Node3D = (load(DIR + "finish_film.gd") as GDScript).new()
	f.name = "TidewellFinish"
	f.set("world", w)
	f.set("ctx", p_ctx)
	current = f
	var host: Node = w if is_instance_valid(w) and w.is_inside_tree() else (Engine.get_main_loop() as SceneTree).root
	host.add_child(f)
	return f


## The film's numbers (planet/planets/tidewell/finish.json).
static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if d is Dictionary:
			_data = d
	return _data


## The shot playing at second `t` (its index in `shots`).
static func shot_at(shots: Array, t: float) -> int:
	var i: int = 0
	for k: int in shots.size():
		if t >= float(shots[k][1]):
			i = k
	return i


## Where the tide line stands at second `t`, in metres out from Lumi (it comes in, so it falls):
## `reach` + lead out past the water's edge until from_s, at Lumi (0) at reach_s, then on through
## the rest of the water behind him.
static func front_at(cfg: Dictionary, reach: float, t: float) -> float:
	var from_s: float = float(cfg.get("from_s", 6.6))
	var reach_s: float = maxf(from_s + 0.1, float(cfg.get("reach_s", 14.2)))
	var far: float = reach + float(cfg.get("lead_m", 10.0))
	if t <= from_s:
		return far
	if t <= reach_s:
		return far * (1.0 - (t - from_s) / (reach_s - from_s))
	return -(t - reach_s) * float(cfg.get("past_mps", 16.0))


## Which way the film looks out over the water, in the sea patch's own plane. `at`: Lumi from the
## patch's middle; `r`: the patch's radius; `facing`: where Lumi looks (unit, may be zero);
## `open_m`: metres to the first wall along a heading (Callable(Vector2) -> float), or null.
## The heading with the longest clear water in front wins; one that runs back across the middle
## of the base (its decks and sheds) counts for less; Lumi's own heading breaks a tie.
## Returns [heading, metres of water in front].
static func pick_seaward(at: Vector2, r: float, facing: Vector2, open_m: Variant = null) -> Array:
	var runs := PackedFloat32Array()
	var dirs := PackedVector2Array()
	for k: int in 16:
		var a: float = TAU * float(k) / 16.0
		var u := Vector2(cos(a), sin(a))
		# From `at` along u to the rim: |at + u t| = r.
		var b: float = at.dot(u)
		var disc: float = b * b - (at.length_squared() - r * r)
		var run: float = maxf(0.0, -b + sqrt(disc)) if disc > 0.0 else 0.0
		if open_m is Callable:
			run = minf(run, float((open_m as Callable).call(u)))
		runs.append(run)
		dirs.append(u)
	var best := Vector2(0, -1)
	var best_score: float = -INF
	var best_run: float = 0.0
	for k: int in 16:
		var u: Vector2 = dirs[k]
		# Open water to both sides counts too: the middle of a clear stretch, not its edge.
		var score: float = (runs[(k + 14) % 16] + 2.0 * runs[(k + 15) % 16] + 3.0 * runs[k] + 2.0 * runs[(k + 1) % 16] + runs[(k + 2) % 16]) / 9.0
		if at.dot(u) < 0.0 and absf(at.x * u.y - at.y * u.x) < 14.0 and at.length() > 14.0:
			score -= 30.0  # across the middle of the base
		score += 3.0 * u.dot(facing)
		if score > best_score:
			best_score = score
			best = u
			best_run = runs[k]
	return [best, best_run]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_d = data()
	_shots = _d.get("shots", []) as Array
	_total = float(_d.get("total_s", 34.0))
	_low = Settings.quality <= Settings.Quality.LOW
	_lumi = ctx.get("lumi") as Node3D if ctx.get("lumi") is Node3D else null
	if _lumi == null and is_instance_valid(world) and world.get("patch") is Node3D:
		_lumi = world.get("patch")
	if _lumi == null or not is_instance_valid(_lumi) or not _lumi.is_inside_tree() or _shots.is_empty():
		print("[tw-finish] nothing to play in: finished")
		_finish_empty.call_deferred()
		return
	_prepare()


func _finish_empty() -> void:
	stage = "done"
	_emit()
	queue_free()


func _emit() -> void:
	if emitted == 0:
		emitted += 1
		finished.emit()


## True until the game has the screen back (tools/intro_capture.gd asks).
func busy() -> bool:
	return stage in ["prep", "film"]


# --- Getting ready (the game plays on; a step a frame) -------------------------------------------

func _prepare() -> void:
	var tree: SceneTree = get_tree()
	print("[tw-finish] prepare")
	_find_sea()
	_frame_of_film()
	await tree.process_frame
	if not _alive():
		return
	_build_sheet()
	await tree.process_frame
	if not _alive():
		return
	_build_glints()
	_build_lamp()
	_build_bell()
	await tree.process_frame
	if not _alive():
		return
	_build_screen()
	# The sheet and the far lights are drawn (showing nothing) for a few frames under the game's
	# own camera, so their shaders are compiled before the cut.
	for i: int in maxi(2, int(_d.get("prep_frames", 4))):
		await tree.process_frame
		if not _alive():
			return
	var waited: float = 0.0
	while StoryScene.busy(world) and waited < BUSY_WAIT_S:
		await tree.create_timer(0.5).timeout
		if not _alive():
			return
		waited += 0.5
	_begin()


func _alive() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(_lumi) and stage == "prep"


## The base's sea patch: the SiteSea nearest Lumi (under ctx.site when that is a node).
func _find_sea() -> void:
	var root: Node = ctx.get("site") as Node if ctx.get("site") is Node else world
	if not is_instance_valid(root):
		return
	var best: float = SEA_REACH_M
	for n: Node in root.find_children(SEA_NODE, "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var d: float = mi.global_position.distance_to(_lumi.global_position)
		if d < best:
			best = d
			_sea = mi
	if _sea == null and root != world:  # the site given has none: look wider
		ctx.erase("site")
		_find_sea()


func _frame_of_film() -> void:
	_c = _lumi.global_position
	var up: Vector3 = WorldUp.at(world, _c)
	var ahead: Vector3 = Vector3.ZERO
	if _lumi.has_method("forward"):
		ahead = (_lumi.call("forward") as Vector3).slide(up)
	if ahead.length() < 0.1:
		ahead = (-_lumi.global_basis.z).slide(up)
	if ahead.length() < 0.1:
		ahead = up.cross(Vector3.RIGHT) if absf(up.dot(Vector3.RIGHT)) < 0.9 else up.cross(Vector3.FORWARD)
	ahead = ahead.normalized()
	var sea_dir: Vector3 = ahead
	if _sea != null:
		_sea_inv = _sea.global_transform.affine_inverse()
		up = _sea.global_basis.y.normalized()
		var site: Node = _sea.get_parent()
		while site != null and site.get("radius") == null:
			site = site.get_parent()
		_yard = site != null and site.get("land") != null and not site.get("land").is_empty()
		_sea_r = float(site.get("radius")) if site != null else _sea.mesh.get_aabb().size.x * 0.5
		var sea_mat: ShaderMaterial = _sea.material_override as ShaderMaterial
		if sea_mat and sea_mat.get_shader_parameter("near_tex") is Texture2D:
			_bed = (sea_mat.get_shader_parameter("near_tex") as Texture2D).get_image()
			_bed_size = maxf(1.0, float(sea_mat.get_shader_parameter("near_size")))
			if sea_mat.get_shader_parameter("sea_y") is float:
				_sea_y = sea_mat.get_shader_parameter("sea_y")
		var at3: Vector3 = _sea_inv * _c
		var f3: Vector3 = _sea_inv.basis * ahead
		var sd: Variant = world.get("sky_director")
		if sd is SkyDirector:
			var hour: float = float((_d.get("sky", {}) as Dictionary).get("hour_from", 0.682))
			var s3: Vector3 = _sea_inv.basis * ((sd as SkyDirector).sky_frame * SkyDirector.sphere_sun_dir((sd as SkyDirector).phase_for(hour, _c)))
			_sunset = Vector2(s3.x, s3.z).normalized()
		var pick: Array = pick_seaward(Vector2(at3.x, at3.z), _sea_r, Vector2(f3.x, f3.z).normalized(), _view_m)
		var u: Vector2 = pick[0]
		_out = shore_shift(_shore(u))
		if DevHooks.has("tw-finish-log"):  # dev: the open water along each of the 16 headings
			var runs: Array[int] = []
			for k: int in 16:
				runs.append(int(_open_m(Vector2(cos(TAU * k / 16.0), sin(TAU * k / 16.0)))))
			print("[tw-finish] sunset %s, open water by heading %s, Lumi at %s facing %s, picked %s" % [_sunset, runs, Vector2(at3.x, at3.z), Vector2(f3.x, f3.z), u])
		_reach = clampf((_open_m(u) + _shore(u) if _yard else float(pick[1])) - _out, 14.0, 90.0)
		sea_dir = (_sea.global_basis * Vector3(u.x, 0.0, u.y)).slide(up).normalized()
	_fb = Basis.looking_at(sea_dir, up)
	print("[tw-finish] water %s, %d m of it, the shore %d m from Lumi" % ["found (r %d m)" % int(_sea_r) if _sea else "not found", int(_reach), int(_out)])


## Metres from Lumi along a heading in the sea's plane to where open water begins and stays: past
## the yard he stands on (it lies a little under the sea, inside its bund), or the deck.
func _shore(u: Vector2) -> float:
	var at3: Vector3 = _sea_inv * _c
	var at := Vector2(at3.x, at3.z)
	var w3: World3D = _lumi.get_world_3d()
	if w3 == null or w3.direct_space_state == null:
		return 0.0
	var wet_from: float = 0.0
	var d: float = 0.0
	while d <= SHORE_MAX_M:
		if not _is_open(w3, at + u * d):
			wet_from = d + 1.0
		elif d - wet_from >= 8.0 and not _yard:
			break  # an islet farther out is not the shore
		d += 1.0
	return wet_from


## How far the shots over the water move out for a shore that far off: some metres short of
## it, so the beach still edges the picture.
static func shore_shift(shore_m: float) -> float:
	return clampf(shore_m - 10.0, 0.0, SHORE_MAX_M)


## What a heading is worth to the film: its open water, less where the rocket's pad stands in it
## (a low deck the rays below take for water). A yard has water on every side: the film looks
## toward the sunset there.
func _view_m(u: Vector2) -> float:
	var open: float = _open_m(u) + (SUNSET_M * maxf(0.0, u.dot(_sunset)) if _yard else 0.0)
	var site: Node = _sea.get_parent()
	while site != null and not site.has_method("anchors"):
		site = site.get_parent()
	if not _yard or site == null or not (site.call("anchors") as Dictionary).has("rocket_pad"):
		return open
	var pad: Vector3 = _sea_inv * ((site as Node3D).global_transform * ((site.call("anchors")["rocket_pad"] as Array)[0] as Vector3))
	var at: Vector3 = _sea_inv * _c
	var to := Vector2(pad.x - at.x, pad.z - at.z)
	return open * smoothstep(0.35, 0.8, absf(u.angle_to(to)))


## Metres of open water from Lumi along a heading in the sea's plane: rays straight down every
## few metres (and a little to each side) find the decks, sheds and islets standing in it; the
## first metres are Lumi's own footing (a whole yard, at some bases) and do not count against it.
func _open_m(u: Vector2) -> float:
	var w3: World3D = _lumi.get_world_3d()
	if w3 == null or w3.direct_space_state == null:
		return 1e6
	var at: Vector3 = _sea_inv * _c
	var side := Vector2(-u.y, u.x)
	var open: float = 0.0
	var first: float = maxf(6.0, _shore(u) + 2.0)
	var d: float = first
	while d <= first + 54.0:
		var clear: int = 0
		for off: float in [-5.0, 0.0, 5.0]:
			var q2: Vector2 = Vector2(at.x, at.z) + u * d + side * off
			if _is_open(w3, q2):
				clear += 1
		if clear == 3:
			open += 4.0
		elif clear < 2 and d > first + 8.0:
			break
		d += 4.0
	# From a yard only the water counts, so the film turns from a pier or pad that runs far out.
	return minf(open, maxf(0.0, _sea_r - _shore(u))) if _yard else open


## True where nothing solid stands over the water at a point of the sea's plane.
func _is_open(w3: World3D, at: Vector2) -> bool:
	if _ground(at) >= -0.25:
		return false
	var up: Vector3 = _sea.global_basis.y.normalized()
	var p: Vector3 = _sea.global_transform * Vector3(at.x, 0.0, at.y)
	var q := PhysicsRayQueryParameters3D.create(p + up * 30.0, p - up * 0.2)
	if _lumi is CollisionObject3D:
		q.exclude = [(_lumi as CollisionObject3D).get_rid()]
	var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
	return hit.is_empty() or ((hit["position"] as Vector3) - p).dot(up) < 0.3


## The ground at a point of the sea's plane, in metres over the water (below 0: water there).
func _ground(at: Vector2) -> float:
	if _bed == null or _bed.is_empty():
		return -10.0
	var uv: Vector2 = at / _bed_size + Vector2(0.5, 0.5)
	if uv.x < 0.0 or uv.y < 0.0 or uv.x >= 1.0 or uv.y >= 1.0:
		return -10.0
	return _bed.get_pixel(int(uv.x * _bed.get_width()), int(uv.y * _bed.get_height())).r - _sea_y


## A camera spot kept over the islets (they have no walls a ray would find).
func _over_ground(pos: Vector3) -> Vector3:
	if _sea == null or _bed == null:
		return pos
	var l: Vector3 = _sea_inv * pos
	var low: float = _ground(Vector2(l.x, l.z)) + 1.5
	if l.y >= low:
		return pos
	return _sea.global_transform * Vector3(l.x, low, l.z)


## The sheet over the water: the sea's own mesh again, a few centimetres up.
func _build_sheet() -> void:
	if _sea == null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = load(TIDE_SHADER) as Shader
	var at3: Vector3 = _sea_inv * _c
	var d3: Vector3 = _sea_inv.basis * (-_fb.z)
	var dir := Vector2(d3.x, d3.z).normalized()
	var origin := Vector2(at3.x, at3.z) + dir * _out
	var reef: Dictionary = _d.get("reef", {})
	_mat.set_shader_parameter("origin", origin)
	_mat.set_shader_parameter("dir", dir)
	_mat.set_shader_parameter("reef_from", origin + dir * float(reef.get("ahead_m", 12.0)))
	_mat.set_shader_parameter("radius", _sea_r)
	_mat.set_shader_parameter("detail", 0.0 if _low else 1.0)
	_mat.set_shader_parameter("reef_gain", float(reef.get("gain_low" if _low else "gain", 1.0)))
	var sea_mat: ShaderMaterial = _sea.material_override as ShaderMaterial
	if sea_mat:
		var bed: Variant = sea_mat.get_shader_parameter("near_tex")
		if bed is Texture2D:
			_mat.set_shader_parameter("bed_tex", bed)
			_mat.set_shader_parameter("bed_size", float(sea_mat.get_shader_parameter("near_size")))
			_mat.set_shader_parameter("has_bed", true)
		for key: String in ["swell_amp", "sea_y"]:
			var v: Variant = sea_mat.get_shader_parameter(key)
			if v is float:
				_mat.set_shader_parameter(key, v)
	# The schools: where each is when the fish come, and where it is heading.
	var fish: Dictionary = _d.get("fish", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341
	var side := Vector2(-dir.y, dir.x)
	for i: int in int(fish.get("schools_low" if _low else "schools", 4)):
		var from: Vector2 = origin + dir * (12.0 + 5.5 * float(i) + rng.randf_range(-1.5, 1.5)) + side * (rng.randf_range(4.0, 9.0) * (-1.0 if i % 2 == 0 else 1.0))
		var head: Vector2 = (side * (1.0 if i % 2 == 0 else -1.0) + dir * rng.randf_range(-0.35, 0.35)).normalized()
		_schools.append({"from": from, "head": head, "n": float(rng.randi_range(5, 7)), "turn": rng.randf_range(-0.05, 0.05)})
	_sheet = MeshInstance3D.new()
	_sheet.name = "TideSheet"
	_sheet.mesh = _sea.mesh
	_sheet.material_override = _mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sheet.top_level = true
	add_child(_sheet)
	_sheet.global_transform = _sea.global_transform
	_set_sheet(0.0)


## Far lights round the horizon: other bases' lamps and lighthouse lanterns, seen over the land.
func _build_glints() -> void:
	var cfg: Dictionary = _d.get("lights", {})
	var n: int = int(cfg.get("count_low" if _low else "count", 20))
	if n <= 0:
		return
	var dist: Array = cfg.get("dist_m", [215.0, 300.0])
	var high: Array = cfg.get("height_m", [9.0, 15.0])
	var warm: Array = cfg.get("warm", [1.0, 0.78, 0.46])
	var house: Array = cfg.get("house", [0.86, 0.94, 1.0])
	var every: int = maxi(2, int(cfg.get("house_every", 4)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = n
	var order: Array[int] = []
	for i: int in n:
		order.append(i)
	rng.seed = 4477
	for i: int in range(n - 1, 0, -1):  # they wake in no order
		var j: int = rng.randi_range(0, i)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	_glint_on.resize(n)
	var up: Vector3 = _fb.y
	for i: int in n:
		var a: float = TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(n)
		var d: float = rng.randf_range(float(dist[0]), float(dist[1]))
		var h: float = rng.randf_range(float(high[0]), float(high[1]))
		var p: Vector3 = _c + _fb * Vector3(sin(a) * d, 0.0, -cos(a) * d)
		# Heights are over the base's own level plane: its pad is flat for a long way and the globe
		# falls away behind the rim, so a light on the ground out there would be under the skyline.
		p += up * h
		var is_house: bool = i % every == 0
		var size: float = float(cfg.get("house_size_m" if is_house else "size_m", 5.5)) * rng.randf_range(0.85, 1.15)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), p))
		var c: Array = house if is_house else warm
		_glint_col.append(Color(float(c[0]), float(c[1]), float(c[2])) * rng.randf_range(0.8, 1.0))
		mm.set_instance_color(i, Color(_glint_col[i], 0.0))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
		_glint_on[i] = float(cfg.get("at_s", 23.3)) + float(order[i]) * float(cfg.get("every_s", 0.24))
	var m := ShaderMaterial.new()
	m.shader = load(GLINT_SHADER) as Shader
	_glints = MultiMeshInstance3D.new()
	_glints.name = "FarLights"
	_glints.multimesh = mm
	_glints.material_override = m
	_glints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glints.top_level = true
	_glints.extra_cull_margin = 16000.0  # drawn from the first frame, wherever the camera looks
	add_child(_glints)
	_glints.global_transform = Transform3D.IDENTITY


## The base's own lamps coming on: one warm light over its decks, on High and Ultra only (a
## light more is a pass more for everything it reaches; the base's lanterns are lit anyway).
func _build_lamp() -> void:
	if Settings.quality < Settings.Quality.HIGH:
		return
	var cfg: Dictionary = _d.get("lights", {})
	_lamp = OmniLight3D.new()
	_lamp.name = "BaseLamp"
	_lamp.light_color = Color(1.0, 0.86, 0.66)
	_lamp.light_energy = 0.0
	_lamp.omni_range = float(cfg.get("base_range_m", 34.0))
	_lamp.omni_attenuation = 1.4
	_lamp.shadow_enabled = false
	_lamp.top_level = true
	add_child(_lamp)
	var mid: Vector3 = _sea.global_position if _sea != null else _c
	# Over the base's decks: behind Lumi as he looks out, a little toward him so it reaches him.
	_lamp.global_position = (mid + _fb.z * 8.0).lerp(_c, 0.25) + _fb.y * float(cfg.get("base_height_m", 5.5))


## The bell buoy's toll: Tidewell's ambience has made it already; else it is made on a worker.
func _build_bell() -> void:
	_bell = AudioStreamPlayer.new()
	_bell.name = "Bell"
	_bell.bus = &"Ambience" if AudioServer.get_bus_index(&"Ambience") >= 0 else &"Master"
	add_child(_bell)
	var scr: Script = load("res://audio/ambience.gd") as Script
	if scr == null:
		return
	var cache: Variant = scr.get("_shot_cache")
	if cache is Dictionary and (cache as Dictionary).get(BELL) is Array and not ((cache as Dictionary)[BELL] as Array).is_empty():
		_bell.stream = ((cache as Dictionary)[BELL] as Array)[0] as AudioStream
		return
	_bell_task = WorkerThreadPool.add_task(func() -> void:
		_bell_made = scr.call("_shot_list", BELL) as Array)


func _bell_ready() -> void:
	if _bell_task >= 0 and WorkerThreadPool.is_task_completed(_bell_task):
		WorkerThreadPool.wait_for_task_completion(_bell_task)
		_bell_task = -1
		if not _bell_made.is_empty():
			_bell.stream = _bell_made[0] as AudioStream


func _build_screen() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 25
	_layer.visible = false
	add_child(_layer)
	for top: bool in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.anchor_right = 1.0
		r.anchor_top = 0.0 if top else 1.0
		r.anchor_bottom = 0.0 if top else 1.0
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(r)
		_bars.append(r)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fade)
	_hint = UITheme.label("", 12, Color(1, 1, 1, 0.55))
	Settings.bind_text(_hint, func() -> String: return StoryPause.hint())
	_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint.offset_left = -320
	_hint.offset_right = -24
	_hint.offset_top = 24
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	StoryPause.dress(_hint, 0.55)
	_layer.add_child(_hint)
	_pauser = StoryPause.new()
	add_child(_pauser)


# --- The film -------------------------------------------------------------------------------------

func _begin() -> void:
	stage = "film"
	playing = true
	_restored = false
	add_to_group(StoryScene.FILMS)  # every other story picture waits (StoryScene.busy)
	Subtitles.film_hold(true)  # toasts earned in these seconds are shown after the film
	print("[tw-finish] film: %d shots, %.0f s%s" % [_shots.size(), _total, ", Low" if _low else ""])
	_layer.visible = true
	for i: int in _bars.size():
		create_tween().tween_property(_bars[i], "offset_bottom" if i == 0 else "offset_top", 70.0 if i == 0 else -70.0, 0.8)
	if world.get("music") != null and world.get("music").has_method("set_cinematic"):
		world.get("music").call("set_cinematic", true)
	var hud: Variant = world.get("hud")
	if hud is CanvasLayer:
		_hud_was = (hud as CanvasLayer).visible
		(hud as CanvasLayer).visible = false
	StoryScene.set_input(world, false)
	# Out of the picture: the objective's beam and outlines (they are 3D, and show themselves again
	# every frame, so they are stopped as well as hidden).
	for n: Node in VerdanceEnding.guide_marks(world):
		if n is Node3D:
			_hidden.append([n, (n as Node3D).visible, n.process_mode])
			n.process_mode = Node.PROCESS_MODE_DISABLED
			(n as Node3D).visible = false
			if n is Waypoint:
				n.set("_alpha", 0.0)
			var edge: Variant = n.get("arrow")
			if edge is CanvasItem:
				(edge as CanvasItem).visible = false
			for l: Node in n.get_children():
				if l is CanvasLayer:
					_hidden.append([l, (l as CanvasLayer).visible, l.process_mode])
					(l as CanvasLayer).visible = false
	if _lumi.get("cine_hold") != null:  # Lumi stands still and does not doze off
		_hold_was = bool(_lumi.get("cine_hold"))
		_lumi.set("cine_hold", true)
	var sd: Variant = world.get("sky_director")
	if sd is SkyDirector and (sd as SkyDirector).sphere:
		_sky = sd
		_sky_spin = _sky.spin
		_sky_frozen = _sky.frozen
		_sky.frozen = true
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_cam.near = 0.12
	if _prev_cam:
		_cam.attributes = _prev_cam.attributes
		_cam.environment = _prev_cam.environment
	add_child(_cam)
	_cam.top_level = true
	_cam.current = true
	_frame(0.0)
	if DevHooks.has("intro-frames"):  # dev: the film as a frame sequence (tools/intro_capture.gd)
		var cap: Node = DevHooks.tool("intro_capture").new()
		cap.intro = self
		add_child(cap)


func _process(delta: float) -> void:
	if stage != "film":
		return
	var before: float = _t
	_t += delta
	_bell_ready()
	for i: int in _shots.size():
		if _crossed(before, float(_shots[i][1])) or (i == 0 and before == 0.0):
			print("[tw-finish] %5.1f s  %s" % [float(_shots[i][1]), str(_shots[i][0])])
	var snd: Dictionary = _d.get("sound", {})
	var tide: Dictionary = _d.get("tide", {})
	var reef: Dictionary = _d.get("reef", {})
	var fish: Dictionary = _d.get("fish", {})
	var bell: Dictionary = _d.get("bell", {})
	var lights: Dictionary = _d.get("lights", {})
	if _crossed(before, float(tide.get("from_s", 6.6))):
		print("[tw-finish] %5.1f s  the tide line comes in" % _t)
	var own: bool = false  # the film's own recordings are in the game
	for c: Array in snd.get("cues", []):
		if not Audio.has_sound(str(c[1])):
			continue
		own = true
		if _crossed(before, float(c[0])) or (before == 0.0 and float(c[0]) == 0.0):
			Audio.film_cue(str(c[1]), 1.0, 0.0)
	if not own and _crossed(before, float(snd.get("tide_at_s", 7.4))):
		var cue: Array = snd.get("tide", ["whoosh", 0.55, -13.0])
		Audio.film_cue(str(cue[0]), float(cue[1]), float(cue[2]))
	if _crossed(before, float(reef.get("at_s", 14.6))):
		print("[tw-finish] %5.1f s  the reef lights up" % _t)
	if _crossed(before, float(snd.get("reef_at_s", 15.0))) and str(snd.get("reef_sting", "")) != "":
		Audio.music_sting(str(snd["reef_sting"]))
	if _crossed(before, float(fish.get("at_s", 16.2))):
		print("[tw-finish] %5.1f s  fish return (%d schools)" % [_t, _schools.size()])
	if _crossed(before, float(bell.get("at_s", 22.9))):
		print("[tw-finish] %5.1f s  the bell buoy rings%s" % [_t, "" if own or (_bell and _bell.stream) else " (no bell sound here)"])
		if not own and _bell and _bell.stream:
			_bell.volume_db = float(bell.get("db", -7.0))
			_bell.pitch_scale = float(bell.get("pitch", 0.94))
			_bell.play()
	if _crossed(before, float(lights.get("at_s", 23.3))):
		print("[tw-finish] %5.1f s  the lights come on (%d far, %s)" % [_t, _glint_on.size(), "base lamp" if _lamp else "no base lamp"])
	_frame(minf(_t, _total))
	if _t >= _total:
		_end()


func _crossed(before: float, at: float) -> bool:
	return before < at and _t >= at


## Everything at second `t`.
func _frame(t: float) -> void:
	var i: int = shot_at(_shots, t)
	var s: Array = _shots[i]
	var t1: float = float(_shots[i + 1][1]) if i + 1 < _shots.size() else _total
	var u: float = clampf((t - float(s[1])) / maxf(0.01, t1 - float(s[1])), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	if Settings.reduced_motion:
		e = 0.6
	var yaw: float = _side_of(i)
	var turn := Basis(Vector3.UP, yaw)
	var shift: Array = (_d.get("shore", {}) as Dictionary).get(str(s[0]), [0.0, 0.0])
	var pos: Vector3 = _c + _fb * (turn * _v3(s[2]).lerp(_v3(s[3]), e) + Vector3(0.0, 0.0, -_out * float(shift[0])))
	if s.size() > 8 and int(s[8]) == 1:
		pos = _clear(pos)
	pos = _over_ground(pos)
	# Swung round to Lumi's side the camera looks less far out, so he stays in the picture.
	var look: Vector3 = _c + _fb * Vector3(0.0, 0.0, -_out * float(shift[1])) + _fb * _v3(s[4]).lerp(_v3(s[5]), e).lerp(Vector3(0.0, 1.0, 0.0), minf(0.8, absf(yaw) / (PI * 0.5)))
	if is_instance_valid(_cam):
		_cam.global_position = pos
		if not pos.is_equal_approx(look):
			_cam.look_at(look, _fb.y)
		_cam.fov = lerpf(float(s[6]), float(s[7]), e)
	if _sky and is_instance_valid(_sky):
		var sky: Dictionary = _d.get("sky", {})
		_sky.spin = _sky.phase_for(lerpf(float(sky.get("hour_from", 0.716)), float(sky.get("hour_to", 0.758)), t / _total), _c)
	_set_sheet(t)
	_set_lights(t)
	var lumi: Dictionary = _d.get("lumi", {})
	var model: PatchModel = _lumi.get("model") as PatchModel if is_instance_valid(_lumi) else null
	if model:
		model.look_toward(_c + _fb * Vector3(0.0, 1.0, -30.0) if t > float(lumi.get("look_at_s", 2.4)) else null)
		var hs: Array = lumi.get("happy_s", [14.0, 22.0])
		model.set_happy(lerpf(float(lumi.get("happy_from", 0.5)), float(lumi.get("happy_to", 1.0)), smoothstep(float(hs[0]), float(hs[1]), t)))
	var fade: Dictionary = _d.get("fade", {})
	if _fade:
		_fade.color.a = smoothstep(_total - float(fade.get("out_s", 0.9)), _total - 0.05, t)


## A close shot (one that keeps clear of walls) stands behind Lumi; where an islet rises there,
## the camera is swung round him to the nearest side that has water under it. Radians, per shot.
func _side_of(i: int) -> float:
	if _side.has(i):
		return _side[i]
	var s: Array = _shots[i]
	var best: float = 0.0
	if _bed != null and s.size() > 8 and int(s[8]) == 1:
		var least: float = INF
		for deg: float in [0.0, 35.0, -35.0, 70.0, -70.0, 105.0, -105.0]:
			var turn := Basis(Vector3.UP, deg_to_rad(deg))
			var lift: float = -10.0
			for v: Variant in [s[2], s[3]]:
				if _v3(v).y > SIDE_HIGH_M:
					continue  # up there no islet is in the way
				for k: float in [1.0, 0.5]:  # under the camera, and half way to Lumi
					var l: Vector3 = _sea_inv * (_c + _fb * (turn * _v3(v)) * k)
					lift = maxf(lift, _ground(Vector2(l.x, l.z)))
			if lift < least - 0.05:
				least = lift
				best = deg_to_rad(deg)
			if lift <= SIDE_CLEAR_M:
				break
	_side[i] = best
	if best != 0.0:
		print("[tw-finish] shot %s: the camera swings %d degrees round Lumi (an islet behind him)" % [str(s[0]), int(round(rad_to_deg(best)))])
	return best


static func _v3(v: Variant) -> Vector3:
	if v is Vector3:
		return v
	var a: Array = v as Array
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## The sheet's uniforms at second `t` (after the film: `t` runs on and the reef's light goes out).
func _set_sheet(t: float) -> void:
	if _mat == null:
		return
	var film: Dictionary = _d.get("film", {})
	var tide: Dictionary = _d.get("tide", {})
	var reef: Dictionary = _d.get("reef", {})
	var fish: Dictionary = _d.get("fish", {})
	var front: float = front_at(tide, _reach, t)
	var gone: float = -(_sea_r * 2.0 + 30.0)  # the line has left the water
	var line_k: float = smoothstep(0.0, 1.2, t - float(tide.get("from_s", 6.6)) + 0.6) * (1.0 - smoothstep(gone * 0.6, gone, front))
	_mat.set_shader_parameter("front", front)
	var on: float = 1.0 if stage in ["prep", "film"] else 0.0  # after the film only the reef's light is left
	_mat.set_shader_parameter("film", smoothstep(0.0, float(film.get("in_s", 1.4)), t) * on)
	_mat.set_shader_parameter("line", line_k * on)
	var reef_t: float = t - float(reef.get("at_s", 14.6))
	_mat.set_shader_parameter("reef", smoothstep(0.0, 1.6, reef_t) * _after_k)
	_mat.set_shader_parameter("reef_r", maxf(0.0, reef_t) * float(reef.get("mps", 9.0)))
	var fish_t: float = t - float(fish.get("at_s", 16.2))
	_mat.set_shader_parameter("fish_k", smoothstep(0.0, float(fish.get("in_s", 1.6)), fish_t) * _after_k)
	var arr: Array = []
	for sc: Dictionary in _schools:
		var head: Vector2 = (sc["head"] as Vector2).rotated(float(sc["turn"]) * maxf(0.0, fish_t))
		var p: Vector2 = (sc["from"] as Vector2) + head * (float(fish.get("mps", 1.15)) * (fish_t - 3.0))
		arr.append(Vector4(p.x, p.y, atan2(head.y, head.x), float(sc["n"])))
	while arr.size() < 4:
		arr.append(Vector4.ZERO)
	_mat.set_shader_parameter("schools", arr)


var _after_k: float = 1.0  # 1 in the film; falls to 0 as the reef's light goes out after it


func _set_lights(t: float) -> void:
	var cfg: Dictionary = _d.get("lights", {})
	if _glints and is_instance_valid(_glints):
		var up_s: float = maxf(0.05, float(cfg.get("up_s", 1.1)))
		for i: int in _glint_on.size():
			_glints.multimesh.set_instance_color(i, Color(_glint_col[i], smoothstep(0.0, 1.0, (t - _glint_on[i]) / up_s)))
	if _lamp and is_instance_valid(_lamp):
		_lamp.light_energy = float(cfg.get("base_energy", 1.5)) * smoothstep(0.0, 1.0, (t - float(cfg.get("base_at_s", 23.0))) / maxf(0.05, float(cfg.get("base_up_s", 2.4))))


## The camera pulled in to just before the first wall between Lumi and where it wants to stand.
func _clear(want: Vector3) -> Vector3:
	var w3: World3D = _lumi.get_world_3d() if is_instance_valid(_lumi) else null
	if w3 == null or w3.direct_space_state == null:
		return want
	var from: Vector3 = _c + _fb.y * 1.0
	var dir: Vector3 = (want - from).normalized()
	var ex: Array[RID] = []
	if _lumi is CollisionObject3D:
		ex.append((_lumi as CollisionObject3D).get_rid())
	var near_d: float = INF
	for pair: Array in [[from + dir * 0.6, want], [want, from + dir * 0.6]]:
		var q := PhysicsRayQueryParameters3D.create(pair[0], pair[1])
		q.exclude = ex
		var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			near_d = minf(near_d, from.distance_to(hit["position"] as Vector3))
	if near_d == INF:
		return want
	return from + dir * maxf(1.6, near_d - 0.4)


func _input(event: InputEvent) -> void:
	if stage != "film":
		return
	if StoryPause.is_pause_event(event):
		get_viewport().set_input_as_handled()
		_pauser.toggle()
	elif StoryPause.is_skip_event(event):
		get_viewport().set_input_as_handled()
		if _t >= 1.0:
			skip()
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		get_viewport().set_input_as_handled()  # the world's keys do nothing behind the film


## Ends the film now (Esc / B).
func skip() -> void:
	if stage != "film":
		return
	_pauser.set_paused(false)
	skipped = true
	Audio.stop_film_cues()
	if _bell and _bell.playing:
		create_tween().tween_property(_bell, "volume_db", -60.0, 0.25)
	_end()


func _end() -> void:
	if stage != "film":
		return
	stage = "after"
	_restore()
	print("[tw-finish] film done%s" % (" (skipped)" if skipped else ""))
	print("[tw-finish] finished")
	_emit()
	# The picture comes back from black; the reef's light stays a little and goes out.
	var fade: Dictionary = _d.get("fade", {})
	var reef: Dictionary = _d.get("reef", {})
	_fade.color.a = 1.0
	var linger: float = 1.2 if skipped else maxf(0.5, float(reef.get("linger_s", 7.0)))
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_fade, "color:a", 0.0, float(fade.get("in_s", 0.7)))
	tw.tween_method(_after, 0.0, 1.0, linger)
	tw.chain().tween_callback(_done)


func _after(k: float) -> void:
	_after_k = 1.0 - smoothstep(0.25, 1.0, k)
	_t += get_process_delta_time()
	_set_sheet(_t)


func _done() -> void:
	stage = "done"
	if current == self:
		current = null
	queue_free()


## Hands back everything the film took. Safe to call twice, and with the tree going away.
func _restore() -> void:
	if _restored:
		return
	_restored = true
	playing = false
	Subtitles.film_hold(false)
	if is_in_group(StoryScene.FILMS):
		remove_from_group(StoryScene.FILMS)
	if _pauser and is_instance_valid(_pauser):
		_pauser.set_paused(false)
	if _hint:
		_hint.visible = false
	for r: ColorRect in _bars:
		r.visible = false
	for h: Array in _hidden:
		if is_instance_valid(h[0]):
			(h[0] as Node).process_mode = h[2]
			(h[0] as Node).set("visible", h[1])
	_hidden.clear()
	if _sky and is_instance_valid(_sky):  # the planet's clock goes on from where it stood
		_sky.spin = _sky_spin
		_sky.frozen = _sky_frozen
	if _glints and is_instance_valid(_glints):
		_glints.queue_free()
	if _lamp and is_instance_valid(_lamp):
		_lamp.queue_free()
	# The line and the grey film never outlive the film; the reef's light does (see _end).
	if _mat:
		_mat.set_shader_parameter("film", 0.0)
		_mat.set_shader_parameter("line", 0.0)
	if is_instance_valid(_lumi):
		var model: PatchModel = _lumi.get("model") as PatchModel
		if model:
			model.look_toward(null)
			model.set_happy(0.5)
		if _lumi.get("cine_hold") != null:
			_lumi.set("cine_hold", _hold_was)
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if _cam and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if is_instance_valid(world):
		var hud: Variant = world.get("hud")
		if hud is CanvasLayer:
			(hud as CanvasLayer).visible = _hud_was
		StoryScene.set_input(world, true)
		if world.get("music") != null and world.get("music").has_method("set_cinematic"):
			world.get("music").call("set_cinematic", false)


func _exit_tree() -> void:
	if _bell_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bell_task)
		_bell_task = -1
	_restore()
	if current == self:
		current = null
