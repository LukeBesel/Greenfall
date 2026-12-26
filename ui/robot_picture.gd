class_name RobotPicture
extends SubViewport
## The shop picture of a robot whose kind wears something from the Locker. The stock robots have
## finished pictures in ui/pictures (tools/item_pictures.gd, which stages them the same way). A
## dressed one is drawn once, the first time a screen asks for it, and again only after its clothes
## change. Only the finished picture stays: a viewport holds about 16 MB in buffers for
## as long as it lives, drawn or not.

const SIZE := Vector2i(512, 384)
const MARGIN: int = 10  # px left free round the model

static var _made: Dictionary = {}  # "type/look" -> ImageTexture, see-through until it is drawn
static var _worn: Dictionary = {}  # "type/look" -> the clothes() it shows, or is about to


var _pending_key: String = ""
var _pending_look: String = ""


## What a kind wears, as one line; "" = nothing, so the finished picture is right.
static func clothes(type_id: String, look: String) -> String:
	var design := RobotDesign.of(type_id)
	if look == "salvage":  # garbage takes no paint, only parts
		return "" if design.get("parts", {}) == {} else JSON.stringify(design["parts"])
	var on: Array = [RobotDesign.theme_for(type_id), str(design.get("glow", "")), RobotDesign.livery_for(type_id), design.get("parts", {})]
	return "" if on == ["", "", "", {}] else JSON.stringify(on)


static func texture(type_id: String, look: String) -> Texture2D:
	var key := type_id + "/" + look
	if not _made.has(key):
		_made[key] = ImageTexture.create_from_image(Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8))
	var wears := clothes(type_id, look)
	if _worn.get(key, "") != wears:
		_worn[key] = wears
		_draw_robot.call_deferred(type_id, look, wears)
	return _made[key]


static func _draw_robot(type_id: String, look: String, wears: String) -> void:
	var vp := RobotPicture.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = SIZE * 2  # then cut to the robot
	vp.msaa_3d = Viewport.MSAA_4X
	vp.process_mode = Node.PROCESS_MODE_ALWAYS  # the menus that show it pause the game
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(vp)
	var model := Node3D.new()
	vp.add_child(model)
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
	stage(vp, model)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp._finish_picture(type_id + "/" + look, wears)


## A static waiter can outlive the viewport at shutdown.
func _finish_picture(key: String, wears: String) -> void:
	_pending_key = key
	_pending_look = wears
	for i: int in 3:
		await StoryScene.frame(self)
		if is_queued_for_deletion():
			return
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _worn.get(key) == wears:  # not dressed again meanwhile
		var img := get_texture().get_image()
		(_made[key] as ImageTexture).update(fit(img))
	_pending_key = ""
	queue_free()


func _exit_tree() -> void:
	if _pending_key != "" and _worn.get(_pending_key) == _pending_look:
		_worn.erase(_pending_key)  # the next request should try again


## The model as large as the picture allows, in its middle.
static func fit(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	var used: Rect2i = img.get_used_rect()
	var out := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	if not used.has_area():
		return out
	var cut: Image = img.get_region(used)
	var room: Vector2i = SIZE - Vector2i(MARGIN, MARGIN) * 2
	var f: float = minf(float(room.x) / used.size.x, float(room.y) / used.size.y)
	var to := Vector2i((Vector2(used.size) * f).round())
	cut.resize(to.x, to.y, Image.INTERPOLATE_LANCZOS)
	out.blit_rect(cut, Rect2i(Vector2i.ZERO, to), (SIZE - to) / 2)
	return out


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
