class_name RobotPicture
extends SubViewport
## The shop picture of a robot whose kind wears something from the Locker. The stock robots have
## finished pictures in ui/pictures (tools/item_pictures.gd, which stages them the same way). A
## dressed one is drawn once, the first time a screen asks for it, and again only after its clothes
## change. The model is thrown away as soon as it is drawn, so an open menu costs nothing.

const SIZE := Vector2i(512, 384)

static var _made: Dictionary = {}  # "type/look" -> RobotPicture

var _wears: String = ""


## What a kind wears, as one line; "" = nothing, so the finished picture is right.
static func clothes(type_id: String, look: String) -> String:
	var design := RobotDesign.of(type_id)
	if look == "salvage":  # garbage takes no paint, only parts
		return "" if design.get("parts", {}) == {} else JSON.stringify(design["parts"])
	var on: Array = [RobotDesign.theme_for(type_id), str(design.get("glow", "")), RobotDesign.livery_for(type_id), design.get("parts", {})]
	return "" if on == ["", "", "", {}] else JSON.stringify(on)


static func texture(type_id: String, look: String) -> Texture2D:
	var key := type_id + "/" + look
	var pic: RobotPicture = _made.get(key)
	if not is_instance_valid(pic):
		pic = RobotPicture.new()
		pic.own_world_3d = true
		pic.transparent_bg = true
		pic.size = SIZE
		pic.msaa_3d = Viewport.MSAA_4X
		pic.render_target_update_mode = SubViewport.UPDATE_DISABLED
		pic.process_mode = Node.PROCESS_MODE_ALWAYS  # the menus that show it pause the game
		_made[key] = pic
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(pic)
	var wears := clothes(type_id, look)
	if pic._wears != wears:
		pic._wears = wears
		pic._draw_robot.call_deferred(type_id, look)
	return pic.get_texture()


func _draw_robot(type_id: String, look: String) -> void:
	var wears := _wears
	_clear()
	var model := Node3D.new()
	add_child(model)
	var v := RobotVisual.new()
	v._lod_t = INF
	model.add_child(v)
	v.build(type_id, look)
	RobotKit.fit(v, RobotDesign.parts(type_id), str(Economy.robots.get(type_id, {}).get("role", "clean")))
	RobotDesign.apply_glow(v, str(RobotDesign.of(type_id).get("glow", "")))
	var livery: String = RobotDesign.livery_for(type_id, look)
	if livery != "":
		var worn := Liveries.build(livery)
		if worn:
			model.add_child(worn)
	stage(self, model)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if wears == _wears:  # not dressed again meanwhile
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		_clear()


func _clear() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()


## Light, camera and framing of every robot picture. The model must already be in the viewport.
static func stage(vp: SubViewport, model: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8fa0b8")  # the sky's cool fill (docs/ART_DIRECTION.md 5)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#fff0d8")  # the day's warm key, on the face (crew faces point to -Z)
	key.light_energy = 1.35
	key.rotation_degrees = Vector3(-35, 165, 0)
	key.shadow_enabled = true
	vp.add_child(key)
	var box := bounds(model)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	var c := box.get_center()
	var dist := maxf(box.size.length() * 0.5, 0.2) / tan(deg_to_rad(cam.fov * 0.5)) * 0.97
	cam.look_at_from_position(c + Vector3(0.44, 0.32, -1.0).normalized() * dist, c, Vector3.UP)
	cam.current = true


## The model's box in its viewport's world (every visible mesh under it).
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for n: Node in [root] + root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if vi == null or not vi.is_visible_in_tree() or vi is Light3D:
			continue
		var b: AABB = vi.global_transform * vi.get_aabb()
		if b.size.length() < 0.001 or b.size.length() > 60.0:
			continue
		if b.size.y < 0.04 and maxf(b.size.x, b.size.z) > 0.8:
			vi.visible = false  # a flat shadow / glow plate on the ground: black on a clear picture
			continue
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
