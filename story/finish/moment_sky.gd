class_name MomentSky
extends Node3D
## [moments] The next planet opens: Lumi looks up. The evening comes over the place where he stands,
## he hums two notes and a thin light goes up from him; the next world's star brightens in answer,
## with its name. About seven seconds, letterboxed (story/cine.gd: Esc / B skips, Space / A pauses).
## systems/homeward_director.gd plays it before the planet's exit beat and marks that beat only
## afterwards, so a quit in the middle owes both again and nothing is said twice. Not on Verdance,
## whose own ending film shows the way on. Writes nothing to the save: the hour is SkyDirector.film_sun.
## Dev: --moment-sky=K[,S] plays planet K's star S seconds in; --moment-sky-out=DIR
## --moment-sky-stills=1,3,5 saves those seconds and quits.

signal finished

## The hour of the picture: the last light at the edge, the first stars out.
const DUSK: float = 0.79
const TOTAL_S: float = 6.8
const FAR_M: float = 640.0
const STAR_ELEV: float = 0.50
## How long the moment waits for Lumi to stand still before it takes any quiet moment.
const PATIENCE_S: float = 45.0
const RISE := Vector2(1.7, 3.0)
const SWELL := Vector2(2.9, 4.5)
const NAME_IN := Vector2(3.8, 4.8)

static var playing: MomentSky

var world: Node
var planet: int = -1
var film: Cine
var _t: float = 0.0
var _sky: SkyDirector
var _lumi: Patch
var _up := Vector3.UP
var _dir := Vector3.FORWARD   # along the ground, to under the star
var _from := Vector3.ZERO     # the camera
var _aim := Vector3.ZERO      # the camera's look at the start, a direction
var _star_at := Vector3.ZERO
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _ray: MeshInstance3D
var _ray_mesh: ImmediateMesh
var _name: Label
var _tint := Color.WHITE
var _sang: bool = false
var _rang: bool = false
var _held: bool = false
var _badges: Array = []


## The world whose star answers when planet k's way onward opens, or -1 (Verdance, and the last one).
static func star_of(k: int) -> int:
	return k + 1 if k > 0 and k + 1 < Homeward.planets().size() else -1


## A globe, with Lumi on it, that this can be seen from.
static func can_show(w: Node) -> bool:
	return is_instance_valid(w) and w.is_inside_tree() and w.get("orbit") is SliceOrbit \
			and w.get("patch") is Patch and w.get("sky_director") is SkyDirector


## Nobody speaks and Lumi stands (after PATIENCE_S: is at least on his feet).
static func calm(w: Node, waited: float) -> bool:
	if w.has_node("WorldBanner"):
		return false
	var subs: Subtitles = Subtitles.current
	if is_instance_valid(subs) and subs.is_busy():
		return false
	var wr: Wren = w.get("wren") as Wren
	if wr != null and wr.queued() > 0:
		return false
	var sites: OrbitSites = OrbitSites.of(w)
	if sites and sites.purpose and sites.purpose.title_node():
		return false
	var lumi: Patch = w.get("patch") as Patch
	if not lumi.visible or lumi.process_mode == Node.PROCESS_MODE_DISABLED or lumi.model == null:
		return false
	if not LumiIdle.patch_busy(lumi):
		return true
	return waited >= PATIENCE_S and not lumi.model.holding and (lumi.sphere_motor == null or lumi.sphere_motor.grounded)


## Null when there is no star to show or nowhere to show it.
static func play(w: Node, star: int) -> MomentSky:
	if star <= 0 or star >= Homeward.planets().size() or not can_show(w) or StoryScene.busy(w):
		return null
	var m := MomentSky.new()
	m.name = "MomentSky"
	m.world = w
	m.planet = star
	playing = m
	w.add_child(m)
	m._run.call_deferred()
	return m


func _run() -> void:
	_lumi = world.get("patch") as Patch
	_sky = world.get("sky_director") as SkyDirector
	film = Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.fade_to(1.0, 0.5)
	if not await film.hold(0.6):
		_set_scene()
		film.fade_to(0.0, 1.0)
		if DevHooks.has("moment-sky-stills"):
			await _stills()
		while _t < TOTAL_S and not film.skipped:
			await film.frame
			_t += get_process_delta_time()
			_step()
	film.fade_to(1.0, 0.3)
	await get_tree().create_timer(0.35).timeout
	_hand_back()
	await film.end()
	playing = null
	finished.emit()
	queue_free()


func _set_scene() -> void:
	var at: Vector3 = _lumi.global_position
	_up = at.normalized()
	# The hour first: where the last light lies decides where he looks.
	_sky.film_sun = wrapf(DUSK - _sky.time_of_day, -0.5, 0.5) * TAU
	var glow: Vector3 = (_sky.sky_frame * SkyDirector.sphere_sun_dir(_sky.spin + _sky.film_sun)).slide(_up).normalized()
	_dir = clear_way(get_world_3d().direct_space_state, at, _up, glow, _lumi.get_rid())
	if _lumi.input and not LumiIdle.patch_busy(_lumi) or _on_feet():
		_lumi.place_on_sphere(at, _dir.rotated(_up, -0.12), true)
	_held = _lumi.cine_hold
	_lumi.cine_hold = true
	for n: Node in world.find_children("Badge", "Node3D", true, false):  # the robots' lamps and their "z"
		if n is BotBadge and (n as BotBadge).visible:
			(n as BotBadge).hide()
			_badges.append(n)
	var side: Vector3 = _dir.cross(_up).normalized()
	var back: Vector3 = at - _dir * 4.3 + side * 1.25
	var orbit: SliceOrbit = world.get("orbit") as SliceOrbit
	var ground: Vector3 = orbit.globe.terrain.ground(back.normalized())
	_from = back.normalized() * (maxf(ground.length(), at.length() - 0.3) + 0.42)
	_aim = (_dir.rotated(_up, 0.02) * cos(0.27) + _up * sin(0.27)).normalized()
	film.cam.fov = 52.0
	film.cam.far = 1500.0
	_star_at = _from + (_dir.rotated(_up, -0.16) * cos(STAR_ELEV) + _up * sin(STAR_ELEV)) * FAR_M
	var c: Color = _planet_color()
	_tint = c.lerp(Color(1.0, 0.98, 0.94), 0.55)
	_build()
	_step()


func _on_feet() -> bool:
	var sled: Node = _lumi.get_node_or_null("HoverSled")
	return not (sled and sled.get("mounted") == true) and (_lumi.sphere_motor == null or _lumi.sphere_motor.grounded)


func _planet_color() -> Color:
	var c: Variant = Homeward.planet_def(planet).get("color", [0.8, 0.8, 0.8])
	var out := Color(float(c[0]), float(c[1]), float(c[2])) if c is Array and (c as Array).size() >= 3 else Color(0.8, 0.8, 0.8)
	return out / maxf(maxf(out.r, out.g), maxf(out.b, 0.01))


## The way to look with the most open sky over it and room for the camera behind, near the last light
## when there is a choice.
static func clear_way(space: PhysicsDirectSpaceState3D, at: Vector3, up: Vector3, glow: Vector3, own: RID) -> Vector3:
	var best: Vector3 = glow
	var top: float = -INF
	for i: int in 24:
		var d: Vector3 = glow.rotated(up, TAU * i / 24.0)
		var score: float = d.dot(glow) * 1.2
		for e: float in [0.06, 0.2, 0.36, 0.5, 0.62]:
			for turn: float in [-0.3, 0.0, 0.25]:
				var ray: Vector3 = (d.rotated(up, turn) * cos(e) + up * sin(e)) * 70.0
				var hit: Dictionary = _hit(space, at + up * 1.3, at + up * 1.3 + ray, own)
				if hit.is_empty():
					score += 0.5 + e
				else:
					score += 0.4 * (at.distance_to(hit["position"]) / 70.0) - 0.6 * e
		var side: Vector3 = d.cross(up)
		if not _hit(space, at + up * 1.0, at - d * 4.8 + side * 1.3 + up * 0.6, own).is_empty():
			score -= 8.0
		if score > top:
			top = score
			best = d
	return best


static func _hit(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, own: RID) -> Dictionary:
	if space == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [own]
	return space.intersect_ray(q)


func _build() -> void:
	_core = _dot(_dot_tex(0.24), 5)
	_halo = _dot(_dot_tex(0.0), 4)
	_ray_mesh = ImmediateMesh.new()
	_ray = MeshInstance3D.new()
	_ray.mesh = _ray_mesh
	_ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ray.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	var m: StandardMaterial3D = _light()
	m.vertex_color_use_as_albedo = true
	_ray.material_override = m
	add_child(_ray)
	_name = UITheme.label(Homeward.planet_name(planet).to_upper(), 24, Color(0.96, 0.94, 0.9))
	_name.add_theme_font_override("font", UITheme.face("semibold", 4))
	_name.modulate.a = 0.0
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 39  # under the film's own black
	add_child(layer)
	layer.add_child(_name)


static func _light() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m


func _dot(tex: Texture2D, order: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: StandardMaterial3D = _light()
	m.albedo_texture = tex
	m.render_priority = order
	mi.material_override = m
	add_child(mi)
	return mi


## A round soft light. solid: how much of it is the bright middle.
static func _dot_tex(solid: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	if solid > 0.0:
		g.offsets = PackedFloat32Array([0.0, solid, 0.6, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.08, 0.25, 0.55, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _step() -> void:
	if film == null or film.cam == null or _core == null or not is_instance_valid(_lumi):
		return
	var calm_: bool = Settings.reduced_motion
	var u: float = 0.6 if calm_ else smoothstep(0.0, 1.0, _t / TOTAL_S)
	var side: Vector3 = _aim.cross(_up).normalized()
	var look: Vector3 = _aim.rotated(side, 0.075 * u)
	film.cam.look_at_from_position(_from + _dir * 0.35 * u, _from + look * 50.0, _up)
	# Lumi lifts his head to it.
	var m: PatchModel = _lumi.model as PatchModel
	if m:
		var lift: float = smoothstep(0.3, 1.5, _t)
		m.idle_weight(1.0)
		m.idle_settle(0.6, 0.0)
		m.idle_look(Vector3(0.36 * lift, -0.10 * lift, 0.0), 0.0, 1.0, Vector2(0.0, 0.25 * lift))
	if not _sang and _t >= 1.1:
		_sang = true
		if m:
			m.sing_to_seeds(false)
	if not _rang and _t >= SWELL.x:
		_rang = true
		Audio.play("chime", 0.75, -11.0)
	# The star: one of many, then the brightest, then it settles.
	var swell: float = smoothstep(SWELL.x, SWELL.y, _t)
	var glow: float = 0.16 + 0.84 * swell - 0.22 * smoothstep(SWELL.y, SWELL.y + 1.6, _t)
	_put(_core, FAR_M * lerpf(0.0065, 0.0125, glow), Color(_tint.lerp(Color.WHITE, 0.6), minf(1.0, 0.45 + glow)))
	_put(_halo, FAR_M * lerpf(0.03, 0.21, glow), Color(_tint, 0.75 * glow))
	_draw_ray()
	if _name:
		var p: Vector2 = film.cam.unproject_position(_star_at)
		_name.position = p + Vector2(26.0, -_name.size.y * 0.5)
		_name.modulate.a = smoothstep(NAME_IN.x, NAME_IN.y, _t) * 0.95


func _put(dot: MeshInstance3D, size_m: float, c: Color) -> void:
	dot.global_transform = Transform3D(film.cam.global_basis.orthonormalized().scaled(Vector3.ONE * size_m), _star_at)
	(dot.material_override as StandardMaterial3D).albedo_color = c


## A thread of light from the light on Lumi's head to the star, as thin near him as far away.
func _draw_ray() -> void:
	_ray_mesh.clear_surfaces()
	var head: float = smoothstep(RISE.x, RISE.y, _t)
	var gone: float = smoothstep(SWELL.x + 0.5, SWELL.y + 0.7, _t)
	if head <= 0.001 or gone >= 0.999:
		return
	var a: Vector3 = _lumi.global_position + _up * 1.32
	var way: Vector3 = _star_at - a
	var eye: Vector3 = film.cam.global_position
	var near: float = a.distance_to(eye)
	const N: int = 28
	var ratio: float = way.length() / near
	_ray_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in N + 1:
		var u: float = head * i / N
		var p: Vector3 = a + way * ((pow(ratio, u) - 1.0) / (ratio - 1.0))
		var w: float = p.distance_to(eye) * 0.0011
		var across: Vector3 = way.cross(p - eye).normalized() * w
		var tip: float = smoothstep(1.0, 0.75, float(i) / N) if head < 1.0 else 1.0
		var c := Color(_tint, 0.42 * tip * smoothstep(0.0, 0.12, u) * (1.0 - gone))
		_ray_mesh.surface_set_color(c)
		_ray_mesh.surface_add_vertex(p - across)
		_ray_mesh.surface_set_color(c)
		_ray_mesh.surface_add_vertex(p + across)
	_ray_mesh.surface_end()


## The game's own hour, and Lumi's own ways, before the world shows again.
func _hand_back() -> void:
	if is_instance_valid(_sky) and _sky.film_sun != 0.0:
		_sky.film_sun = 0.0
	if is_instance_valid(_lumi) and _up != Vector3.UP:
		_lumi.cine_hold = _held
	for b: Variant in _badges:
		if is_instance_valid(b):
			(b as BotBadge).show()
	_badges.clear()
	if is_instance_valid(_core):
		for n: Node in [_core, _halo, _ray, _name]:
			n.queue_free()
	_core = null
	_name = null


func _exit_tree() -> void:
	if playing == self:
		playing = null
	_hand_back()


## Dev: the picture at each asked second, then the game closes.
func _stills() -> void:
	var dir: String = DevHooks.get_s("moment-sky-out", "/tmp/moment_sky")
	DirAccess.make_dir_recursive_absolute(dir)
	film._fade.create_tween().kill()
	for part: String in DevHooks.get_s("moment-sky-stills", "").split(",", false):
		_t = float(part)
		for i: int in 5:
			await film.frame
			film._fade.color.a = 0.0
			_step()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sky_%s_%s.png" % [dir, str(Homeward.planet_def(planet).get("id", "")), part])
	get_tree().quit()
