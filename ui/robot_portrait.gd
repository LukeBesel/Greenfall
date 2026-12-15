class_name RobotPortrait
extends PanelContainer
## [machines2] The Bot Bay's picture of a robot type (docs/MACHINE_SCREENS.md "Bot Bay"): the real
## model (RobotVisual in the type's tier look, with its Locker parts and glow colour) standing on a
## warm dark studio floor, three-quarter view, idling: the head glances about and the eyes blink.
## It does not spin and has no glow ring on the floor. A locked type is a dark silhouette.
##
## Cost: ONE SubViewport for the whole Bot Bay. take() hands the same portrait from one detail plate
## to the next (ListDetail frees the old plate and builds the new one on a selection change), the
## stage (viewport, lights, floor) is freed when the screen hides and the robot is rebuilt only
## when what it shows changes (show_robot with a new type / tier / look / parts), never per frame.

const FOV: float = 30.0
const YAW_DEG: float = 215.0  # faces the viewer's right (towards the text beside it)
const PITCH_DEG: float = 17.0
## The idle runs slower than out in the world: a calm picture on a still screen, not a show.
const IDLE_PACE: float = 0.6
## The least height it gives up to on a short screen (interface units).
const MIN_H: float = 64.0
const BG := Color(0.058, 0.053, 0.047)
const POOL := Color(0.235, 0.205, 0.168)  # the lit floor behind and under the robot
const SIL := Color(0.035, 0.031, 0.027)  # a locked robot
const SIL_RIM := Color(0.70, 0.53, 0.31)  # its edge, caught by the golden back light
## A locked robot: flat dark paint with a warm edge, so its shape reads on the dark floor.
const SIL_SHADER: String = """shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 body : source_color;
uniform vec3 rim : source_color;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = mix(body, rim, f * 0.9);
}
"""

## Still too tall for the room at MIN_H: the plate may drop what it can spare (BuildPlate's eyebrow;
## TierPlate and the Fabricator give the picture up, set_px brings it back on the next plate).
signal squeeze

## The one portrait, between two detail plates.
static var _one: WeakRef
static var _floor_mat: StandardMaterial3D
static var _blob_mat: StandardMaterial3D
static var _sil_mat: ShaderMaterial
## Dev / tests: how many robots were built and the last build's time (ms).
static var builds: int = 0
static var last_build_ms: float = 0.0

var type_id: String = ""
var tier: int = 0
var locked: bool = false
var _parts: Dictionary = {}
var _glow: String = ""

var _box: SubViewportContainer
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _blob: MeshInstance3D
var _bot: RobotVisual
var _built_key: String = ""
var _aabb := AABB(Vector3(-0.4, 0, -0.4), Vector3(0.8, 1.0, 0.8))
var _tag: Label
var _lock: Control
## Fitting the room (_fit): the size asked, frames to wait, the detail's scroll.
var squeezed: bool = false
var _target := Vector2(200, 150)
var _settle: int = 3
var _dsc: ScrollContainer


## The Bot Bay's portrait: the one that is not on screen now, or a new one.
static func take() -> RobotPortrait:
	var p: RobotPortrait = _one.get_ref() as RobotPortrait if _one != null else null
	if p != null and is_instance_valid(p) and not p.is_queued_for_deletion() and not p.is_inside_tree():
		var par: Node = p.get_parent()
		if par != null:
			par.remove_child(p)
		return p
	p = RobotPortrait.new()
	_one = weakref(p)
	return p


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", MachineKit.fill(BG, 3, 0, MachineKit.SEAM))
	clip_contents = true
	_tag = MachineKit.text("", 13, MachineKit.MUTED, MachineKit.caps_font())
	_lock = BenchKit.Glyph.new("lock", 18.0, MachineKit.FAINT)
	var over := MarginContainer.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		over.add_theme_constant_override("margin_" + side, 8)
	var corner := HBoxContainer.new()
	corner.add_theme_constant_override("separation", 6)
	corner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	corner.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	corner.add_child(_lock)
	corner.add_child(_tag)
	over.add_child(corner)
	add_child(over)
	custom_minimum_size = _target


## The portrait's size on screen (the 3D picture follows it). x = 0: as wide as its column.
## On a short screen (interface scale 1.5 at 720p) it gives up height, down to MIN_H, so the detail
## above the cost and button fits without scrolling (_fit).
func set_px(px: Vector2) -> void:
	_target = px.round()
	custom_minimum_size = _target
	_settle = 3
	squeezed = false
	visible = true  # a plate before may have given it up (squeeze)
	_tag_fit()


## The tier tag in the corner only while there is room for it beside the robot.
func _tag_fit() -> void:
	_tag.visible = _tag.text != "" and custom_minimum_size.y >= 90.0



## How tall the picture is for this screen: about a quarter of the window's height in interface
## units, so at interface scale 1.5 on 720p the detail panel still fits without scrolling.
static func height_for(c: Control) -> float:
	var h: float = 720.0
	if c != null and c.is_inside_tree():
		h = c.get_viewport().get_visible_rect().size.y
	return clampf(roundf(h * 0.235), 100.0, 176.0)


## What to show. Cheap to call often: the robot is rebuilt only when this changes.
func show_robot(p_type: String, p_tier: int, p_locked: bool, parts: Dictionary = {}, glow: String = "") -> void:
	type_id = p_type
	tier = clampi(p_tier, 0, maxi(Economy.robot_tiers.size() - 1, 0))
	locked = p_locked
	_parts = parts
	_glow = glow
	_tag.text = "" if locked or Economy.robot_tiers.is_empty() else Economy.tier_name(tier).to_upper()
	_tag_fit()
	_lock.visible = locked
	_sync()


func key() -> String:
	return "%s|%d|%s|%s|%s" % [type_id, tier, str(locked), JSON.stringify(_parts), _glow]


func _ready() -> void:
	_sync()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
		_sync.call_deferred()
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
		_dsc = null
		_settle = 3


## The detail's scroll (ListDetail): when its text is taller than the room, take the difference off
## the picture's height (keeping its shape); when room comes free, grow back towards the size asked.
## A few float compares a frame, only while the portrait is on screen.
func _fit() -> void:
	if _settle > 0:  # ListDetail sizes its scroll a frame after a selection: wait for it
		_settle -= 1
		return
	if _dsc == null:
		var n: Node = get_parent()
		while n != null and not (n is ScrollContainer):
			n = n.get_parent()
		_dsc = n as ScrollContainer
		if _dsc == null:
			_settle = 1 << 30  # not in a scroll: keep the size asked
			return
	if _dsc.get_child_count() == 0 or _dsc.size.y < 40.0:
		return
	var over: float = (_dsc.get_child(0) as Control).get_combined_minimum_size().y - _dsc.size.y
	var h: float = custom_minimum_size.y
	var to: float = h
	if over > 1.0:
		to = maxf(MIN_H, h - over)
		if to >= h - 0.5 and not squeezed:
			squeezed = true
			squeeze.emit()
	elif over < -1.0 and h < _target.y:
		to = minf(_target.y, h - over)
	if absf(to - h) > 0.5:
		to = roundf(to)
		custom_minimum_size = Vector2(roundf(_target.x * to / _target.y) if _target.x > 0.0 else 0.0, to)
		_tag_fit()


## On screen: the stage and the robot as asked. Hidden (the Bot Bay closed): no viewport at all.
func _sync() -> void:
	if not is_inside_tree():
		return
	if not is_visible_in_tree():
		_drop_stage()
		return
	if _vp == null:
		_make_stage()
	if type_id != "" and key() != _built_key:
		_build_robot()


func _make_stage() -> void:
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.show_behind_parent = false
	add_child(_box)
	move_child(_box, 0)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_vp.positional_shadow_atlas_size = 0
	_box.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.66, 0.58)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	# Lights: a warm key from the front left, a golden-hour rim from behind on the right. Omni
	# lights, so the robots out in the world never take this studio's key for their sun.
	for l: Array in [[Vector3(-2.4, 3.2, 3.0), 2.6, Color(1.0, 0.93, 0.83), 12.0], [Vector3(2.6, 2.4, -2.6), 2.4, Color(1.0, 0.74, 0.42), 9.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_energy = l[1]
		o.light_color = l[2]
		o.omni_range = l[3]
		o.omni_attenuation = 0.6
		o.shadow_enabled = false
		_vp.add_child(o)
	_mats()
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7.0, 7.0)
	fl.mesh = pm
	fl.material_override = _floor_mat
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.position.z = -0.9  # the pool of light lies a little behind the robot: its shape reads against it
	_vp.add_child(fl)
	_blob = MeshInstance3D.new()  # a soft contact shadow, so the robot stands on the floor
	var bm := PlaneMesh.new()
	bm.size = Vector2(1.0, 1.0)
	_blob.mesh = bm
	_blob.material_override = _blob_mat
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.position.y = 0.004
	_vp.add_child(_blob)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.current = true
	_vp.add_child(_cam)
	_pivot = Node3D.new()
	_pivot.rotation_degrees.y = YAW_DEG
	_vp.add_child(_pivot)
	_box.resized.connect(_frame)
	_built_key = ""


func _drop_stage() -> void:
	if _box == null:
		return
	remove_child(_box)
	_box.queue_free()
	_box = null
	_vp = null
	_pivot = null
	_cam = null
	_blob = null
	_bot = null
	_built_key = ""


static func _mats() -> void:
	if _floor_mat != null:
		return
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_floor_mat.albedo_texture = _radial(POOL, BG, 0.0, 1.0)
	_floor_mat.disable_receive_shadows = true
	_blob_mat = StandardMaterial3D.new()
	_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blob_mat.albedo_texture = _radial(Color(0.0, 0.0, 0.0, 0.62), Color(0.0, 0.0, 0.0, 0.0), 0.15, 1.0)
	_blob_mat.disable_receive_shadows = true
	_blob_mat.render_priority = 1
	var sh := Shader.new()
	sh.code = SIL_SHADER
	_sil_mat = ShaderMaterial.new()
	_sil_mat.shader = sh
	_sil_mat.set_shader_parameter("body", SIL)
	_sil_mat.set_shader_parameter("rim", SIL_RIM)


static func _radial(inner: Color, outer: Color, from: float, to: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	g.set_offset(0, from)
	g.set_offset(1, to)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 128
	t.height = 128
	return t


func _build_robot() -> void:
	var t0: int = Time.get_ticks_usec()
	_built_key = key()
	if _bot != null and is_instance_valid(_bot):
		_pivot.remove_child(_bot)
		_bot.queue_free()
	_bot = RobotVisual.new()
	_bot.name = "PortraitBot"
	_pivot.add_child(_bot)
	var look: String = "salvage"
	if not Economy.robot_tiers.is_empty():
		look = str(Economy.robot_tiers[tier].get("look", "salvage"))
	_bot.build(type_id, "salvage" if locked else look)
	_bot.idle = true
	var ground: Variant = _bot.get("_ground")  # the ring's light on the world's ground: not in the studio
	if ground is Node3D:
		(ground as Node3D).visible = false
	if locked:
		_silhouette(_bot)
	else:
		var role: String = str(Economy.robots.get(type_id, {}).get("role", "clean"))
		if not _parts.is_empty():
			RobotKit.fit(_bot, _parts, role)
		if _glow != "":
			var col: Color = RobotDesign.glow_color(_glow)
			var mats: Variant = _bot.get("_glow_mats")
			if mats is Array:
				for m: Variant in mats:
					if m is StandardMaterial3D:
						(m as StandardMaterial3D).emission = col
						(m as StandardMaterial3D).albedo_color = col.darkened(0.3)
	_bot.animate(0.0, false, 0.016)  # settle the springs before the first frame
	_aabb = _measure(_bot)
	_frame()
	builds += 1
	last_build_ms = float(Time.get_ticks_usec() - t0) / 1000.0


static func _silhouette(n: Node) -> void:
	for c: Node in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_override = _sil_mat
		_silhouette(c)


## The robot's box in the pivot's space (what the camera frames): its visible meshes, not the far
## view's stand-in, the beam or the glow on the ground.
func _measure(v: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	var inv: Transform3D = _pivot.global_transform.affine_inverse()
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.visibility_range_begin > 0.0:
			continue
		if mi.material_override != null and mi.material_override != _sil_mat and (mi.material_override as BaseMaterial3D) != null \
				and (mi.material_override as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			continue  # beams and light cones
		var b: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
		if b.size.length_squared() < 1e-6:
			continue
		out = b if first else out.merge(b)
		first = false
	if first:
		return AABB(Vector3(-0.4, 0, -0.4), Vector3(0.8, 1.0, 0.8))
	return out


## Camera: the robot's box fills about three quarters of the picture, seen from a little above.
func _frame() -> void:
	if _cam == null or _vp == null:
		return
	var sz: Vector2 = _box.size if _box != null and _box.size.y > 1.0 else Vector2(_vp.size)
	var aspect: float = clampf(sz.x / maxf(sz.y, 1.0), 0.6, 4.0)
	var box: AABB = Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(YAW_DEG), 0)), Vector3.ZERO) * _aabb
	var c: Vector3 = box.get_center()
	c.y = _aabb.position.y + _aabb.size.y * 0.5
	var half_h: float = _aabb.size.y * 0.5
	var half_w: float = maxf(box.size.x, box.size.z) * 0.5
	var t: float = tan(deg_to_rad(FOV * 0.5))
	var d: float = maxf(half_h / t, half_w / (t * aspect)) * 1.12 + maxf(box.size.x, box.size.z) * 0.3
	var dir := Vector3(0.0, sin(deg_to_rad(PITCH_DEG)), cos(deg_to_rad(PITCH_DEG)))
	_cam.look_at_from_position(c + dir * d, c, Vector3.UP)
	if _blob != null:
		var r: float = maxf(box.size.x, box.size.z) * 1.25
		_blob.scale = Vector3(r, 1.0, r * 0.8)
		_blob.position = Vector3(box.get_center().x, 0.004, box.get_center().z)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_fit()
	if _bot == null:
		return
	_bot.animate(0.0, false, delta * IDLE_PACE)
