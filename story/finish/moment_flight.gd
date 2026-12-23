class_name MomentFlight
extends Control
## [moments] What Lumi sees on a flight between planets, on the loading screen (ui/loading_screen.gd),
## where there was only the next planet's edge. It takes no time of its own:
##   1. The last look back: the planet he leaves, as green as the game counts it, with the lamps of
##      the bases he woke on its night side. It falls behind.
##   2. Only on a planet he has been to, and only when its robots cleaned some of it meanwhile: that
##      planet as he left it, and the new green spreading to today's share as the landing gets ready.
## Then the usual picture and the landing. What the robots did is said once, by the line the game
## already has (RemoteProgress.arrival_text), and Lumi looks round at it (landed(), moment_glad.gd).
## Writes nothing to the save. planet/sites/orbit_sites.gd launch_planet makes it.

const Glad := preload("res://story/finish/moment_glad.gd")
const GREEN := preload("res://story/finish/moment_green.gdshader")
const LIGHT := preload("res://story/finish/moment_light.gdshader")

## A smaller gain than this can't be seen on a globe.
const MIN_GAIN: float = 0.0005
const LOOK_BACK_S: float = 5.0
## The load has come this far: go on to the next picture even if the look back is still young.
const LOOK_BACK_LOAD: float = 0.55
const CROSS_S: float = 0.8
const GROW_S: float = 3.4
## A renderer that struggles with the load draws the globe this often (s).
const SLOW_DRAW_S: float = 0.6
const MAP_W: int = 144
const MAP_H: int = 72
## How a planet looks where it is clean: woods and meadow, reef on Tidewell, moss on Rime.
const GREENS: Dictionary = {
	"verdance": [Vector3(0.07, 0.19, 0.05), Vector3(0.22, 0.38, 0.11)],
	"ochre": [Vector3(0.13, 0.21, 0.06), Vector3(0.33, 0.40, 0.14)],
	"tidewell": [Vector3(0.03, 0.24, 0.17), Vector3(0.14, 0.44, 0.27)],
	"rime": [Vector3(0.10, 0.25, 0.17), Vector3(0.28, 0.46, 0.30)],
	"anvil": [Vector3(0.10, 0.17, 0.05), Vector3(0.26, 0.35, 0.12)],
}
const SUN_A := Vector3(-0.80, 0.42, 0.30)
const SUN_B := Vector3(-0.66, 0.36, 0.46)

## The flight under way, for the landing: {to, was, now}. Empty once it has been read.
static var trip: Dictionary = {}

var from_id: String = ""
var from_share: float = 0.0
var from_bases: Array[Vector3] = []
var to_id: String = ""
var was: float = 0.0
var now: float = 0.0
## Where the destination's bases stand is known once its globe is being built.
var to_bases: Array[Vector3] = []
var to_built: Array = []

var _view: SubViewport
var _pic: TextureRect
var _cam: Camera3D
var _globe: PlanetGlobe
var _green: ShaderMaterial
var _label: Label
var _phase: int = 0  # 0 the look back, 1 the return, 2 going
var _t: float = 0.0
var _age: float = 0.0
var _slow_t: float = 0.0
var _stars: PackedVector3Array = []


## Read on the planet Lumi leaves, before its world is put away. k: where he flies.
static func prepare(sm: SiteManager, k: int) -> MomentFlight:
	var f := MomentFlight.new()
	f.from_id = sm.planet_id
	f.from_share = sm.planet_fraction()
	f.from_bases = lit_bases(sm, Array(sm.built))
	f.to_id = str(Homeward.planet_def(k).get("id", ""))
	var wi: int = Homeward.world_of(k)
	if wi >= 0:
		var w: Dictionary = CradleMode.worlds()[wi]
		var left: float = RemoteProgress.saved_pct(w)
		if left >= 0.0:
			f.was = left
			f.now = clampf(left + RemoteProgress.estimate_gain(w), left, 1.0)
			f.to_built = RemoteProgress.snapshot(w).get("built", [])
	trip = {"to": f.to_id, "was": f.was, "now": f.now, "known": wi >= 0}
	return f


## The directions of the woken bases, in the planet's own frame (as PlanetGlobe.set_here takes them).
static func lit_bases(sm: SiteManager, built: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if sm == null or sm.grid == null:
		return out
	for i: int in sm.sites.size():
		if i < built.size() and int(built[i]) != 0:
			out.append(sm.grid.centers[int(sm.sites[i]["cell"])].normalized())
	return out


func gained() -> bool:
	return now - was >= MIN_GAIN


## Onto the loading screen, between its picture and its words. Frees itself when the flight never began.
func board(loader: LoadingScreen = Loader) -> void:
	if loader == null or not loader.active or loader.flight_destination.is_empty() or DisplayServer.get_name() == "headless":
		queue_free()
		return
	name = "MomentFlight"
	loader._root.add_child(self)
	loader._root.move_child(self, loader._canvas.get_index())
	loader._sky.visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # in the tree already: the plain one keeps size 0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i: int in 260:
		_stars.append(Vector3(rng.randf(), rng.randf(), pow(rng.randf(), 5.0)))
	resized.connect(_fit)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.scaling_3d_scale = 1.6 if Settings.quality >= 1 else 1.0  # smooth edges; msaa may not be set in play
	_view.gui_disable_input = true
	add_child(_view)
	_cam = Camera3D.new()
	_cam.fov = 24.0
	_cam.position = Vector3(0.0, 0.0, 10.0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_cam.environment = env
	_view.add_child(_cam)
	_pic = TextureRect.new()
	_pic.texture = _view.get_texture()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pic)
	_label = UITheme.label("", 17, Color(0.95, 0.92, 0.85, 0.9))
	_label.anchor_left = 0.09
	_label.anchor_top = 0.88
	_label.anchor_right = 0.5
	_label.anchor_bottom = 0.88
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_fit()
	_show_globe(from_id, from_share, from_share, from_bases)
	_step(0.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.010, 0.013, 0.024))
	for s: Vector3 in _stars:
		draw_circle(Vector2(s.x, s.y) * size, (0.5 + s.z * 0.9) * size.y / 720.0, Color(0.86, 0.9, 1.0, 0.16 + 0.6 * s.z))


func _fit() -> void:
	if _view:
		_view.size = Vector2i(maxi(2, int(size.x)), maxi(2, int(size.y)))
	queue_redraw()


func _exit_tree() -> void:
	var loader := _loader()
	if loader and is_instance_valid(loader._sky):
		loader._sky.visible = true


func _loader() -> LoadingScreen:
	var p: Node = get_parent()
	return p.get_parent() as LoadingScreen if p else null


func _process(delta: float) -> void:
	var loader := _loader()
	if loader and (not loader.active or loader.flight_destination.is_empty()):
		queue_free()  # landed, or the load failed and goes to the title
		return
	_step(minf(delta / maxf(Engine.time_scale, 0.0001), 0.1))
	if loader and loader._slow_draws >= 2:
		_slow_t -= delta
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE if _slow_t <= 0.0 else SubViewport.UPDATE_DISABLED
		if _slow_t <= 0.0:
			_slow_t = SLOW_DRAW_S
	else:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _step(dt: float) -> void:
	_t += dt
	_age += dt
	var loader := _loader()
	var load_k: float = loader.shown if loader else 0.0
	match _phase:
		0:
			_pose(1.0 - 0.17 * _ease(_t / (LOOK_BACK_S + CROSS_S)))
			_fade_globe(smoothstep(0.0, 0.6, _t))
			if _t >= LOOK_BACK_S or load_k >= LOOK_BACK_LOAD:
				_phase = 1 if gained() else 2
				_t = 0.0
		1:
			_return_step(loader)
		2:
			# Nothing new over there: the loading screen's own picture of it.
			if loader:
				loader._sky.visible = true
			modulate.a = 1.0 - smoothstep(0.0, CROSS_S, _t)
			if _t >= CROSS_S:
				queue_free()


## The planet he comes back to: first as he left it, then today's.
func _return_step(loader: LoadingScreen) -> void:
	if _globe == null or _globe.planet_id != to_id or not has_meta("back"):
		_fade_globe(1.0 - smoothstep(0.0, CROSS_S * 0.6, _t))
		if _t < CROSS_S * 0.6:
			return
		if to_bases.is_empty():
			to_bases = _bases_there()
			if to_bases.is_empty() and loader and loader.shown < 0.8 and loader._stage != 4:
				return  # its globe isn't laid out yet
		set_meta("back", true)
		_show_globe(to_id, was, was, to_bases)
		_t = 0.0
	_true_share()
	_pose(0.80 + 0.17 * _ease(_t / 9.0))
	_fade_globe(smoothstep(0.0, 0.7, _t))
	var k: float = smoothstep(0.0, 1.0, (_t - 1.1) / GROW_S)
	if loader and loader._stage == 4:
		k = maxf(k, 1.0 - loader._alpha)  # the landing doesn't wait for it
	_set_share(lerpf(was, now, k), sin(PI * minf(k, 0.5)) * (1.0 - 0.45 * smoothstep(GROW_S + 1.0, GROW_S + 3.5, _t)))


## The map's sum is an estimate. Once that world stands its own survey is what counts, and what the
## title and Lumi's HUD say after the landing.
func _true_share() -> void:
	var sm: SiteManager = _site_there()
	if sm and get_tree().current_scene.get("building") != true:
		now = clampf(sm.planet_fraction(), was, 1.0)


static func _ease(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return 0.5 if Settings.reduced_motion else 1.0 - (1.0 - x) * (1.0 - x)


## The bases of the world being built behind the screen, once it has its globe.
func _site_there() -> SiteManager:
	var sites: OrbitSites = OrbitSites.of(get_tree().current_scene)
	var sm: SiteManager = sites.sm if sites else null
	return sm if sm != null and sm.planet_id == to_id else null


func _bases_there() -> Array[Vector3]:
	return lit_bases(_site_there(), to_built)


func _show_globe(id: String, share: float, old: float, bases: Array[Vector3]) -> void:
	if _globe:
		_globe.queue_free()
	_globe = PlanetGlobe.new()
	_globe.max_lod = 2 if Settings.quality >= 1 else 1
	_globe.spin_scale = 0.0 if Settings.reduced_motion else 0.35
	_view.add_child(_globe)
	_globe.setup(id, share)
	_globe.set_sun_dirs(SUN_A, SUN_B)
	_globe._body.rotation.y = best_turn(bases, _globe._tilt.basis.orthonormalized())
	_green = ShaderMaterial.new()
	_green.shader = GREEN
	_green.set_shader_parameter("map", growth_map(bases))
	_green.set_shader_parameter("was", old)
	_green.set_shader_parameter("sun_dir", SUN_A)
	_green.set_shader_parameter("sun_col", Vector3(_globe._col_a.r, _globe._col_a.g, _globe._col_a.b))
	var tint: Array = GREENS.get(id, GREENS["verdance"])
	_green.set_shader_parameter("green_a", tint[0])
	_green.set_shader_parameter("green_b", tint[1])
	var over := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.004
	ball.height = 2.008
	ball.radial_segments = 128
	ball.rings = 64
	over.mesh = ball
	over.material_override = _green
	over.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_globe._body.add_child(over)
	_globe._body.add_child(_lamps(bases))
	_set_share(share, 0.0)


func _set_share(share: float, fresh: float) -> void:
	_green.set_shader_parameter("share", share)
	_green.set_shader_parameter("fresh", fresh)
	if absf(_globe.restoration - share) > 0.004 or share == 1.0:
		_globe.set_restoration(share)
	_label.text = tr("%s · Base areas · %s%% clean") % [tr(PlanetCfg.name_of(_globe.planet_id)), HUD.fmt_small_pct(share * 100.0)]


## The globe low on the right, under the ship. k: its size, 1 = close.
func _pose(k: float) -> void:
	var half: float = 10.0 * tan(deg_to_rad(_cam.fov * 0.5))
	var aspect: float = size.x / maxf(size.y, 1.0)
	_globe.radius = half * 1.12 * k
	_globe.position = Vector3(half * aspect * 0.12, -half * (0.98 - 0.1 * (1.0 - k)), 0.0)


func _fade_globe(a: float) -> void:
	_pic.modulate.a = a
	_label.modulate.a = a


## The turn that shows the most bases on this side, best of all in the evening or at night.
static func best_turn(bases: Array[Vector3], tilt: Basis) -> float:
	var best: float = 0.0
	var top: float = -INF
	var toward := Vector3(0.12, 0.5, 0.86).normalized()  # the part above the picture's lower edge
	for i: int in 72:
		var a: float = TAU * i / 72.0
		var b: Basis = tilt * Basis(Vector3.UP, a)
		var sum: float = 0.0
		for d: Vector3 in bases:
			var p: Vector3 = b * d
			var seen: float = smoothstep(0.1, 0.8, p.dot(toward))
			sum += seen * (1.0 + 1.2 * smoothstep(0.25, -0.2, p.dot(SUN_A.normalized())))
		if sum > top:
			top = sum
			best = a
	return best


## For every point of the globe, the share of the globe that is nearer to a base (0 at the first base,
## 1 at the farthest point), as a picture: longitude by latitude.
static func growth_map(bases: Array[Vector3]) -> ImageTexture:
	var from: Array[Vector3] = bases if not bases.is_empty() else [Vector3.UP] as Array[Vector3]
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 1.7
	noise.fractal_octaves = 3
	var far := PackedFloat32Array()
	far.resize(MAP_W * MAP_H)
	var order: Array[Vector2] = []
	order.resize(MAP_W * MAP_H)
	var total: float = 0.0
	for y: int in MAP_H:
		var th: float = PI * (y + 0.5) / MAP_H
		var s: float = sin(th)
		var cy: float = cos(th)
		for x: int in MAP_W:
			var ph: float = TAU * ((x + 0.5) / MAP_W - 0.5)
			var p := Vector3(sin(ph) * s, cy, cos(ph) * s)
			var near: float = -1.0
			for b: Vector3 in from:
				near = maxf(near, p.dot(b))
			order[y * MAP_W + x] = Vector2(acos(clampf(near, -1.0, 1.0)) * (1.0 + 0.55 * noise.get_noise_3dv(p)), y * MAP_W + x)
			total += s
	order.sort()
	var sum: float = 0.0
	for o: Vector2 in order:
		var i: int = int(o.y)
		sum += sin(PI * (floori(float(i) / MAP_W) + 0.5) / MAP_H)
		far[i] = sum / total
	var img := Image.create_from_data(MAP_W, MAP_H, false, Image.FORMAT_RF, far.to_byte_array())
	img.convert(Image.FORMAT_RH)  # every graphics card can smooth this one
	return ImageTexture.create_from_image(img)


## A few lamps for every woken base: the landmark, and the streets round it.
func _lamps(bases: Array[Vector3]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	mm.mesh = quad
	const EACH: int = 9
	mm.instance_count = bases.size() * EACH
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in bases.size():
		var up: Vector3 = bases[i]
		var f: Basis = SphereGrid.frame(up)
		for j: int in EACH:
			var r: float = 0.0 if j == 0 else rng.randf_range(0.02, 0.062)
			var a: float = rng.randf() * TAU
			var d: Vector3 = (up + f.x * cos(a) * r + f.z * sin(a) * r).normalized()
			var s: float = 0.115 if j == 0 else rng.randf_range(0.024, 0.045)
			var side: Vector3 = f.x.slide(d).normalized()
			mm.set_instance_transform(i * EACH + j, Transform3D(Basis(side * s, d.cross(side) * s, d * s), d * 1.014))
			mm.set_instance_color(i * EACH + j, Color(1.0 if j == 0 else rng.randf_range(0.5, 0.95), 0, 0))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = LIGHT
	m.render_priority = 3
	m.set_shader_parameter("sun_dir", SUN_A)
	out.material_override = m
	return out


## Touchdown (planet/sites/orbit_sites.gd _arrive). Lumi looks round when this planet got greener
## while he was away; the game's own line says how much.
static func landed(so: SliceOrbit) -> void:
	var t: Dictionary = trip
	trip = {}
	if t.is_empty() or not bool(t["known"]) or so == null or so.sites == null or so.sites.sm == null \
			or so.sites.sm.planet_id != str(t["to"]):
		return
	if so.sites.sm.planet_fraction() - float(t["was"]) >= MIN_GAIN:
		Glad.play(so)
