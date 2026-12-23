extends Node3D
## Dev: pictures of the midwinter hall's things (planet/planets/rime/tales/hall_props.gd) on a sheet of
## Rime's ice at night, and their triangle counts. Rendered, so under xvfb on a server:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_hall_props.tscn -- \
##       --fresh --quality=2 --out=/abs/DIR [--only=name,name] [--day]

const Props := preload("res://planet/planets/rime/tales/hall_props.gd")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const Stage := preload("res://tools/rime_tale_stage.gd")

var _set: Node3D
var _cam: Camera3D


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	var out: String = DevHooks.get_s("out", "/tmp")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	var stage: Node3D = Node3D.new()  # the chapters' own picture lighting, borrowed
	stage.set_script(Stage)
	stage.set_block_signals(true)
	stage.call("_light", not DevHooks.has("day"))
	var air: Node3D = stage.get("_air")
	stage.remove_child(air)
	add_child(air)
	# The moon stands as low over Lantern Lake (site 3) as in the chapter's own pictures.
	var globe := SphereTerrain.new(SphereGrid.for_freq(205), 4471)
	var low: Basis = SphereGrid.frame(Vector3.UP.rotated(Vector3.RIGHT, 3 * 1100.0 / globe.R)).inverse()
	var sheet := Ice.new()
	sheet.radius = 30.0
	add_child(sheet)
	sheet.call("_make_sheet")
	var snow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	snow.mesh = plane
	snow.material_override = Ice.snow().duplicate()
	(snow.material_override as StandardMaterial3D).uv1_scale = Vector3.ONE * 200.0
	snow.position.y = -0.06
	add_child(snow)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.far = 2000.0
	add_child(_cam)
	_cam.make_current()
	for s: Array in _shots():
		if not only.is_empty() and s[0] not in only:
			continue
		if _set != null:
			_set.free()
		_set = Node3D.new()
		add_child(_set)
		(s[1] as Callable).call()
		air.basis = Basis() if str(s[0]).ends_with("_bright") else low
		_cam.look_at_from_position(s[2], s[3])
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print("[hall-props] %s" % s[0])
	if DevHooks.has("count"):
		_count()
	stage.free()
	get_tree().quit()


func _put(n: Node3D, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	n.position = at
	n.rotation.y = yaw
	_set.add_child(n)
	return n


func _lumi(at: Vector3, yaw: float = PI) -> void:
	_put(PatchModel.new(), at, yaw)


func _shots() -> Array:
	return [
		["board", _board, Vector3(0, 7.4, 11.6), Vector3(0, 0, 0.6)],
		["blocks", _blocks, Vector3(0.6, 2.7, 5.4), Vector3(0.2, 0.5, 0)],
		["things", _things, Vector3(0, 2.6, 6.2), Vector3(0, 0.8, 0)],
		["hall0", _hall.bind(0), Vector3(-9.5, 6.5, 15.5), Vector3(0, 1.2, 0)],
		["hall3", _hall.bind(3), Vector3(-9.5, 5.5, 15.5), Vector3(0, 1.8, 0)],
		["hall4", _hall.bind(4), Vector3(-9.5, 5.0, 15.5), Vector3(0, 2.0, 0)],
		["hall7", _hall.bind(7), Vector3(-10.5, 5.0, 16.0), Vector3(0, 3.0, 0)],
		["hall6", _hall.bind(6), Vector3(-10.5, 5.0, 16.0), Vector3(0, 3.0, 0)],
		["hall8", _hall.bind(8), Vector3(-10.5, 4.6, 16.0), Vector3(0, 3.4, 0)],
		["hall9", _hall.bind(9), Vector3(-10.5, 3.6, 16.0), Vector3(0, 3.6, 0)],
		["hall9_front", _hall.bind(9), Vector3(1.2, 2.4, 19.5), Vector3(0, 3.9, 0)],
		["hall9_side", _hall.bind(9), Vector3(13.0, 7.5, 6.0), Vector3(0, 2.8, -0.5)],
		["hall9_bright", _hall.bind(9), Vector3(13.0, 6.5, 8.0), Vector3(0, 2.8, -0.5)],
		["hall9_door", _hall.bind(9), Vector3(0.3, 1.9, 9.8), Vector3(0, 2.6, 0)],
		["hall9_in", _hall.bind(9), Vector3(0.9, 2.3, 5.2), Vector3(-0.1, 2.5, -4.0)],
		["hall9_back", _hall.bind(9), Vector3(-1.4, 1.6, -5.2), Vector3(0.3, 3.0, 4.0)],
		["hall9_play", _hall.bind(9), Vector3(5.5, 6.5, 19.0), Vector3(0, 2.6, 2.0)],
		["hall9_wall", _hall.bind(9), Vector3(7.2, 2.0, 3.6), Vector3(3.6, 1.8, 0.6)],
		["dress2", _edge, Vector3(10.5, 3.4, 0), Vector3(18, 0.3, -1.5)],
		["dress3", _edge, Vector3(-10.5, 3.4, 0), Vector3(-18, 0.3, 1.5)],
		["dress", _edge, Vector3(0, 4.6, 7.5), Vector3(0, 0.3, 17.5)],
	]


func _board() -> void:
	_put(Props.kerb(Vector2(8.4, 7.2)))
	_put(Props.block("block"), Vector3(-3.6, 0, 1.2))
	_put(Props.block("long"), Vector3(1.2, 0, -2.4))
	_put(Props.block("key"), Vector3(3.6, 0, 2.4)).get_node("Glow").set("visible", true)
	_put(Props.mark("block", false), Vector3(-3.6, 0, -3.6))
	_put(Props.mark("key", false), Vector3(6.0, 0, -3.6))
	_put(Props.mark("long", false), Vector3(-6.0, 0, 2.4))
	_put(Props.mark("block", true), Vector3(-1.2, 0, 3.6))
	_put(Props.block("block"), Vector3(-1.2, 0, 3.6))
	_put(Props.stake(), Vector3(6.0, 0, 0))
	_put(Props.stake(), Vector3(-1.2, 0, -6.0))
	_put(Props.rough(Vector2(2.4, 2.4)), Vector3(-6.0, 0, -1.2))
	_put(Props.rough(Vector2(4.8, 2.4)), Vector3(2.4, 0, 4.8))
	_put(Props.hole(false), Vector3(3.6, 0, 0))
	_put(Props.hole(true), Vector3(-1.2, 0, 0))
	_put(Props.sign_board(), Vector3(-9.8, 0, 3.0), 0.4)
	_put(Props.bell(), Vector3(9.9, 0, 3.0), -0.4)
	_lumi(Vector3(0.6, 0, 1.4))


func _blocks() -> void:
	_put(Props.block("block"), Vector3(-2.0, 0, 0), 0.3)
	_put(Props.block("key"), Vector3(0.4, 0, 1.0), 0.25)
	_put(Props.block("long"), Vector3(2.8, 0, -0.6), 0.5)
	_put(Props.mark("block", true), Vector3(-2.2, 0, -3.0))
	_put(Props.stake(), Vector3(-0.2, 0, -2.0))
	_put(Props.hole(false), Vector3(-0.6, 0, 3.0))


func _things() -> void:
	_put(Props.table(), Vector3(0, 0, 0.6), PI * 0.5 - 0.2)
	_put(Props.bell(), Vector3(-3.4, 0, -0.6), 0.3)
	_put(Props.sign_board(), Vector3(3.4, 0, 0.4), -0.3)
	_put(Props.lamp(true), Vector3(1.8, 0, -1.4))
	_put(Props.lamp(false), Vector3(-1.4, 0, -1.6))
	_lumi(Vector3(2.4, 0, 2.6), PI * 0.8)


func _hall(stage: int) -> void:
	_put(Props.hall(stage))
	if stage == 9:
		_put(Props.table(), Vector3(0, 0, -0.6))
		_lumi(Vector3(0.4, 0, 3.6))
	else:
		_lumi(Vector3(-1.2, 0, 9.4))


func _edge() -> void:
	_put(Props.dress(19.0, 7))


func _count() -> void:
	for kind: String in ["block", "long", "key"]:
		print("[hall-props] tris block %s: %d, mark %d" % [kind, Props.triangles(Props.block(kind)), Props.triangles(Props.mark(kind, true))])
	var list: Dictionary = {"stake": Props.stake(), "rough": Props.rough(Vector2(2.4, 2.4)), "hole": Props.hole(true), "kerb": Props.kerb(Vector2(8.4, 7.2)), "bell": Props.bell(),
		"sign": Props.sign_board(), "lamp": Props.lamp(true), "table": Props.table(), "dress": Props.dress(20.0, 3)}
	for k: String in list:
		print("[hall-props] tris %s: %d" % [k, Props.triangles(list[k])])
	# Nothing of the crew's gear may reach further in than 2.5 m from the edge.
	for r: float in [14.0, 20.0, 26.0]:
		for sd: int in 6:
			var near: float = INF
			for c: Node in Props.dress(r, sd).get_children():
				var mi := c as MeshInstance3D
				if mi == null:
					continue
				for s: int in mi.mesh.get_surface_count():
					for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						var q: Vector3 = mi.transform * v
						near = minf(near, Vector2(q.x, q.z).length())
			print("[hall-props] dress %.0f seed %d: nearest %.2f %s" % [r, sd, near, "ok" if near >= r - 2.5 else "TOO NEAR"])
	for s: int in 10:
		var h: Node3D = Props.hall(s)
		print("[hall-props] tris hall %d: %d, solid boxes %d" % [s, Props.triangles(h), (h.get_meta("solid") as Array).size()])
		h.free()
