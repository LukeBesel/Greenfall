class_name BloomFinale
extends Node3D
## The ending: the ark Cradle comes home. [end] Where the game ends (Homeward.ends_here: Verdance,
## with the other planets closed) it plays once the six stations are awake and Lumi stands at the
## home base (systems/homeward_director.gd "The ending"); in the old campaign it is the "Verdance
## Bloom" beat. A letterboxed cinematic: the ark descends out of the sky over Lumi and lowers a beam
## of light; Lumi waves; lights drift down from it; WREN and the Cradle speak. The ark stays parked
## over the base (flags.cradle_park; CoreCharge re-places it on later loads). Always hands the
## camera, HUD and controls back.

## True while the finale owns the screen (CoreCharge waits for it).
static var playing: bool = false
## [end] True from the first frame until the credits after it are over (the end card waits for it).
static var wrapping_up: bool = false

# l10n:begin
const LINES: Array[Array] = [
	["Lumi. Look up.", 3.5],
	["CRADLE:  SIX BASES HEARD.  GREEN FOUND ON VERDANCE.  COMING DOWN.", 5.5],
	["For three hundred years I looked down and saw grey. Look at it now.", 6.0],
	["Opening the doors. They are stiff, but they open.", 5.0],
	["The Settlers can come home now.", 4.5],
	["Thank you, {name}. We are home.", 5.0],
]
# l10n:end
## Line indices (LINES) of the staging: lights drift down, the beam opens, Lumi waves after it.
const RAIN_AT: Array[int] = [1, 4]
const BEAM_AT: int = 3
## Where the ark parks, relative to the district spawn.
const PARK := Vector3(-6.0, 62.0, -70.0)

var _yaw0: float = 0.6  # [orbE] the orbit's start yaw
var _framing_logged: bool = false  # [orbE]
var world: Node
var _bars: Array[ColorRect] = []
var _letterbox: CanvasLayer
var _cam: Camera3D
var _prev_cam: Camera3D
var _ark: CradleShip
var _beam: MeshInstance3D
var _restored: bool = false
## [GF-040] Space / A pauses (StoryPause), Esc / B skips to the end, as in every other story film.
var _pauser: StoryPause
var _hint: Label
var _skipped: bool = false
var rewatching: bool = false  # GF-040: a Codex rewatch (writes nothing)
var _keep_park: Variant = null  # the parked ark's transform before a rewatch


## GF-040: the finale was played through in this save (cradle_park is only written by it).
static func seen() -> bool:
	return GameState.flags.get("cradle_park") is Array


## GF-040: watch the finale again (Codex). The same film at Lumi's spot; it writes nothing (no
## flag, credits or toast) and the ark goes back where it was parked.
static func rewatch(w: Node) -> BloomFinale:
	if not seen() or playing or w == null or VerdanceEnding.other_story_busy(w) or VerdanceEnding.playing:
		return null
	var f := BloomFinale.new()
	f.world = w
	f.rewatching = true
	w.add_child(f)
	f.play()
	return f


func _total_time() -> float:
	var t: float = 0.0
	for l: Array in LINES:
		t += float(l[1])
	return t


## [orbE] The orbit's start yaw with the clearest view of Lumi along the whole move (globe sites
## stand close around the pad on some planets); 0.6, the flat game's, when that is clear.
func _best_yaw(c: Vector3) -> float:
	var best: float = 0.6
	var best_n: int = -1
	for off: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, 3.0]:
		var n: int = 0
		for i: int in 9:
			var k: float = i / 8.0
			var yaw: float = 0.6 + off + k * 1.6
			var want: Vector3 = c + _fb * (Vector3(sin(yaw), 0, cos(yaw)) * lerpf(5.5, 7.5, k) + Vector3(0, lerpf(0.8, 1.8, k), 0))
			if _clear_of_sites(c + _fb.y * 0.9, want).is_equal_approx(want):
				n += 1
		if n > best_n:
			best_n = n
			best = 0.6 + off
		if n == 9:
			break
	return best


## [orbE] Spring arm: the camera pulled in to just before the first site collider between Lumi
## and where it wants to be (the player is not an obstacle).
func _clear_of_sites(from: Vector3, want: Vector3) -> Vector3:
	# The ray starts 0.6 m out: geometry right against Lumi (a canopy post, a deck edge at the spawn)
	# isn't between her and the camera. Cast both ways: trimesh colliders only hit their front faces.
	var start: Vector3 = from + (want - from).normalized() * 0.6
	var space: PhysicsDirectSpaceState3D = _cam.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	var patch_n: Node = world.get("patch") as Node
	if patch_n is CollisionObject3D:
		ex.append((patch_n as CollisionObject3D).get_rid())
	var near_d: float = INF
	for pair: Array in [[start, want], [want, start]]:
		var q := PhysicsRayQueryParameters3D.create(pair[0], pair[1])
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			near_d = minf(near_d, from.distance_to(hit["position"] as Vector3))
	if near_d == INF:
		return want
	return from + (want - from).normalized() * maxf(2.0, near_d - 0.35)


## The parked ark (also used by CoreCharge on later loads).
static func park_ark(parent: Node, center: Vector3) -> CradleShip:
	var ark := CradleShip.new()
	ark.name = "CradleParked"
	parent.add_child(ark)
	var fb: Basis = frame_at(parent, center)  # [orbD] the local surface frame (identity on the flat game)
	ark.global_transform = Transform3D(fb * Basis(Vector3.UP, 0.4) * Basis().scaled(Vector3.ONE * 1.6), center + fb * PARK)
	ark.thrust = 0.3
	return ark


## [orbD] The ground frame at a point: on a walkable globe y is the local up (WorldUp), else the
## identity, so the finale stages around Lumi the same way on a round planet.
static func frame_at(w: Node, p: Vector3) -> Basis:
	var up: Vector3 = WorldUp.at(w, p)
	return Basis() if up.is_equal_approx(Vector3.UP) else SphereGrid.frame(up)


var _fb := Basis()  # [orbD]


func play() -> void:
	playing = true
	wrapping_up = true
	print("[finale] the Cradle comes home")
	_letterbox = CanvasLayer.new()
	_letterbox.layer = 25
	add_child(_letterbox)
	for top: bool in [true, false]:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.anchor_right = 1.0
		r.anchor_top = 0.0 if top else 1.0
		r.anchor_bottom = 0.0 if top else 1.0
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_letterbox.add_child(r)
		_bars.append(r)
	_hint = UITheme.label("", 12, Color(1, 1, 1, 0.45))
	Settings.bind_text(_hint, func() -> String: return StoryPause.hint())
	_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint.offset_left = -260
	_hint.offset_top = 24
	_letterbox.add_child(_hint)
	_pauser = StoryPause.new()
	add_child(_pauser)
	if world.get("music") != null:
		world.music.set_cinematic(true)
	if world.get("hud"):  # [orbD] the globe slice may run without these
		world.hud.visible = false
	if world.get("cam"):
		world.cam.input_enabled = false
	if world.patch.input is PlayerInput:
		(world.patch.input as PlayerInput).enabled = false
	_set_bars(90.0)
	Audio.play_turn("fanfare", 0.7, -8.0)  # [sound] takes its turn with the stingers
	var patch: Node3D = world.patch
	var c: Vector3 = patch.global_position
	_fb = frame_at(world, c)  # [orbD]
	var model: PatchModel = patch.get("model") as PatchModel
	# The ark: from high in the sky down to its parking spot over the district.
	var old: Node = world.get_node_or_null("CradleParked")
	if old:
		if rewatching and old is Node3D:
			_keep_park = (old as Node3D).global_transform
		old.free()
	_ark = park_ark(world, c)
	var park: Vector3 = _ark.global_position
	_ark.global_position = park + _fb * Vector3(-160, 220, -260)
	_ark.thrust = 1.6
	var desc := _ark.create_tween()
	desc.tween_interval(3.0)
	desc.tween_property(_ark, "global_position", park, 16.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	desc.parallel().tween_property(_ark, "thrust", 0.3, 16.0)
	# Our own camera: low beside Lumi, looking up past it toward the ark.
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.far = 1200.0
	world.add_child(_cam)
	_cam.current = true
	var name_s: String = str(GameState.flags.get("patch_name", "Lumi"))
	var total: float = _total_time()
	var line_i: int = 0
	var next_line: float = 0.0
	var t: float = 0.0
	var waved: bool = false
	if _fb != Basis():  # [orbE] the clearest orbit around Lumi on a globe site (colliders in place first)
		for i: int in 2:
			await get_tree().physics_frame
		_yaw0 = _best_yaw(c)
	while t < total and not _skipped:
		if get_tree().paused:  # [beat] the pause menu holds the scene
			await get_tree().process_frame
			continue
		t += get_process_delta_time()
		if t >= next_line and line_i < LINES.size():
			var l: Array = LINES[line_i]
			if world.get("wren"):  # [orbD]
				world.wren.line_started.emit(tr(str(l[0])).format({"name": name_s}), 2)
			if line_i in RAIN_AT:
				_seed_rain(8 if line_i == RAIN_AT[0] else 14)
			if line_i == BEAM_AT:
				_open_beam(c)
			next_line += float(l[1])
			line_i += 1
		var k: float = t / total
		var yaw: float = _yaw0 + k * 1.6  # [orbE] _yaw0: 0.6 on the flat game
		var cam_pos: Vector3 = c + _fb * (Vector3(sin(yaw), 0, cos(yaw)) * lerpf(5.5, 7.5, k) + Vector3(0, lerpf(0.8, 1.8, k), 0))
		var look: Vector3 = (c + _fb.y * 1.0).lerp(_ark.global_position, clampf(0.62 - absf(k - 0.45) * 0.6, 0.25, 0.62))
		if _fb != Basis():  # [orbE] globe sites (Ochre, Rime) stand around Lumi: keep the camera in front of them
			cam_pos = _clear_of_sites(c + _fb.y * 0.9, cam_pos)
		_cam.global_position = cam_pos
		_cam.look_at(look, _fb.y)
		if DevHooks.has("bloom-finale") and not _framing_logged and k >= 0.5:  # [orbE] headless framing check
			_framing_logged = true
			var up: Vector3 = _fb.y
			var to_ark: Vector3 = (_ark.global_position - cam_pos).normalized()
			var q := PhysicsRayQueryParameters3D.create(cam_pos, c + up * 0.9 + (cam_pos - c - up * 0.9).normalized() * 0.6)
			var patch_n: Node = world.get("patch") as Node
			if patch_n is CollisionObject3D:
				q.exclude = [(patch_n as CollisionObject3D).get_rid()]
			var hit: Dictionary = _cam.get_world_3d().direct_space_state.intersect_ray(q)
			print("[finale] framing: cam %.2f m above the stage, roll %.3f, ark %.0f deg above the horizon, Lumi %.1f m from the camera, view to Lumi %s" % [
				(cam_pos - c).dot(up), _cam.global_basis.x.dot(up), rad_to_deg(asin(clampf(to_ark.dot(up), -1.0, 1.0))), cam_pos.distance_to(c),
				"clear" if hit.is_empty() else "BLOCKED by %s" % str((hit["collider"] as Node).name if hit["collider"] is Node else "?")])
		if model:
			model.look_toward(_ark.global_position)
			# Lumi waves up at the ark when it says welcome home.
			if line_i > BEAM_AT and not waved:
				waved = true
				model.set_happy(1.0)
				model.flash()
				Audio.play("chirp" if Audio.has_sound("chirp") else "blip", 1.4, -6.0)
			if waved and line_i <= BEAM_AT + 2:
				model.holding = fmod(t, 0.8) < 0.4
		await get_tree().process_frame
	if _skipped:  # [GF-040] straight to the end: the ark at rest over the town, no lines left
		desc.kill()
		_ark.global_position = park
		_ark.thrust = 0.3
		if is_instance_valid(Subtitles.current):
			Subtitles.current.clear()
	_restore()
	if rewatching:
		if _keep_park is Transform3D:
			_ark.global_transform = _keep_park
			_ark.thrust = 0.3
		else:
			_ark.queue_free()
		print("[finale] rewatch done")
		wrapping_up = false
		await get_tree().create_timer(1.0).timeout
		queue_free()
		return
	GameState.flags["bloom_finale_seen"] = true  # [beat] only once it has played through
	GameState.flags["cradle_park"] = [c.x, c.y, c.z]  # [end] where the ark stays (CoreCharge parks it there on later loads)
	var ends: bool = Homeward.ends_here()
	if ends:  # [end] the ending: the finale milestone and the full core come with it, quietly
		Bloom.end_bloom()
	Audio.music_sting("level_up")
	# [beat] The end credits roll once, after the first finale; then the game simply carries on.
	if not GameState.flags.get("credits_seen", false):
		GameState.flags["credits_seen"] = true
		await get_tree().create_timer(1.5).timeout
		var roll: CreditsRoll = CreditsRoll.play(world)
		print("[finale] credits rolling")
		await roll.finished
		print("[finale] credits done; the game goes on")
	if not ends:  # [end] where the game ends the end card follows (ui/to_be_continued.gd): no toast
		EventBus.toast.emit(tr("The Cradle is home. Every bloom on Verdance now counts toward the next Seed Ark wave. See it on the map ({open_globe})."), "story")
	wrapping_up = false
	await get_tree().create_timer(1.0).timeout
	queue_free()


func _restore() -> void:
	if _restored:
		return
	_restored = true
	playing = false
	if _pauser and is_instance_valid(_pauser):
		_pauser.set_paused(false)
	if _hint and is_instance_valid(_hint):
		_hint.visible = false
	_set_bars(0.0)
	var model: PatchModel = world.patch.get("model") as PatchModel
	if model:
		model.holding = false
		model.look_toward(null)
	if _beam and is_instance_valid(_beam):
		_beam.queue_free()
	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if _cam and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if world.get("hud"):  # [orbD]
		world.hud.visible = true
	if world.get("cam"):
		world.cam.input_enabled = true
	if world.patch.input is PlayerInput:
		(world.patch.input as PlayerInput).enabled = true
	if world.get("music") != null:
		world.music.set_cinematic(false)


func _unhandled_input(event: InputEvent) -> void:
	if not playing or _restored or _pauser == null:
		return
	if StoryPause.is_pause_event(event):
		get_viewport().set_input_as_handled()
		_pauser.toggle()
	elif StoryPause.is_skip_event(event):
		get_viewport().set_input_as_handled()
		_pauser.set_paused(false)
		_skipped = true


func _exit_tree() -> void:
	wrapping_up = false
	if playing and not _restored:
		_restore()


func _set_bars(h: float) -> void:
	for k: int in _bars.size():
		var tw := create_tween()
		tw.tween_property(_bars[k], "offset_bottom" if k == 0 else "offset_top", h if k == 0 else -h, 0.8)


## A soft cyan beam from the ark's belly down to Lumi.
func _open_beam(c: Vector3) -> void:
	var top: Vector3 = _ark.pod_world(2)
	var h: float = maxf((top - c).dot(_fb.y), 1.0)  # [orbD] along the local up
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 3.5
	cm.height = h
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	_beam.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.3, 0.9, 1.0, 0.0)
	m.disable_fog = true
	_beam.material_override = m
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	# Tilt the cylinder so its axis runs from Lumi up to the ark.
	var axis: Vector3 = (top - c).normalized()
	var b := Basis()
	b.y = axis
	b.x = axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	b.z = b.x.cross(b.y).normalized()
	_beam.global_transform = Transform3D(b, (top + c) * 0.5)
	_beam.scale = Vector3(1, (top - c).length() / h, 1)
	_beam.create_tween().tween_property(m, "albedo_color:a", 0.16, 1.5)
	Audio.play("chime", 0.8, -6.0)


## Glowing seed pods drift down from the ark around Lumi and burst into petals on landing.
func _seed_rain(count: int) -> void:
	var c: Vector3 = (world.patch as Node3D).global_position
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 1.0, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.7, 1.0, 0.55)
	mat.emission_energy_multiplier = 3.0
	var from: Vector3 = _ark.global_position if _ark else c + _fb.y * 50.0
	for k: int in count:
		var pod := MeshInstance3D.new()
		pod.mesh = ProcMesh.sphere(0.18, 10, 5)
		pod.material_override = mat
		add_child(pod)
		var a: float = randf() * TAU
		var land: Vector3 = c + _fb * Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 14.0)
		pod.global_position = from + _fb * Vector3(randf_range(-8, 8), randf_range(-4.0, 0.0), randf_range(-8, 8))
		var tw := pod.create_tween()
		tw.tween_interval(randf_range(0.0, 2.5))
		tw.tween_property(pod, "global_position", land + _fb.y * 0.3, randf_range(3.2, 4.4)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			Vfx.burst("big_sparkle", land + _fb.y * 0.4, Color(0.75, 1.0, 0.6), 0.6)
			Vfx.burst("confetti", land + _fb.y * 0.6, Color(1.0, 0.8, 0.9), 0.4)
			Audio.play("chime", randf_range(1.1, 1.6), -12.0)
			pod.queue_free())
