extends Node3D
## Dev: pictures of the things in "The last tracks" (planet/planets/rime/tales/tracks_props.gd) on a field
## of packed snow, at night and by day, and their triangle counts. Rendered, so under xvfb on a server:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_tracks_props.tscn -- \
##       --fresh --quality=2 --out=/abs/DIR [--only=name,name] [--count]

const Props := preload("res://planet/planets/rime/tales/tracks_props.gd")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const Stage := preload("res://tools/rime_tale_stage.gd")
const R: float = 20.0

var _set: Node3D
var _cam: Camera3D


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	var out: String = DevHooks.get_s("out", "/tmp")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	if DevHooks.has("count"):
		_count()
	var stage: Node3D = Node3D.new()  # the chapters' own picture lighting, borrowed
	stage.set_script(Stage)
	stage.set_block_signals(true)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.02
	disc.radial_segments = 72
	disc.rings = 0
	var field := MeshInstance3D.new()
	field.mesh = disc
	field.scale = Vector3(R * 2.0, 1, R * 2.0)
	field.position.y = -0.01
	field.material_override = Props.snow()
	add_child(field)
	var land := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	land.mesh = plane
	land.material_override = Ice.snow().duplicate()
	(land.material_override as StandardMaterial3D).uv1_scale = Vector3.ONE * 200.0
	land.position.y = -0.1
	add_child(land)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.far = 2000.0
	add_child(_cam)
	_cam.make_current()
	var globe := SphereTerrain.new(SphereGrid.for_freq(205), 4471)
	var low: Basis = SphereGrid.frame(Vector3.UP.rotated(Vector3.RIGHT, 3 * 1100.0 / globe.R)).inverse()
	var air: Node3D = null
	var is_day: int = -1
	for s: Array in _shots():
		var nm: String = s[0]
		if not only.is_empty() and nm not in only:
			continue
		var day: int = int(nm.ends_with("_day"))
		if day != is_day:
			is_day = day
			if air != null:
				air.free()
				stage.set("_air", null)
			stage.call("_light", day == 0)
			air = stage.get("_air")
			stage.remove_child(air)
			add_child(air)
			air.basis = Basis() if day == 1 else low
		if _set != null:
			_set.free()
		_set = Node3D.new()
		add_child(_set)
		(s[1] as Callable).call()
		_cam.look_at_from_position(s[2], s[3])
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nm])
		print("[tracks-props] %s" % nm)
	stage.free()
	get_tree().quit()


func _put(n: Node3D, at: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	n.position = at
	n.rotation.y = yaw
	_set.add_child(n)
	return n


## A walk from a to b with a gentle bow, for prints().
static func walk(a: Vector2, b: Vector2, sole: String, depth: float, step: float, size: float = 1.0, bow: float = 0.0) -> Array:
	var out: Array = []
	var m: int = maxi(2, roundi(a.distance_to(b) / step))
	var side: Vector2 = (b - a).normalized().orthogonal()
	var at := func(t: float) -> Vector2: return a.lerp(b, t) + side * bow * sin(t * PI)
	for i: int in m + 1:
		var t: float = float(i) / m
		var d: Vector2 = ((at.call(t + 0.02) as Vector2) - (at.call(t - 0.02) as Vector2)).normalized()
		var left: bool = i % 2 == 0
		var p: Vector2 = (at.call(t) as Vector2) + Vector2(d.y, -d.x) * (0.2 if left else -0.2) * (0.6 if sole == "paw" else 1.0)
		out.append([Vector3(p.x, p.y, atan2(d.x, d.y) + (0.1 if left else -0.1)), left, sole, depth, size])
	return out


func _shots() -> Array:
	var eye := Vector3(0, 5.6, 9.6)
	var see := Vector3(0, 0, -0.4)
	return [
		["field", _field, eye, see],
		["close", _close, Vector3(0, 1.9, 2.6), Vector3(0, 0, 0)],
		["glow", _glow, eye, see],
		["powder", _powder, eye, see],
		["puff", _puff, eye, see],
		["cross", _cross, Vector3(0, 5.0, 6.6), Vector3(0, 0, 0)],
		["shelter", _shelter.bind(true), Vector3(3.6, 3.2, 8.2), Vector3(0, 0.9, 0.4)],
		["shelter_shut", _shelter.bind(false), Vector3(-2.6, 2.6, 7.4), Vector3(0, 0.9, 0.4)],
		["shelter_in", _shelter.bind(true), Vector3(0.7, 1.35, 1.35), Vector3(-0.1, 0.45, -1.3)],
		["hut", _hut, Vector3(-1.5, 3.6, 8.4), Vector3(0.6, 1.0, 0)],
		["rack", _rack, Vector3(0, 2.4, 3.6), Vector3(0, 0.85, 0)],
		["finds", _finds, Vector3(0, 2.7, 3.6), Vector3(0, 0.1, 0)],
		["case", _case, Vector3(0.25, 0.95, 1.05), Vector3(0, 0.08, 0)],
		["edge", _edge, Vector3(0, 4.6, 7.5), Vector3(0, 0.3, 17.5)],
		["field_day", _field, eye, see],
		["close_day", _close, Vector3(0, 1.9, 2.6), Vector3(0, 0, 0)],
		["powder_day", _powder, eye, see],
		["puff_day", _puff, eye, see],
		["cross_day", _cross, Vector3(0, 5.0, 6.6), Vector3(0, 0, 0)],
		["shelter_day", _shelter.bind(true), Vector3(3.6, 3.2, 8.2), Vector3(0, 0.9, 0.4)],
		["boots", _boots, Vector3(0, 1.3, 2.7), Vector3(0, 0.25, 0)],
		["rack_day", _rack, Vector3(0, 2.4, 3.6), Vector3(0, 0.85, 0)],
		["edge_day", _edge, Vector3(0, 4.6, 7.5), Vector3(0, 0.3, 17.5)],
		["finds_day", _finds, Vector3(0, 2.7, 3.6), Vector3(0, 0.1, 0)],
	]


func _field() -> void:
	_put(Props.prints(walk(Vector2(-5.2, 5.0), Vector2(-4.2, -9.0), "bars", 0.9, 0.95)))
	_put(Props.prints(walk(Vector2(-2.3, 5.0), Vector2(-1.2, -9.0), "nails", 0.5, 0.9)))
	_put(Props.prints(walk(Vector2(0.7, 5.0), Vector2(6.5, -9.0), "crescent", 0.15, 0.85)))
	_put(Props.prints(walk(Vector2(3.6, 5.0), Vector2(1.2, -9.0), "paw", 0.2, 0.62)))
	var way := PackedVector2Array([Vector2(6.4, 6), Vector2(5.6, 0), Vector2(8.5, -9)])
	_put(Props.runners(way))
	_put(Props.stick_holes(PackedVector2Array([Vector2(-3.4, 3.6), Vector2(-3.2, 1.6), Vector2(-3.0, -0.4), Vector2(-2.8, -2.4)])))
	_put(PatchModel.new(), Vector3(-0.9, 0, 3.4), 0.0)
	_put(Props.dress(R, 7))


func _close() -> void:
	var line: Array = []
	for k: int in 4:
		line.append([Vector3(-1.35 + k * 0.62, 0.35, PI), true, Props.SOLES[k], [0.9, 0.5, 0.15, 0.2][k], 1.0])
		line.append([Vector3(-1.05 + k * 0.62, -0.45, PI), false, Props.SOLES[k] + ("_drag" if k < 3 else ""), [0.9, 0.5, 0.15, 0.2][k], 1.0])
	line.append([Vector3(1.35, 0.3, PI + 0.3), false, "nails", 0.5, 1.0])
	line.append([Vector3(1.45, 0.15, PI - 0.9), false, "crescent", 0.15, 1.0])
	var n: Node3D = _put(Props.prints(line))
	Props.set_over(n, 9, 1.0)
	_put(Props.runners(PackedVector2Array([Vector2(2.4, 1.5), Vector2(1.9, -2.5)])))
	_put(Props.stick_holes(PackedVector2Array([Vector2(1.25, -0.6), Vector2(-1.75, -0.2)])))


func _glow() -> void:
	_field()
	var n: Node3D = _set.get_child(2)
	Props.set_glow(n, 5, 9, 1.0)
	Props.set_glow(_set.get_child(0), 5, 9, 0.4)


func _powder() -> void:
	_field()
	var img := Image.create(256, 256, false, Image.FORMAT_L8)
	for y: int in 256:
		for x: int in 256:
			var p := Vector2(x - 128, y - 128) * (R / 128.0)
			var way: float = minf(p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(-5.0, 6), Vector2(0.5, -1.5))), p.distance_to(Vector2(3.4, -2.6)))
			img.set_pixel(x, y, Color.WHITE * smoothstep(1.3, 2.3, way))
	var n: Node3D = _put(Props.powder(R))
	Props.set_powder(n, ImageTexture.create_from_image(img))
	var puff: Node3D = _put(Props.puff(), Vector3(-0.9, 0.1, 2.2))
	puff.set("preprocess", 0.0)


func _shelter(open: bool) -> void:
	_put(Props.shelter(open))
	_put(Props.fiddle_case(true), Vector3(0.05, 0.0, -0.35), 0.25)
	_put(PatchModel.new(), Vector3(-1.7, 0, 5.0), -0.3)
	_put(Props.prints(walk(Vector2(1.8, 7.0), Vector2(0.2, 3.7), "crescent", 0.2, 0.75)))


func _hut() -> void:
	_put(Props.hut())
	var rack: Node3D = _put(Props.boot_rack(), Vector3(3.6, 0, 0.2), -0.15)
	_fill(rack)
	_put(Props.flag_pole(true), Vector3(-2.7, 0, 1.0))
	_put(Props.flag_pole(false), Vector3(-3.7, 0, 0.6))
	_put(PatchModel.new(), Vector3(1.0, 0, 2.6), 0.3)


func _fill(rack: Node3D) -> void:
	for k: int in 3:
		var pair: Node3D = Props.boots(Props.SOLES[k], false)
		pair.transform = Props.rack_slots()[k]
		rack.add_child(pair)
		Props.set_tag(rack, k, ["Aino", "Pekka", "Ilse"][k])


func _rack() -> void:
	_fill(_put(Props.boot_rack()))


func _finds() -> void:
	var k: int = 0
	for kind: String in ["mitten", "lid", "mug", "scarf", "fort", "sled"]:
		_put(Props.finds(kind), [Vector3(-1.5, 0, 0.9), Vector3(-0.5, 0, 1.1), Vector3(0.35, 0, 1.0), Vector3(1.6, 0, 0.7), Vector3(-1.4, 0, -1.2), Vector3(1.3, 0, -1.0)][k], 0.2)
		k += 1
	_put(Props.boots("paw"), Vector3(0.1, 0, -0.2))


func _case() -> void:
	_put(Props.fiddle_case(true))


func _edge() -> void:
	_put(Props.dress(R, 7))


func _count() -> void:
	for sole: String in Props.SOLES + (["crescent_drag"] as Array[String]):
		print("[tracks-props] tris print %s: %d" % [sole, Props.triangles(Props.prints([[Vector3.ZERO, false, sole, 0.5, 1.0]]))])
	var list: Dictionary = {"runners 10 m": Props.runners(PackedVector2Array([Vector2.ZERO, Vector2(10, 0)])), "stick hole": Props.stick_holes(PackedVector2Array([Vector2.ZERO])), "powder": Props.powder(R),
		"rack": Props.boot_rack(), "flag": Props.flag_pole(true), "hut": Props.hut(), "shelter": Props.shelter(false), "case": Props.fiddle_case(true), "dress": Props.dress(R, 3)}
	for kind: String in Props.SOLES:
		list["boots " + kind] = Props.boots(kind)
	for kind: String in ["mitten", "lid", "fort", "scarf", "mug", "sled"]:
		list["find " + kind] = Props.finds(kind)
	for k: String in list:
		print("[tracks-props] tris %s: %d" % [k, Props.triangles(list[k])])
	for r: float in [18.0, 22.0, 26.0]:
		for sd: int in 6:
			var near: float = INF
			for c: Node in Props.dress(r, sd).get_children():
				var mi := c as MeshInstance3D
				for v: Vector3 in mi.mesh.get_faces():
					var q: Vector3 = mi.transform * v
					near = minf(near, Vector2(q.x, q.z).length())
			if near < r - 2.5:
				print("[tracks-props] dress %.0f seed %d TOO NEAR: %.2f" % [r, sd, near])


func _boots() -> void:
	for k: int in 3:
		_put(Props.boots(Props.SOLES[k]), Vector3(k - 1.0, 0, 0))
	_put(Props.hut(), Vector3(-1.0, 0, -2.2))


func _puff() -> void:
	_field()
	_put(Props.powder(R))
	_put(Props.puff(), Vector3(1.6, 0.25, 1.6))


## Three lines crossing, the slim one lifted over the others where they meet; toes dragged on one.
func _cross() -> void:
	var under: Array = walk(Vector2(-3.4, 2.6), Vector2(3.4, -2.6), "bars", 0.8, 0.9)
	var over: Array = walk(Vector2(3.2, 2.8), Vector2(-3.2, -2.6), "crescent", 0.2, 0.8)
	_put(Props.prints(under))
	var top: Node3D = _put(Props.prints(over))
	for i: int in over.size():
		for u: Array in under:
			if (over[i][0] as Vector3 * Vector3(1, 1, 0)).distance_to(u[0] as Vector3 * Vector3(1, 1, 0)) < 0.7:
				Props.set_over(top, i, 1.0)
	_put(Props.prints(walk(Vector2(-3.6, -1.4), Vector2(3.8, 1.6), "nails_drag", 0.5, 0.95)))
