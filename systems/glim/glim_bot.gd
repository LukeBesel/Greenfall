class_name GlimBot
extends Node3D
## Juno's body and flight rig. The original Glim class and save IDs remain
## compatible with early saves. The Locker and music deck use the same model.

const SIZE: float = 0.17  # shell radius (Lumi is ~1.3 m tall)
const FOLLOW_OFFSET := Vector3(0.67, 1.61, 0.22)  # clear of Lumi's shoulder and tall salvage
const LENS_M: float = 1.4  # no nearer than this to the play camera: at 0.5 m he filled a corner of the picture
const LEASH_M := 2.5  # as far as the camera itself may trail Lumi (SphereCam)
const Wings := preload("res://systems/glim/glim_wings.gd")
const HatArt := preload("res://systems/glim/glim_hats.gd")
const Hull := preload("res://systems/glim/glim_armour.gd")
const Enamel := preload("res://systems/glim/glim_enamel.gdshader")
const Display := preload("res://systems/glim/glim_display.gdshader")
# Coloured temple shells and edge trim. The central enamel remains user-painted.
const PANELS := {
	"lantern": [Color("f8f2e6"), Color("f89440")],
	"bumble": [Color("ffab28"), Color("65432d")],
	"leafwing": [Color("8dd7a0"), Color("357766")],
	"manta": [Color("40bed4"), Color("12677f")],
	"sunbird": [Color("fb763d"), Color("e9ae3e")],
	"moon_moth": [Color("805cb4"), Color("332a57")],
}
const PROJECTOR := Vector3(0.0, -0.68, -0.82)

var target: Node3D
var _in_receiver := false
var sky: Node  # SkyDirector (time of day for the lantern); null = always night-bright
var light: OmniLight3D
var light_range: float = 6.0
var light_energy: float = 1.1
var scanning: float = 0.0  # 0..1 brief scan flare (eyes squint, core flares)
var music_bpm: float = 0.0  # > 0 while a found song plays (Music upgrade): bob to the beat, notes
var _notes: Array[Label3D] = []
var _beat: float = 0.0
var _groove: float = 0.0  # 0..1 eases in/out with the music
var _root: Node3D
var _shell_mat: ShaderMaterial
var _accent_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _panel_mat: ShaderMaterial
var _wing_mat: StandardMaterial3D
var _panel_base: Color
var _display: ShaderMaterial
var _wrap: Array[MeshInstance3D] = []
var _profile := ""
var _try_shell := ""
var _try_glow := ""
var _lift_mat := ShaderMaterial.new()
var _halo: MeshInstance3D
var _hat_socket: Node3D
var _hat_mesh: MeshInstance3D
var _hat_id := ""
var _preview_hat := "@worn"
var _hat_initial := ""
var _preview_initial := "@worn"
var _shell_base := Color(0.92, 0.9, 0.87)
var _accent_base := Color(1.0, 0.55, 0.18)
var _wings: Wings
var _preview: String = ""
var _joy: float = 0.0
var _smile_s := 0.0
var _bank: float = 0.0
var _glance: float = 0.0
var _top: Node3D
var _top_id: String = ""
var _t: float = 0.0
var _blink_t: float = 2.0
var _vel := Vector3.ZERO
var _yaw: float = 0.0
var _guide_target: Variant
var _aim := Vector2.ZERO
## [v4calm] Owner item 43: before he's repaired Glim hangs on the crashed pod, dark and still
## (GlimDirector.cling_to). wake 0..1 runs the repair moment: flicker, eyes open, lantern on.
var broken: bool = false
var wake: float = 1.0


func _ready() -> void:
	_root = Node3D.new()
	add_child(_root)
	_build()
	_apply_paint()


## The projection begins at the little lamp beneath the smile. Use the
## articulated shell's transform so the beam follows tilts and hover motion.
func projection_origin() -> Vector3:
	return _root.to_global(PROJECTOR * SIZE) if _root else global_position


func aim_lens(point: Variant) -> void:
	_guide_target = point


func _mat(c: Color, rough: float = 0.35, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _build() -> void:
	_shell_mat = ShaderMaterial.new()
	_shell_mat.shader = Enamel
	_panel_mat = _shell_mat.duplicate()
	_wing_mat = _mat(_shell_base, 0.245, 0.08)
	_wing_mat.clearcoat_enabled = true
	_wing_mat.clearcoat = 0.6
	_wing_mat.vertex_color_use_as_albedo = true
	_wing_mat.vertex_color_is_srgb = true
	_wing_mat.emission_enabled = true
	_wing_mat.emission_energy_multiplier = 0.12
	_accent_mat = _mat(_accent_base, 0.27, 0.33)
	_core_mat = _mat(Color("47c8ea"))
	_core_mat.emission_enabled = true
	_core_mat.emission_energy_multiplier = 3.0
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var hardware := _mat(Color.WHITE, 0.34, 0.43)
	hardware.vertex_color_use_as_albedo = true
	hardware.vertex_color_is_srgb = true
	var casing := Node3D.new()
	casing.name = "Casing"
	casing.scale = Vector3.ONE * SIZE
	_root.add_child(casing)
	_display = ShaderMaterial.new()
	_display.shader = Display
	var glass := MeshInstance3D.new()
	glass.name = "Display"
	glass.mesh = ProcMesh.sphere(1.0, 64, 36)
	glass.material_override = _display
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	casing.add_child(glass)
	var trim := _mat(Color("534f59"),0.21,0.78)
	for mat: Material in [_shell_mat, _panel_mat, trim, _core_mat, hardware]:
		var piece := MeshInstance3D.new()
		piece.name = Hull.NAMES[_wrap.size()]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.material_override = mat
		casing.add_child(piece)
		_wrap.append(piece)
	_halo = MeshInstance3D.new()
	_halo.name = "HoverRing"
	var lift := QuadMesh.new()
	lift.size = Vector2.ONE * SIZE * 1.44
	_halo.mesh = lift
	_halo.position.y = -SIZE * 1.216
	_lift_mat.shader = preload("res://systems/glim/glim_lift.gdshader")
	_halo.material_override = _lift_mat
	_halo.extra_cull_margin = SIZE
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The ring follows the lift axis. The face and hat can independently roll.
	add_child(_halo)
	_hat_socket = Node3D.new()
	_hat_socket.name = "Hat"
	_hat_socket.position.y = 0.965
	casing.add_child(_hat_socket)
	light = OmniLight3D.new()
	light.light_color = Color(0.55, 0.92, 1.0)
	light.omni_attenuation = 1.4
	light.light_specular = 0.25
	light.shadow_enabled = false  # it drew the street round him six more times every frame (1.3 ms)
	light.light_volumetric_fog_energy = 0.0
	light.position = Vector3(0, -0.05, 0)
	add_child(light)


## Re-reads the worn look from Glim's state.
func apply_look() -> void:
	_try_shell = ""
	_try_glow = ""
	_preview = ""
	_preview_hat = "@worn"
	_preview_initial = "@worn"
	_apply_paint()


## Use the actual flight rig in the Locker. Browsing is local to this bot and
## never changes what the companion in the world wears.
func preview_design(id: String) -> void:
	if not Glim.can_style() or not Glim.design_unlocked(id):
		return
	_preview = id
	_apply_paint()


## Empty string previews the previous top. Neither operation writes inventory.
func preview_hat(id: String) -> void:
	if not Glim.can_style() or not Glim.hat_owned(id):
		return
	_preview_hat = id
	_apply_paint()


func preview_initial(value: String) -> void:
	if not Glim.can_style():
		return
	_preview_initial = Glim.clean_initial(value)
	_apply_paint()


func preview_finish(slot: String, id: String) -> void:
	if not Glim.look_unlocked(slot,id):
		return
	if slot=="shells":
		_try_shell = id
	elif slot=="glows":
		_try_glow = id
	_apply_paint()


func _apply_paint() -> void:
	if _shell_mat == null:
		return
	var design := Glim.equipped_design() if _preview.is_empty() else _preview
	var finish: Array = PANELS.get(design, PANELS["lantern"])
	var paint := Glim.worn("shells") if _try_shell.is_empty() else _try_shell
	var item := Glim.look("shells",paint)
	_shell_base = Color.html(str(item.get("color","#ebe7de")))
	var carbon := paint == "carbon" and design == "lantern"
	var profile := str(item.get("shape","pearl"))
	if profile != _profile:
		_profile = profile
		var meshes := Hull.new().geometry(profile)
		for i in _wrap.size():
			_wrap[i].mesh = meshes[i]
	for mesh: MeshInstance3D in _wrap:
		mesh.visible = not carbon
	_halo.visible = not broken
	_display.set_shader_parameter("carbon", carbon)
	_display.set_shader_parameter("expression",["pearl","marigold","amethyst","seafoam","cherry","clover","rescue"].find(profile))
	_panel_base = Color.html(str(item["inlay"])) if item.has("inlay") else _shell_base.lerp(finish[0],0.22)
	_accent_base = finish[1]
	_shell_mat.set_shader_parameter("paint",_shell_base)
	_panel_mat.set_shader_parameter("paint",_panel_base)
	# Carbon is the visor finish. Keep the earned wing covers coloured,
	# especially the moth's upper wings against their dark graphite rims.
	var wing := (finish[0] as Color).lerp(_shell_base,0.16) if design!="lantern" else _shell_base
	_wing_mat.albedo_color = wing
	_wing_mat.emission = wing
	_accent_mat.albedo_color = _accent_base
	var g := Glim.light_for(paint, Glim.worn("glows") if _try_glow.is_empty() else _try_glow)
	_core_mat.albedo_color = g
	_core_mat.emission = g
	_display.set_shader_parameter("glow", g)
	_lift_mat.set_shader_parameter("tint",g)
	_shell_mat.set_shader_parameter("lamp",g)
	_panel_mat.set_shader_parameter("lamp",g)
	light.light_color = g.lerp(Color.WHITE, 0.35)
	var top: String = Glim.worn("tops")
	if top != _top_id:
		_top_id = top
		if _top:
			_top.hide()
			_top.queue_free()
		_top = _build_top(top)
	var hat := Glim.equipped_hat() if _preview_hat == "@worn" else _preview_hat
	var initial := Glim.hat_initial() if _preview_initial == "@worn" else _preview_initial
	if hat != _hat_id or initial != _hat_initial:
		_hat_id = hat
		_hat_initial = initial
		if _hat_mesh:
			_hat_mesh.free()
		_hat_mesh = HatArt.fit(_hat_socket, hat, initial)
		_hat_socket.rotation = Vector3.ZERO
	_hat_socket.position.y = 0.918 if carbon else 0.97
	_top.visible = _hat_mesh == null
	if _wings == null or _wings.design != design:
		if _wings:
			_wings.hide()
			_wings.queue_free()
		_wings = Wings.new()
		_wings.scale = Vector3.ONE * SIZE
		_root.add_child(_wings)
		_wings.build(design, _wing_mat, _accent_mat, _core_mat)


## One small hop and a wing lift as a nearby hex clears.
func celebrate(smile_s: float = 0.0) -> void:
	_smile_s = maxf(_smile_s, smile_s)
	if not Settings.reduced_motion and _joy <= 0.0:
		_joy = 1.0


func _build_top(id: String) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, SIZE * 1.005, 0)
	_root.add_child(n)
	var r: float = SIZE
	var add := func(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.transform = ProcMesh.xf(pos, rot)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	match id:
		"antenna":
			add.call(ProcMesh.cyl(r * 0.03, r * 0.04, r * 0.7), _mat(Color(0.3, 0.32, 0.36), 0.4, 0.6), Vector3(r * 0.12, r * 0.3, 0), Vector3(0, 0, -12))
			add.call(ProcMesh.sphere(r * 0.1, 10, 5), _core_mat, Vector3(r * 0.2, r * 0.68, 0))
		"sprout":
			var leaf := _mat(Color(0.45, 0.78, 0.32), 0.6)
			add.call(ProcMesh.cyl(r * 0.03, r * 0.035, r * 0.4), leaf, Vector3(0, r * 0.15, 0))
			add.call(ProcMesh.sphere(r * 0.16, 10, 5), leaf, Vector3(r * 0.16, r * 0.36, 0), Vector3(0, 0, -40))
			add.call(ProcMesh.sphere(r * 0.13, 10, 5), leaf, Vector3(-r * 0.13, r * 0.32, 0), Vector3(0, 0, 40))
		"beanie":
			var wool := _mat(Color(0.86, 0.36, 0.3), 0.95)
			add.call(ProcMesh.hemisphere(r * 0.78, 16, 6), wool, Vector3(0, -r * 0.32, 0))
			add.call(ProcMesh.torus(r * 0.68, r * 0.84, 18, 6), _mat(Color(0.95, 0.92, 0.85), 0.95), Vector3(0, -r * 0.3, 0))
			add.call(ProcMesh.sphere(r * 0.16, 10, 5), _mat(Color(0.95, 0.92, 0.85), 0.95), Vector3(0, r * 0.5, 0))
		"halo":
			var gold := _mat(Color(1.0, 0.85, 0.45), 0.2, 0.8)
			gold.emission_enabled = true
			gold.emission = Color(1.0, 0.8, 0.4)
			gold.emission_energy_multiplier = 1.5
			add.call(ProcMesh.torus(r * 0.5, r * 0.6, 24, 6), gold, Vector3(0, r * 0.35, 0))
	return n


## Soft music-note glow: three little notes drift up around him while a song plays.
func _update_notes(_delta: float) -> void:
	if _groove <= 0.0:
		for n: Label3D in _notes:
			n.visible = false
		return
	if _notes.is_empty():
		for i: int in 3:
			var n := Label3D.new()
			n.text = ["♪", "♫", "♪"][i]
			n.font_size = 48
			n.pixel_size = 0.0035
			n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			n.shaded = false
			n.no_depth_test = false
			n.outline_size = 0
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
			_notes.append(n)
	var g: Color = Glim.worn_color("glows")
	for i: int in _notes.size():
		var n: Label3D = _notes[i]
		var ph: float = fmod(_t * 0.45 + float(i) / 3.0, 1.0)  # rise 0..1, staggered
		var side: float = sin(float(i) * 2.4 + _t * 0.7)
		n.visible = true
		n.position = Vector3(side * 0.22, SIZE * 0.9 + ph * 0.45, cos(float(i) * 2.4) * 0.12)
		var c: Color = g.lerp(Color.WHITE, 0.3)
		c.a = sin(ph * PI) * 0.85 * _groove
		n.modulate = c


func set_light(range_m: float, energy: float) -> void:
	light_range = range_m
	light_energy = energy


## Jump to the follow point (after loading or when he's found).
func snap_to_target() -> void:
	if target:
		global_position = _follow_point()
		_vel = Vector3.ZERO
		_yaw = 0.0 if _sphere_up() != Vector3.ZERO else target.global_rotation.y  # [orbE]


func _follow_point() -> Vector3:
	if _sphere_up() != Vector3.ZERO:  # [orbE] round planet: beside his head in Lumi's own frame
		var at: Vector3 = target.global_position + target.global_basis.orthonormalized() * FOLLOW_OFFSET
		return clear_of(at, _play_eye(), _sphere_up())
	var b: Basis = Basis(Vector3.UP, target.global_rotation.y)
	return target.global_position + b * FOLLOW_OFFSET


## Where the play camera stands. Between walls it comes close to Lumi, and Juno hangs between them.
## INF for every other camera, such as a scene's own or photo mode's, and while Lumi looks through his lens.
func _play_eye() -> Vector3:
	var w: Variant = target.get("world")
	var orbit: Variant = (w as Object).get("orbit") if is_instance_valid(w) else null
	var cam: Variant = (orbit as Object).get("cam") if is_instance_valid(orbit) else null
	if not cam is SphereCam or (cam as SphereCam).lens_view or not is_instance_valid((cam as SphereCam).camera) or not (cam as SphereCam).camera.current:
		return Vector3.INF
	return (cam as SphereCam).camera.global_position


## `at`, moved away from the eye along the ground until it is LENS_M off.
static func clear_of(at: Vector3, eye: Vector3, up: Vector3) -> Vector3:
	if not eye.is_finite() or at.distance_to(eye) >= LENS_M:
		return at
	var high: float = (at - eye).dot(up)
	var flat: Vector3 = (at - eye).slide(up)
	if flat.length() < 0.05:
		return at
	return eye + up * high + flat.normalized() * sqrt(LENS_M * LENS_M - high * high)


## [orbE] Local up when the target walks a round planet (Patch.sphere), else ZERO.
func _sphere_up() -> Vector3:
	if target and is_instance_valid(target) and target.get("sphere") != null and target.has_method("up"):
		return target.call("up")
	return Vector3.ZERO


## [v4calm] Stuck to the pod: slumped, eyes shut, the lantern a dying ember that flickers now and
## then. While waking (wake 0..1): the flicker steadies, he straightens and his eyes open.
## [v5look] He has to be noticed on the white pod (owner item 43: a story character): a little
## larger while he hangs there, his shell scorched dark, eyes half shut and glowing faintly, and
## every few seconds the lantern stutters (two quick flashes that light the pod's shell beside
## him, sometimes with a spark). flare() makes him stutter at once (the intro's glance at him).
const STUCK_SCALE: float = 1.4
var _flare: float = 0.0
var _spark_t: float = 3.0
var _was_flash: bool = false


func flare(seconds: float = 1.5) -> void:
	_flare = maxf(_flare, seconds)


func _broken_pose() -> void:
	var w: float = clampf(wake, 0.0, 1.0) if not broken else 0.0
	var dt: float = get_process_delta_time()
	_flare = maxf(0.0, _flare - dt)
	var twitch: float = sin(_t * 23.0) * 0.03 if not Settings.reduced_motion and fmod(_t, 4.7) < 0.25 else 0.0
	_root.position = Vector3.ZERO
	_root.rotation = Vector3(lerpf(-0.5, 0.0, w) + twitch, 0.0, lerpf(0.4, 0.0, w))  # [v5look] head hanging (it tipped back, belly out)
	_root.scale = Vector3.ONE * lerpf(STUCK_SCALE, 1.0, w)
	# The stutter: two quick flashes every 2.9 s; a fast uneven flicker while flaring.
	var ph: float = fmod(_t, 2.9)
	var flash: bool = ph < 0.07 or (ph > 0.17 and ph < 0.27)
	if _flare > 0.0:
		flash = fmod(_t * 9.0, 1.0) < 0.45 or fmod(_t * 5.3, 1.0) < 0.2
	var calm: bool = Settings.calm_light()
	if calm:
		flash = false
	var ember: float = 0.3 + (2.4 if flash else 0.0)
	var flick: float = 0.3 if not calm and 0.0 < w and w < 0.7 and fmod(_t * 13.0, 1.0) >= 0.6 else 1.0
	_core_mat.emission_energy_multiplier = lerpf(ember, 3.6, w) * flick
	_display.set_shader_parameter("energy", lerpf(0.12 + (0.45 if flash else 0.0), 1.0, w))
	_display.set_shader_parameter("open_eye", smoothstep(0.32, 0.82, w))
	_shell_mat.set_shader_parameter("wake",w)
	_panel_mat.set_shader_parameter("wake",w)
	_accent_mat.albedo_color = _accent_base.darkened(0.55 * (1.0 - w))
	light.visible = w > 0.3 or flash
	light.omni_range = lerpf(1.7, 2.5, w)
	light.light_energy = w * 0.9 * flick if w > 0.3 else 0.9
	if broken and is_visible_in_tree():
		_spark_t -= dt
		if flash and not _was_flash and (_spark_t <= 0.0 or _flare > 0.0):
			_spark_t = randf_range(5.0, 9.0)
			Vfx.burst("sparkle", global_position, Color(1.0, 0.7, 0.3), 0.3)
	_was_flash = flash
	if not broken and w >= 1.0:
		_root.rotation = Vector3.ZERO
		_root.scale = Vector3.ONE


## How bright the lantern should be: full at night, a faint glow by day.
static func night_amount(time_of_day: float) -> float:
	var d: float = absf(fmod(time_of_day + 1.0, 1.0) - 0.5)  # 0 noon .. 0.5 midnight
	return smoothstep(0.18, 0.28, d)


## Keep the follower tracking Lumi while the receiver supplies the close-up.
## Restore subject to Lumi's own visibility, including a launch or a cut.
func set_in_receiver(active: bool) -> void:
	_in_receiver = active
	visible = not active and (not is_instance_valid(target) or target.is_visible_in_tree())


func _process(delta: float) -> void:
	_t += delta
	scanning = maxf(0.0, scanning - delta * 1.6)
	_halo.visible = not broken and wake >= 1.0
	if broken or wake < 1.0:  # [v4calm]
		_broken_pose()
		return
	if target and is_instance_valid(target):
		visible = not _in_receiver and target.is_visible_in_tree()
		var want: Vector3 = _follow_point()
		# Exact critically damped step. Keep the light at Lumi's shoulder even
		# at running speed and avoid overshooting after a long frame.
		var to: Vector3 = want - global_position
		if to.length() > 14.0:
			global_position = want
			_vel = Vector3.ZERO
		else:
			var k := 10.0 + minf(_vel.length(), 8.0) * 0.6
			var drift := _vel - to * k
			var decay := exp(-k * delta)
			global_position = want + (drift * delta - to) * decay
			_vel = (_vel - drift * k * delta) * decay
			# The step trails by a fixed time, so at the hover-sled's speed he hung four to six
			# metres back, between Lumi and the camera.
			global_position = want + (global_position - want).limit_length(LEASH_M)
		var su: Vector3 = _sphere_up()
		if su != Vector3.ZERO:  # [orbE] stand on the local up, face with Lumi (yaw is then frame-local)
			global_basis = target.global_basis.orthonormalized()
			_yaw = lerp_angle(_yaw, 0.0, clampf(delta * 4.0, 0.0, 1.0))
		# Face where he's going (or Lumi's facing when still), gently.
		var flat := Vector3(_vel.x, 0, _vel.z) if su == Vector3.ZERO else Vector3.ZERO
		if su == Vector3.ZERO:
			var face: float = atan2(-flat.x, -flat.z) if flat.length() > 0.4 else target.global_rotation.y
			_yaw = lerp_angle(_yaw, face, clampf(delta * 4.0, 0.0, 1.0))
	var still := Settings.reduced_motion
	_groove = 0.0 if still else move_toward(_groove, 1.0 if music_bpm > 0.0 else 0.0, delta * 1.5)
	if music_bpm > 0.0:
		_beat += delta * music_bpm / 60.0
	var hop: float = absf(sin(_beat * PI))  # one hop per beat
	_pose(delta, hop, still)
	_halo.position.y = _root.position.y - SIZE * 1.216
	if not has_meta("display_model"):
		_update_notes(delta)
	# One pair of luminous eyes on the glass. A quick squeeze, then a slower
	# reopening, with the gaze leading the helmet as he looks back at Lumi.
	_blink_t -= 0.0 if still else delta
	var blink := 1.0
	if not still and _blink_t < 0.20:
		blink = smoothstep(0.0, 0.095, absf(_blink_t - 0.105))
		if _blink_t <= 0.0:
			_blink_t = randf_range(2.5, 5.5)
	var joy := sin(_joy * PI)
	var glance := Vector2(-0.076 * _glance + 0.085 * _bank, -0.052 * scanning + 0.03 * joy)
	_display.set_shader_parameter("open_eye", blink * (1.0 - scanning * 0.49))
	_display.set_shader_parameter("gaze", glance)
	_smile_s = maxf(0.0, _smile_s - delta)
	_display.set_shader_parameter("cheer", maxf(smoothstep(0.0, 0.22, _smile_s), maxf(joy, hop * 0.6 * _groove)))
	_display.set_shader_parameter("energy", 1.0 + 0.2 * scanning)
	if _hat_mesh:
		_hat_socket.rotation = Vector3.ZERO if still else Vector3(0.035 * sin(_t * 3.1) - joy * 0.085, 0, -_bank * 0.3 - joy * 0.1)
	var night: float = night_amount(float(sky.get("time_of_day"))) if sky and is_instance_valid(sky) else 1.0
	var flare: float = scanning * (0.3 if still else 1.5)
	_core_mat.emission_energy_multiplier = 1.4 + 2.2 * night + flare * 3.0 + hop * 0.8 * _groove
	light.omni_range = lerpf(2.0, light_range, night) + flare * 2.0
	light.light_energy = lerpf(0.25, light_energy, night) + flare
	light.visible = light.light_energy > 0.05


## Lumi's beat, so the two of them land together.
func sync_beat(b: float) -> void:
	_beat += fposmod(b - _beat + 0.5, 1.0) - 0.5


func _pose(delta: float, hop: float, still: bool) -> void:
	_joy = 0.0 if still else maxf(0.0, _joy - delta * 1.25)
	var joy := sin(_joy * PI)
	var speed := clampf(_vel.length() / 5.0, 0.0, 1.0)
	# Bank around local up on a round planet. When Lumi pauses, glance
	# over his shoulder, then face the path again as soon as he moves.
	var side := _vel.dot(global_basis.x.normalized())
	var turn := clampf(-side * 0.07, -0.28, 0.28)
	var look := smoothstep(0.68, 0.96, sin(_t * 0.83)) if target and speed < 0.12 else 0.0
	_bank = 0.0 if still else lerpf(_bank, turn, 1.0 - exp(-8.0 * delta))
	_glance = 0.0 if still else lerpf(_glance, look, 1.0 - exp(-4.0 * delta))
	var aim := Vector2.ZERO
	if _guide_target is Vector3:
		var d := to_local(_guide_target as Vector3)
		var reach := Vector2(d.x, d.z).length()
		if reach > 0.02:
			aim.y = atan2(-d.x, -d.z) - _yaw
			aim.x = clampf(atan2(d.y, reach) + 0.22, -0.45, 0.24)
		_glance = 0.0
	var ease := 1.0 if still else 1.0 - exp(-delta * 9.0)
	_aim.x = lerpf(_aim.x, aim.x, ease)
	_aim.y = wrapf(lerp_angle(_aim.y, aim.y, ease), -PI, PI)
	_wings.pose(_t, speed, scanning, joy, _bank, still)
	if still:
		_root.position = Vector3.ZERO
		_root.rotation = Vector3(_aim.x, _yaw + _aim.y, 0)
		_top.rotation = Vector3.ZERO
		return
	var bob := lerpf(sin(_t * 2.1) * 0.046, hop * 0.07 - 0.02, _groove)
	var sway := lerpf(sin(_t * 1.7) * 0.06, sin(_beat * PI * 0.5) * 0.16, _groove)
	var display := has_meta("display_model")
	if display:
		bob *= 0.37
		joy *= 0.235
		sway *= 0.5
	_root.position.y = bob + joy * 0.14 - scanning * 0.038
	_root.rotation = Vector3(sin(_t * 1.3) * 0.07 - speed * 0.22 - scanning * 0.34 + joy * 0.17 + _aim.x,
		_yaw + _aim.y + _glance * 2.45, sway + _bank + _glance * 0.14 + joy * 0.22)
	_top.rotation.z = -_bank * 0.55 + sin(_t * 2.8) * 0.035 if _top_id in ["antenna", "sprout"] else 0.0
