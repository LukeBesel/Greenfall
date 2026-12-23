extends Node3D
## Every robot kind at each upgrade level, one picture per kind: Mk I, II, III, IV from left to right.
##   xvfb-run -a -s "-screen 0 1600x640x24" godot --path . --rendering-driver opengl3 --resolution 1600x640 \
##     res://tools/robot_tier_board.tscn -- --fresh --quality=2 --out=/abs/dir [--types=scoopie,drip] [--theme=bolt] [--far] [--middle] [--shop] [--close=salvage]
## Writes DIR/<type>.png. --theme paints them in one of the Locker's designs. --far shows the one
## mesh a robot is drawn with in the distance. --shop shows the shop's own pictures instead.
## --close=LEVEL shows that one level large, from four sides. --middle shows the lighter jointed bodies used a few metres away.

const GAP: float = 1.75

var _types: PackedStringArray = []
var _row: Node3D
var _cam: Camera3D
var _i: int = -1
var _wait: int = 0


func _ready() -> void:
	_types = DevHooks.get_s("types", ",".join(PackedStringArray(Economy.robot_order))).split(",", false)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.3, 0.31, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.84, 0.9)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -150, 0)
	sun.light_energy = 0.8
	sun.light_color = Color(1.0, 0.93, 0.83)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.2, 0.19)
	gm.roughness = 0.95
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	_cam = Camera3D.new()
	_cam.fov = 24.0
	add_child(_cam)
	_cam.current = true
	_cam.look_at_from_position(Vector3(0, 2.5, -8.6), Vector3(0, 0.62, 0))
	if DevHooks.has("close"):
		_cam.fov = 17.0


func _process(delta: float) -> void:
	if _row != null:
		for h: Node in _row.find_children("*", "RobotVisual", true, false):
			(h as RobotVisual).animate(0.0, false, delta)
	_wait -= 1
	if _wait > 0:
		return
	if _i >= 0:
		get_viewport().get_texture().get_image().save_png(DevHooks.get_s("out", "screenshots").path_join(_types[_i] + ".png"))
		_row.queue_free()
		_row = null
	_i += 1
	if _i >= _types.size():
		get_tree().quit()
		return
	_row = Node3D.new()
	add_child(_row)
	var close := DevHooks.get_s("close", "")
	for n: int in Economy.robot_tiers.size():
		var look := close if close != "" else str(Economy.robot_tiers[n]["look"])
		var h := Node3D.new()
		h.position = Vector3((1.5 - n) * GAP, 0.05 if look == "hover" else 0.0, 0)
		h.rotation_degrees.y = -28.0 + (n * 90.0 if close != "" else 0.0)
		_row.add_child(h)
		var v := RobotVisual.new()
		h.add_child(v)
		v.build(_types[_i], look)
		if DevHooks.has("theme"):
			_wear(v, look)
		if DevHooks.has("middle"):
			RobotVisual.load_mids()
			v._lod_t = INF
			v.show_middle(true)
		if DevHooks.has("shop"):
			_shop(n)
		if DevHooks.has("far"):
			v._lod_t = INF
			for m: Node in v.find_children("*", "GeometryInstance3D", true, false):
				(m as GeometryInstance3D).visible = m == v._far
			v._far.visibility_range_begin = 0.0
	_wait = 12


## The Locker's designs are earned; the picture shows one without touching a save.
func _wear(v: RobotVisual, look: String) -> void:
	var id := DevHooks.get_s("theme", "bolt")
	GameState.flags["locker_owned"] = true
	GameState.flags["skins_unlocked"] = [id]
	GameState.flags["robot_designs"] = {v.type_id: {"theme": id}}
	v.build(v.type_id, look)


func _shop(tier: int) -> void:
	var layer := CanvasLayer.new()
	_row.add_child(layer)
	var pic := TextureRect.new()
	pic.texture = ItemPicture.texture(ItemPicture.robot(_types[_i], tier))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.position = Vector2(tier * 400, 60)
	pic.size = Vector2(400, 300)
	layer.add_child(pic)
