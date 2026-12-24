class_name BotBadge
extends Node3D
## [v6crew] The small state light over a globe robot, so you can read a crew at a glance:
## a lamp in the robot's role colour (the Command view's legend colours) that pulses while it
## works, glows steady while it carries or travels, turns grey with a "z" when it has nothing to
## do and amber with a "!" when it needs the player (out of seeds, zone done, bales piling up).
## A new robot's lamp flashes white while it says hello. Drips spray water while they water.
## Hidden past FAR_M so hundreds of robots stay cheap.
## With shapes beside colours (Settings.show_shapes) the lamp is the job's own mark on a dark plate
## (RoleMark), which holds still.
## Rank: a robot's Mk tier shows as a row of gold diamonds under the lamp (facing the camera) (Mk II two, Mk III
## three, Mk IV four; Mk I none), on top of the tier's own model look, so growth reads from afar.

const FAR_M: float = 70.0
const GREY := Color(0.62, 0.63, 0.66)
const AMBER := Color(1.0, 0.62, 0.12)
const ROLE_COL: Dictionary = {
	"find": Color("#cf89ff"),
	"clean": Color(1.0, 0.72, 0.3), "haul": Color(0.45, 0.72, 1.0), "plant": Color(0.55, 0.9, 0.5),
	"water": Color(0.4, 0.9, 0.95), "skim": Color(0.35, 0.85, 0.75),
}

var state: int = -1
var role: String = "clean"
var _lamp: Sprite3D
var _glyph: Label3D
var _mark: Sprite3D  # the job's mark in the lamp's place, only with shapes on
var _spray: CPUParticles3D
var _t: float = 0.0
var _size: float = 1.0  # the lamp's, as it pulses
var tier: int = 0
var _ranks: Node3D
static var _bulb_tex: ImageTexture
const LAMP_M: float = 0.2  ## the lamp across, with its dark rim
static var _pip_tex: ImageTexture
const RANK_GAP: float = 0.17  # [v7look] metres between pips in the row
const PIP_PX: float = 0.0048  # [v7look] a 32 px diamond is about 15 cm
const MARK_M: float = 0.32  ## the mark's plate across
const MARK_UP: float = 0.1  ## and how far it stands over the lamp's place, clear of the pips
const GLYPH_UP: float = 0.3  ## the "z" or "!" over the lamp
const GLYPH_UP_MARK: float = 0.53  ## and over a mark, which it covered


static func role_color(p_role: String) -> Color:
	return ROLE_COL.get(p_role, ROLE_COL["clean"])


## Lamp colour and glyph for a state (CrewTalk's enum): [colour, glyph, pulse Hz].
static func look(p_state: int, p_role: String) -> Array:
	var c: Color = role_color(p_role)
	match p_state:
		CrewTalk.WORK:
			return [c, "", 2.2]
		CrewTalk.CARRY:
			return [c, "", 0.0]
		CrewTalk.MOVE:
			return [c.darkened(0.35), "", 0.0]
		CrewTalk.HELP:
			return [AMBER, "!", 1.2]
		CrewTalk.HELLO:
			return [Color(1, 1, 1), "", 5.0]
	return [GREY, "z", 0.0]


## Height of the top of a robot's model above its origin (the lamp sits just over it).
static func top_of(root: Node3D) -> float:
	var top: float = 0.0
	if root == null:
		return 0.9
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		var xf: Transform3D = Transform3D.IDENTITY
		var cur: Node3D = mi
		while cur != null and cur != root:
			xf = cur.transform * xf
			cur = cur.get_parent() as Node3D
		var bb: AABB = xf * mi.mesh.get_aabb()
		if bb.size.y < 2.5:  # beams and tractor fields are not the body
			top = maxf(top, bb.end.y)
	return clampf(top, 0.5, 2.2) if top > 0.0 else 0.9


## Pips shown for a tier index (0 = Mk I).
static func pips_for(p_tier: int) -> int:
	return 0 if p_tier <= 0 else p_tier + 1


func setup(p_role: String, height: float = 1.2, p_tier: int = 0) -> void:
	role = p_role
	position = Vector3(0, height, 0)
	# A painted round lamp that faces the camera, bright in the middle, with a dark rim. It was an unshaded ball
	# of ten sides: beside the camera a flat disc with corners.
	if _bulb_tex == null:
		_bulb_tex = ImageTexture.create_from_image(_bulb_image(64))
	_lamp = Sprite3D.new()
	_lamp.name = "Lamp"
	_lamp.texture = _bulb_tex
	_lamp.pixel_size = LAMP_M / _bulb_tex.get_width()
	_lamp.shaded = false
	_lamp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.visibility_range_end = FAR_M
	add_child(_lamp)
	_glyph = Label3D.new()
	_glyph.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_glyph.font_size = 96
	_glyph.pixel_size = 0.0045
	_glyph.outline_size = 24
	_glyph.outline_modulate = Color(0.05, 0.05, 0.06, 0.9)
	_glyph.position = Vector3(0, GLYPH_UP, 0)
	_glyph.visibility_range_end = FAR_M * 0.6
	_glyph.visible = false
	add_child(_glyph)
	set_state(CrewTalk.IDLE)
	set_tier(p_tier)
	Settings.changed.connect(_sync_look)


## [v6crew] The rank pips for a Mk tier (rebuilt on an upgrade).
func set_tier(p_tier: int) -> void:
	tier = p_tier
	if _ranks != null:
		remove_child(_ranks)
		_ranks.queue_free()
		_ranks = null
	var n: int = pips_for(tier)
	if n == 0:
		return
	# [v7look] A row of gold diamonds between the head and the lamp, turned to face the camera
	# (_process). The old 4 cm diamonds circling the lamp could not be seen in a close-up render,
	# and bigger ones smeared into the orange lamp as they spun.
	if _pip_tex == null:
		_pip_tex = ImageTexture.create_from_image(_diamond_image(32))
	_ranks = Node3D.new()
	_ranks.name = "Ranks"
	_ranks.position = Vector3(0, -0.15, 0)
	add_child(_ranks)
	for i: int in n:
		var sp := Sprite3D.new()
		sp.texture = _pip_tex
		sp.pixel_size = PIP_PX
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.visibility_range_end = FAR_M
		sp.position = Vector3((float(i) - float(n - 1) * 0.5) * RANK_GAP, 0, 0)
		_ranks.add_child(sp)


## The lamp's picture, in greys: the state's colour is multiplied onto it.
static func _bulb_image(px: int) -> Image:
	var img := Image.create(px, px, true, Image.FORMAT_RGBA8)
	var c: float = (px - 1) * 0.5
	for y: int in px:
		for x: int in px:
			var d: float = Vector2(x - c, y - c).length() / c
			if d <= 0.8:
				var v: float = lerpf(1.0, 0.5, smoothstep(0.35, 0.8, Vector2(x - c * 0.9, y - c * 0.85).length() / c))
				img.set_pixel(x, y, Color(v, v, v))
			elif d <= 1.0:
				img.set_pixel(x, y, Color(0.09, 0.09, 0.1))
	img.generate_mipmaps()
	return img


## [v7look] A gold diamond with a dark rim on a clear square (the rank pip's picture).
static func _diamond_image(px: int) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	var c: float = (px - 1) * 0.5
	for y: int in px:
		for x: int in px:
			var d: float = (absf(x - c) + absf(y - c)) / c  # 1 at the diamond's edge
			if d <= 0.78:
				img.set_pixel(x, y, UITheme.GOLD.lightened(0.15 * (1.0 - d)))
			elif d <= 1.0:
				img.set_pixel(x, y, Color(0.12, 0.08, 0.03))
	return img


func set_state(p_state: int) -> void:
	if p_state == state:
		return
	state = p_state
	var lk: Array = look(state, role)
	_sync_look()
	_glyph.text = str(lk[1])
	_glyph.visible = str(lk[1]) != ""
	_size = 1.0


## The lamp's colour for the player's eyes, or the job's mark in its place.
func _sync_look() -> void:
	var c: Color = FxPalette.shown(look(state, role)[0])
	_lamp.modulate = c
	_glyph.modulate = c
	var shapes: bool = Settings.show_shapes()
	_lamp.visible = not shapes
	_glyph.position.y = GLYPH_UP_MARK if shapes else GLYPH_UP
	if shapes and _mark == null:
		_mark = Sprite3D.new()
		_mark.name = "Mark"
		_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_mark.pixel_size = MARK_M / RoleMark.TEX_PX
		_mark.shaded = false
		_mark.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mark.visibility_range_end = FAR_M
		_mark.position = Vector3(0, MARK_UP, 0)
		add_child(_mark)
	if _mark != null:
		_mark.visible = shapes
	if shapes:
		_mark.texture = RoleMark.texture(role)
		_mark.modulate = c


## Another job for the same robot: the lamp takes its colour.
func set_role(p_role: String) -> void:
	role = p_role
	var now := state
	state = -1
	set_state(now)


## Water spray at `at` (local to the robot) while `on`: a Drip watering.
func set_spray(on: bool, at: Vector3 = Vector3.ZERO) -> void:
	if not on and _spray == null:
		return
	if _spray == null:
		_spray = CPUParticles3D.new()
		_spray.amount = 18
		_spray.lifetime = 0.55
		_spray.direction = Vector3(0, 0.25, -1)
		_spray.spread = 22.0
		_spray.initial_velocity_min = 1.6
		_spray.initial_velocity_max = 2.4
		_spray.gravity = Vector3(0, -6.0, 0)
		var m := SphereMesh.new()
		m.radius = 0.035
		m.height = 0.07
		m.radial_segments = 6
		m.rings = 3
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = Color(0.55, 0.88, 1.0)
		m.material = mm
		_spray.mesh = m
		_spray.visibility_range_end = FAR_M
		add_child(_spray)
	_spray.position = at - position
	_spray.emitting = on


func _process(delta: float) -> void:
	_t += delta
	var hz: float = float(look(state, role)[2])
	if hz > 0.0:
		var k: float = 0.5 + 0.5 * sin(_t * TAU * hz)
		if state == CrewTalk.HELLO and Settings.calm_light():
			k = 0.5  # no white flashing
		_size = lerpf(0.85, 1.15, k)
		if state == CrewTalk.HELLO:
			_lamp.modulate = Color(1, 1, 1).lerp(FxPalette.shown(role_color(role)), k)
	if _glyph.visible:
		_glyph.position.y = 0.3 + 0.04 * sin(_t * 2.0)
		if _mark != null and _mark.visible:
			_glyph.position.y += MARK_UP + 0.05
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam and _lamp.visible and global_position.distance_squared_to(cam.global_position) < FAR_M * FAR_M:
		_lamp.global_basis = cam.global_basis.orthonormalized() * _size  # not a billboard: that ignores the size
	if _ranks != null:  # [v7look] the row faces the camera, turning about the robot's up
		if cam:
			var up: Vector3 = global_basis.y.normalized()
			var to: Vector3 = cam.global_position - _ranks.global_position
			to -= up * to.dot(up)
			if to.length() > 0.01:
				var z: Vector3 = to.normalized()
				_ranks.global_basis = Basis(up.cross(z).normalized(), up, z)
