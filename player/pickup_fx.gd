class_name PickupFx
extends Node3D
## Lumi's pickup, fully pooled. [fx] A physical take, with weight (the owner's direction of 8 Dec:
## calm, honest work; no light show):
##   loose    the piece rocks and is dragged a hand's width toward the scoop (a puff of dust where
##            it lay), under one soft work light from the open claw;
##   haul     it comes up in a low arc, slow to start and quicker into the chest, rolling toward Lumi;
##   in       it goes small only at the hopper's mouth, and the chest panel answers with one soft pop.
## Big pieces start slower and roll less. Before a take, one thin ring (and a small bead over it,
## seen over Lumi's head) marks the piece the next pulse will take.
## Everything is drawn from a fixed pool of flyer meshes plus ONE ImmediateMesh (the light, the ring,
## the pop in a single additive draw), so a pickup allocates no nodes. Colours: FxPalette (the
## beam is Lumi's cyan, docs/ART_DIRECTION.md section 4; it is thin and soft, one per piece).

const POOL: int = 12
const POP_TIME: float = 0.14

var model: PatchModel

var _slots: Array[Slot] = []
var _seq: int = 0
var _im: ImmediateMesh
var _im_node: MeshInstance3D
var _rng := RandomNumberGenerator.new()
var _cam_pos := Vector3.ZERO
var _cam_right := Vector3.RIGHT
var _cam_up := Vector3.UP
var _low: bool = false
var _hum: float = 0.0
var _snd_cool: Dictionary = {"blip": 0.0, "sparkle": 0.0, "whoosh": 0.0, "pop": 0.0, "servo": 0.0}
var _verts: int = 0
var _beam_on: bool = false
## [v6feel] The piece the next scoop pulse will take (world position, null = nothing in reach): a dim
## reticle on it, before the bright lock. Set by Patch every tick.
var aim: Variant = null
var aim_radius: float = 0.2
var _aim_pos := Vector3.ZERO
var _aim_r: float = 0.2
var _aim_a: float = 0.0
var _aim_t: float = 0.0
## [v6feel] Local up for the ground reticles (they lay in world XZ: wrong on a round planet).
var up_dir := Vector3.UP


class Slot:
	var active: bool = false
	var t: float = 0.0
	var dur: float = 0.4
	var big: bool = false
	var seq: int = 0
	var start := Vector3.ZERO
	var start_basis := Basis.IDENTITY
	var radius: float = 0.15
	var tint := Color.WHITE
	var spin := Vector3.ZERO
	var phase: float = 0.0
	var pos := Vector3.ZERO
	var burst_pos := Vector3.ZERO
	var flyer: MeshInstance3D
	var mat: ShaderMaterial
	var popped: bool = false
	var streamed: bool = false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.randomize()
	var glow_shader: Shader = preload("res://art/shaders/pickup_glow.gdshader")
	for i: int in POOL:
		var s := Slot.new()
		s.flyer = MeshInstance3D.new()
		s.flyer.visible = false
		s.flyer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.mat = ShaderMaterial.new()
		s.mat.shader = glow_shader
		s.mat.set_shader_parameter("seed", float(i) * 1.7)
		s.flyer.material_overlay = s.mat
		add_child(s.flyer)
		_slots.append(s)
	var trail := CleanTrail.new()  # [fx] the ground turns clean where junk was taken (globe only)
	trail.name = "CleanTrail"
	trail.patch = get_parent() as Node3D
	add_child(trail)
	_im = ImmediateMesh.new()
	_im_node = MeshInstance3D.new()
	_im_node.mesh = _im
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/pickup_fx.gdshader")
	_im_node.material_override = m
	_im_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The batch spans the whole scene around Patch; never let it be frustum-culled.
	_im_node.custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4))
	add_child(_im_node)


## Starts the show for one piece. `dur` must match the gameplay arrival timer.
func launch(mesh: Mesh, xf: Transform3D, dur: float, big: bool, tint: Color) -> void:
	var s: Slot = _free_slot()
	_seq += 1
	_low = Settings.quality <= 0
	s.active = true
	s.t = 0.0
	s.dur = dur
	s.big = big
	s.seq = _seq
	s.start = xf.origin
	s.start_basis = xf.basis
	s.pos = xf.origin
	s.burst_pos = xf.origin
	s.tint = tint
	s.popped = false
	s.streamed = false
	s.phase = _rng.randf() * TAU
	s.spin = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.3, 0.3))  # a little of its own on top of the roll
	var sc: Vector3 = xf.basis.get_scale()
	s.radius = clampf(mesh.get_aabb().size.length() * 0.5 * maxf(sc.x, maxf(sc.y, sc.z)), 0.06, 0.6) if mesh else 0.15
	s.flyer.mesh = mesh
	s.flyer.global_transform = xf
	s.flyer.visible = true
	s.mat.set_shader_parameter("amount", 0.0)
	s.mat.set_shader_parameter("heat", 0.0)
	if model:
		model.eye_flash(0.6 if big else 0.35)
	# [fx] One quiet sound as it comes loose (was blip + servo + sparkle + whoosh + pop per piece).
	_sfx("servo", (1.0 if big else 1.6) + _rng.randf_range(-0.1, 0.1), -21.0, 0.16)
	if big:
		EventBus.shake_requested.emit(0.04)
	Vfx.burst("dust", xf.origin + up_dir * 0.05, FxPalette.dust(0.4), 0.45 if big else 0.25)


func _free_slot() -> Slot:
	var oldest: Slot = _slots[0]
	for s: Slot in _slots:
		if not s.active:
			return s
		if s.seq < oldest.seq:
			oldest = s
	_finish(oldest)
	return oldest


func _finish(s: Slot) -> void:
	s.active = false
	s.flyer.visible = false
	s.flyer.mesh = null


func active_count() -> int:
	var n: int = 0
	for s: Slot in _slots:
		if s.active:
			n += 1
	return n


func _sfx(sound: String, pitch: float, db: float, cool: float) -> void:
	if float(_snd_cool.get(sound, 0.0)) > 0.0:
		return
	_snd_cool[sound] = cool
	Audio.play(sound, pitch, db, 0.06, "scoop")  # [v6sound] trims and gaps: "scoop:<sound>" in data/sound.json


func _process(delta: float) -> void:
	for k: String in _snd_cool:
		_snd_cool[k] = maxf(0.0, float(_snd_cool[k]) - delta)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		_cam_pos = cam.global_position
		_cam_right = cam.global_basis.x
		_cam_up = cam.global_basis.y
	var newest: Slot = null
	var any: bool = false
	for s: Slot in _slots:
		if not s.active:
			continue
		any = true
		s.t += delta
		if s.t >= s.dur + POP_TIME:
			_finish(s)
			continue
		_animate(s, delta)
		if s.t < s.dur * 0.62 and (newest == null or s.seq > newest.seq):
			newest = s
	if model and (newest or _beam_on):
		@warning_ignore("incompatible_ternary")
		model.beam_at(newest.pos if newest else null, newest.big if newest else false)
	_beam_on = newest != null
	# Soft continuous hum while anything is in the beam.
	_hum = move_toward(_hum, 1.0 if newest else 0.0, delta * (6.0 if newest else 3.0))
	Audio.loop("beam_hum", _hum)
	_im.clear_surfaces()
	var holder: Node = get_parent()
	if holder and holder.has_method("up"):
		up_dir = holder.call("up")
	_aim_t += delta
	if aim != null:
		if _aim_a <= 0.01 or (aim as Vector3).distance_squared_to(_aim_pos) > 0.0004:
			_aim_t = 0.0  # a new target: the ring closes in on it
		_aim_pos = aim
		_aim_r = aim_radius
	_aim_a = move_toward(_aim_a, 1.0 if aim != null else 0.0, delta * (10.0 if aim != null else 6.0))
	if (not any and _aim_a <= 0.01) or cam == null:
		return
	_verts = 0
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if _aim_a > 0.01:
		var close: float = lerpf(1.35, 1.0, 1.0 - pow(1.0 - clampf(_aim_t / 0.12, 0.0, 1.0), 3.0))
		# [fx] One thin ring on the ground round the piece (it closes in on a new one), steady. It
		# was two counter-turning bracket rings, a pulsing bead and a light stalk.
		var sz: float = (minf(_aim_r, 0.45) * 1.3 + 0.2) * close
		_flat(_aim_pos + up_dir * 0.06, sz, Color(_glow(), 0.8 * _aim_a), 0.0)
		# and a small bead over it, high enough to show over Lumi's head: the ring lies under the
		# junk and, right in front of him, behind his body from the follow camera.
		var top: Vector3 = _aim_pos + up_dir * (minf(_aim_r, 0.45) + 0.95)
		_sprite(top, 0.07, Color(_glow(), 0.8 * _aim_a))
	for s: Slot in _slots:
		if s.active:
			_draw_slot(s)
	if _verts == 0:
		# A surface needs at least one triangle; emit an invisible one.
		_sprite(_cam_pos + Vector3(0, -1000, 0), 0.0, Color(0, 0, 0, 0))
	_im.surface_end()


func _animate(s: Slot, _delta: float) -> void:
	var u: float = s.t / s.dur
	var chest: Vector3 = model.chest_world() if model else s.start
	var to: Vector3 = chest - s.start
	var flat: Vector3 = to - up_dir * to.dot(up_dir)
	var toward: Vector3 = flat.normalized() if flat.length() > 0.01 else Vector3.ZERO
	# Loose: rocks where it lies and is dragged a little toward the scoop.
	var loose_end: float = 0.24 if s.big else 0.16
	var lu: float = clampf(u / loose_end, 0.0, 1.0)
	var drag: Vector3 = toward * minf(0.12, flat.length() * 0.2) * lu * lu
	var rock: float = sin(lu * PI) * (0.1 if s.big else 0.16)
	# Haul: a low arc to the hopper, slow off the ground and quicker in (it has weight).
	var hu: float = clampf((u - loose_end) / (0.97 - loose_end), 0.0, 1.0)
	var e: float = hu * hu * (1.6 - 0.6 * hu) if s.big else hu * hu * (2.0 - hu)
	var from: Vector3 = s.start + drag
	var arc_h: float = 0.12 + minf(s.radius, 0.4) * 0.5
	var mid: Vector3 = from.lerp(chest, 0.45) + up_dir * (maxf(0.0, (chest - from).dot(up_dir)) * 0.5 + arc_h)
	s.pos = from.lerp(mid, e).lerp(mid.lerp(chest, e), e)
	s.burst_pos = s.pos
	# It rolls toward Lumi as it comes (about the axis across its way), big pieces less.
	var axis: Vector3 = up_dir.cross(toward)
	var roll: float = (rock + e * (1.1 if s.big else 2.2)) if axis.length() > 0.5 else 0.0
	var b: Basis = Basis(axis.normalized(), roll) if axis.length() > 0.5 else Basis.IDENTITY
	b = b * Basis.from_euler(s.spin * e)
	# Small only at the hopper's mouth.
	var shrink: float = lerpf(1.0, 0.22, smoothstep(0.62, 1.0, hu))
	s.flyer.global_transform = Transform3D(b * s.start_basis, s.pos)
	s.flyer.scale *= Vector3.ONE * shrink
	s.flyer.visible = u < 0.97
	s.mat.set_shader_parameter("amount", smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.8, 0.97, u)))
	s.mat.set_shader_parameter("glow_color", _glow())
	if not s.streamed and hu >= 0.5:
		s.streamed = true
		if s.big:
			_sfx("whoosh", 1.2 + _rng.randf_range(-0.1, 0.1), -23.0, 0.2)
	if not s.popped and u >= 0.97:
		s.popped = true
		if model:
			model.hopper_pulse(0.7 if s.big else 0.4)


## The tool light: the worn design's laser colour, else FxPalette.LUMI (cyan is Lumi's).  [skins]
func _glow() -> Color:
	return FxPalette.work_of(model)


func _draw_slot(s: Slot) -> void:
	var u: float = s.t / s.dur
	var glow: Color = _glow()
	# The work light: one soft beam from the open claw to the piece while it comes loose and starts
	# up; gone before the piece reaches the chest.
	var las: float = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.45, 0.7, u))
	if las > 0.01 and model:
		var claw: Vector3 = model.claw_point()
		_ribbon(claw, s.pos, 0.05 + minf(s.radius, 0.3) * 0.12, Color(glow, 0.16 * las))
		_ribbon(claw, s.pos, 0.012, Color(glow, 0.45 * las))
	# One soft pop of light on the chest panel as it lands.
	if s.popped and model:
		var pu: float = clampf((s.t - s.dur * 0.97) / POP_TIME, 0.0, 1.0)
		_sprite(model.chest_world(), (0.16 if s.big else 0.11) * (0.7 + pu * 0.6), Color(glow, 0.5 * (1.0 - pu)))


# --- Geometry helpers (one shared additive surface) ----------------------------------

func _v(p: Vector3, uv: Vector2, mode: float, ang: float, c: Color) -> void:
	_im.surface_set_color(c)
	_im.surface_set_uv(uv)
	_im.surface_set_uv2(Vector2(mode, ang))
	_im.surface_add_vertex(p)
	_verts += 1


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, mode: float, ang: float, uv_x: bool) -> void:
	# a-b-c-d counter-clockwise; ribbons pin UV.x at 0.5 so only the cross profile shows.
	var ua := Vector2(0.5, 0.0) if uv_x else Vector2(0, 0)
	var ub := Vector2(0.5, 0.0) if uv_x else Vector2(1, 0)
	var uc := Vector2(0.5, 1.0) if uv_x else Vector2(1, 1)
	var ud := Vector2(0.5, 1.0) if uv_x else Vector2(0, 1)
	_v(a, ua, mode, ang, col)
	_v(b, ub, mode, ang, col)
	_v(c, uc, mode, ang, col)
	_v(a, ua, mode, ang, col)
	_v(c, uc, mode, ang, col)
	_v(d, ud, mode, ang, col)


func _ribbon(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var dir: Vector3 = b - a
	if dir.length_squared() < 1e-6:
		return
	var side: Vector3 = dir.cross(_cam_pos - (a + b) * 0.5)
	if side.length_squared() < 1e-8:
		return
	side = side.normalized() * w
	# Extend the ends by half a width so joints between arc segments overlap.
	var ext: Vector3 = dir.normalized() * w * 0.5
	_quad(a - ext - side, b + ext - side, b + ext + side, a - ext + side, col, 0.0, 0.0, true)


func _sprite(c: Vector3, size: float, col: Color) -> void:
	var r: Vector3 = _cam_right * size
	var u: Vector3 = _cam_up * size
	_quad(c - r - u, c + r - u, c + r + u, c - r + u, col, 0.0, 0.0, false)


func _flat(c: Vector3, size: float, col: Color, ang: float) -> void:
	var x: Vector3 = up_dir.cross(Vector3.FORWARD if absf(up_dir.z) < 0.9 else Vector3.RIGHT).normalized() * size  # [v6feel] on the local ground
	var z: Vector3 = x.cross(up_dir)
	_quad(c - x - z, c + x - z, c + x + z, c - x + z, col, 1.0, ang, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		_hum = 0.0
		Audio.loop("beam_hum", 0.0)
