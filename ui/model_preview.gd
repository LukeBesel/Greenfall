class_name ModelPreview
extends SubViewportContainer
## [ui7] A small turntable for the Locker's detail panel: its own 3D world, a soft key + rim light,
## a dark floor disc with a thin cyan ring, and the model slowly turning. set_model(node) swaps it.

var _vp: SubViewport
var _projection: Node3D
var _pivot: Node3D
var _cam: Camera3D
var _t: float = 0.0
var _ring: MeshInstance3D
var _key: DirectionalLight3D
var spin: float = 0.5


## The quiet line under a picture you can turn, in the words of the device in use.
static func turn_hint() -> Label:
	var l := Inst.text("", 13, UITheme.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Settings.bind_text(l, func() -> String:
		if not Settings.last_input_pad:
			return TranslationServer.translate("Drag to turn  ·  Wheel to zoom")
		if not Settings.swap_sticks and not Settings.is_rebound("photo_closer") and not Settings.is_rebound("photo_farther"):
			return TranslationServer.translate("Right stick to turn  ·  Triggers to zoom")
		var how: String = TranslationServer.translate("Left stick to turn  ·  %s and %s to zoom") if Settings.swap_sticks else TranslationServer.translate("Right stick to turn  ·  %s and %s to zoom")
		return how % [Settings.glyph("photo_farther"), Settings.glyph("photo_closer")])
	return l


func _init(px: Vector2i = Vector2i(320, 190)) -> void:
	custom_minimum_size = Vector2(px)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.size = px
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.045, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 35, 0)
	key.light_energy = 1.25
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color(0.6, 0.8, 1.0)
	_vp.add_child(rim)
	_key = key
	var ring := MeshInstance3D.new()
	_ring = ring
	ring.mesh = ProcMesh.torus(1.04, 1.06, 64, 3)
	ring.material_override = Mats.lamp(Color(0.35, 0.85, 1.0), 1.2)
	_vp.add_child(ring)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_vp.add_child(_cam)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	frame(3.0, 0.6)


## Camera distance and the height it looks at (models differ in size).
func frame(dist: float, look_y: float) -> void:
	_cam.position = Vector3(0, look_y + dist * 0.28, dist)
	_cam.look_at_from_position(_cam.position, Vector3(0, look_y, 0), Vector3.UP)


func set_model(n: Node3D) -> void:
	for c: Node in _pivot.get_children():
		_pivot.remove_child(c)
		c.queue_free()
	if n:
		_pivot.add_child(n)


func _process(delta: float) -> void:
	_t += delta
	_pivot.rotation.y = _t * spin
	if _projection and not Settings.reduced_motion:
		_projection.rotate_y(minf(delta,0.05)*0.46)

## Smaller turntable for a seated animal. Keep the paws grounded and
## leave the existing flying model previews untouched.
func pet_stage() -> void:
	_vp.transparent_bg = true
	_key.light_energy = 0.58
	_ring.hide()
	_key.light_color = Color("ffe9ca")
	_projection = Node3D.new()
	_vp.add_child(_projection)
	_build_projection()
	# Soft contact under the body as well as the key light's cast shadow.
	var shade := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.83,0.96)
	shade.mesh = plane
	shade.position.y = 0.001
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var falloff := GradientTexture2D.new()
	falloff.gradient = Gradient.new()
	falloff.gradient.colors = PackedColorArray([Color(0.01,0.08,0.1,0.82),Color(0,0,0,0)])
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(0.5,0.5)
	falloff.fill_to = Vector2(1,0.5)
	var contact := StandardMaterial3D.new()
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.albedo_texture = falloff
	shade.material_override = contact
	_vp.add_child(shade)
	var edge := OmniLight3D.new()
	edge.position = Vector3(0.6, 0.85, -0.6)
	edge.light_color = Color("54e6ff")
	edge.light_energy = 0.48
	edge.omni_range = 1.25
	_vp.add_child(edge)


func _build_projection() -> void:
	# One thin, broken ring of light on the floor. A single draw, no plinth.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color("73edff"))
	for i in 192:
		if i%64 >= 54:
			continue
		var from := Vector3(cos(i*TAU/192),0,sin(i*TAU/192))
		var to := Vector3(cos((i+1)*TAU/192),0,sin((i+1)*TAU/192))
		for p: Vector3 in [from*0.49,to*0.49,to*0.496,from*0.49,to*0.496,from*0.496]:
			st.add_vertex(p)
	var arc := MeshInstance3D.new()
	arc.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.4
	arc.material_override = mat
	_projection.add_child(arc)
