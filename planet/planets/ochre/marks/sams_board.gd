extends CleanMark
## 1%, the depot: the dust slides off a big board and Sam's list for the next morning can be read again, the
## morning that never came. Each later mark up to 45% is one of its jobs, and gets its tick here (tend()).

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const W: float = 4.6
const H: float = 3.85
const FOOT: float = 0.62       # the board's lower edge above the ground
const ROW: float = 0.262
const TOP: float = H * 0.5 - 0.47
const SPOT := Vector2(20.0, 15.0)

var _board: Node3D
var _ticks: Array[MeshInstance3D] = []


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "board", P.facing(self, SPOT.x, SPOT.y), Vector2(3.2, 4.5))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_board = put(model(), xf) as Node3D
	solid(xf, Vector3(W, H + FOOT, 0.35))
	_ticks = add_ticks(_board)
	_show_ticks()
	if P.fresh(self):
		_before()


func _before() -> void:
	(_board.get_node("Face/Dust") as Node3D).visible = true
	_ticks[0].visible = false


func play() -> void:
	P.arrive(self, _board.global_transform, Vector2(2.4, 0.8))
	_before()
	var dust: MeshInstance3D = _board.get_node("Face/Dust")
	await get_tree().create_timer(0.8).timeout
	P.sound("oc_board_dust", "whoosh", _board.global_position, 0.6, -10.0)
	P.dust(_board.to_global(Vector3(-1.2, 0.5, 0.6)))
	P.dust(_board.to_global(Vector3(1.2, 0.5, 0.6)))
	var t: Tween = _board.create_tween()
	t.tween_method(func(k: float) -> void: (dust.material_override as ShaderMaterial).set_shader_parameter("wipe", k), 0.0, 1.0, 2.6)
	t.tween_callback(dust.hide)
	t.tween_interval(0.7)
	t.tween_callback(_tick.bind(0))
	await t.finished


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if _board == null or (_board.get_node("Face/Dust") as Node3D).visible:
		return
	for i: int in range(1, _ticks.size()):
		if not _ticks[i].visible and done(i):
			_tick(i)
			return


static func done(i: int) -> bool:
	return P.share() >= float((P.rows()[i] as Dictionary)["pct"]) - Homeward.SHARE_EPS


func _show_ticks() -> void:
	var all_done: bool = true
	for i: int in _ticks.size():
		_ticks[i].visible = i == 0 or done(i)
		all_done = all_done and _ticks[i].visible
	(_board.get_node("Face/Last") as Node3D).visible = all_done


## One chalk tick, drawn from its corner outwards.
func _tick(i: int) -> void:
	var m: MeshInstance3D = _ticks[i]
	m.visible = true
	m.scale = Vector3.ONE * 0.05
	m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	P.sound("oc_chalk", "tick", m.global_position, 0.8, -8.0)
	if i == _ticks.size() - 1:
		_show_ticks()


static func add_ticks(board: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var face: Node3D = board.get_node("Face")
	for i: int in P.rows().size():
		var n: MeshInstance3D = P.strokes_node([[Vector2(-0.1, 0.05), Vector2(-0.01, -0.08)], [Vector2(-0.03, -0.08), Vector2(0.2, 0.2)]],
			0.05, P.CHALK_YELLOW, P.at(Vector3(-W * 0.5 + 0.42, TOP - 0.36 - i * ROW, 0.03)))
		face.add_child(_lit(n))
		out.append(n)
	return out


static func _lit(n: MeshInstance3D) -> MeshInstance3D:
	var m: StandardMaterial3D = n.material_override
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = m.albedo_color.darkened(0.05)
	return n


static func model() -> Node3D:
	var root := Node3D.new()
	var cy: float = FOOT + H * 0.5
	root.add_child(P.kit(11, func(b: KitMesh.Builder) -> void:
		for sx: float in [-1.0, 1.0]:
			b.box(P.TIMBER, Vector3(0.2, H + FOOT + 1.0, 0.2), P.at(Vector3(sx * (W * 0.5 + 0.12), (H + FOOT) * 0.5 - 0.2, 0)), 0.02)
			b.rod("dark_steel", Vector3(sx * (W * 0.5 + 0.12), 1.7, -0.1), Vector3(sx * (W * 0.5 + 0.12), -0.2, -1.1), 0.05, 6)
			for y: float in [FOOT + 0.35, FOOT + H - 0.35]:
				b.add("dark_steel", KitMesh.bolt(0.05, 0.05), P.at(Vector3(sx * (W * 0.5 + 0.12), y, 0.1), Vector3(90, 0, 0)))
		b.box("paint:#26302d", Vector3(W, H, 0.08), P.at(Vector3(0, cy, 0)), 0.01)
		for sy: float in [-1.0, 1.0]:
			b.box(P.TIMBER, Vector3(W + 0.1, 0.14, 0.18), P.at(Vector3(0, cy + sy * (H * 0.5), 0.02)), 0.02)
		# The ledge with what is left of the chalk, and the rag.
		b.box(P.TIMBER, Vector3(W * 0.7, 0.05, 0.22), P.at(Vector3(0, FOOT - 0.02, 0.18)), 0.01)
		for k: int in 4:
			b.cyl("paint:#efe8d6" if k != 2 else "paint:#f0b63a", 0.022, 0.1 + 0.05 * (k % 3), P.at(Vector3(-0.9 + k * 0.22, FOOT + 0.03, 0.2), Vector3(90, 40 * k, 0)), 0.004, 6)
		b.box("paint:#8a3b2c", Vector3(0.34, 0.05, 0.16), P.at(Vector3(0.7, FOOT + 0.03, 0.2), Vector3(0, 12, 0)), 0.02)
		b.box("paint:#8a3b2c", Vector3(0.2, 0.3, 0.03), P.at(Vector3(0.78, FOOT - 0.11, 0.3), Vector3(0, 8, 6)), 0.01)
		# A strip of tin against the rain that came once.
		for k: int in 6:
			b.box("paint:#9a8f7c" if k % 2 == 0 else "paint:#8b7a66", Vector3(0.86, 0.035, 0.95), P.at(Vector3((k - 2.5) * 0.84, FOOT + H + 0.32, 0.16), Vector3(16, 0, 0)), 0.01)
		b.box("dark_steel", Vector3(0.5, 0.1, 0.16), P.at(Vector3(0, FOOT + H + 0.12, 0.42)), 0.02)))
	root.add_child(P.node(BoxMesh.new(), P.lamp(KitMat.GLOW["warm"], 1.6), Transform3D(Basis.from_scale(Vector3(0.42, 0.03, 0.1)), Vector3(0, FOOT + H + 0.06, 0.42)), false))
	var face := Node3D.new()
	face.name = "Face"
	face.position = Vector3(0, cy, 0.045)
	root.add_child(face)
	# The slate itself: flat black, no shine, or the low suns turn it the colour of the sand.
	var slate_mat: StandardMaterial3D = P.plain(Color("0b1210"), 1.0)
	slate_mat.metallic_specular = 0.0
	slate_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var slate := QuadMesh.new()
	slate.size = Vector2(W, H - 0.1)
	face.add_child(P.node(slate, slate_mat, P.at(Vector3(0, 0, 0.004)), false))
	P.letters(face, TranslationServer.translate("B SHIFT, TOMORROW"), P.at(Vector3(0, H * 0.5 - 0.31, 0)), 0.36, P.CHALK, W - 0.7, true, P.hand())
	var lines: Array = [[Vector2(-W * 0.42, H * 0.5 - 0.53), Vector2(W * 0.4, H * 0.5 - 0.51)]]
	for i: int in P.rows().size():
		var y: float = TOP - 0.36 - i * ROW
		var x: float = -W * 0.5 + 0.42
		for c: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
			lines.append([Vector2(x + c[0] * 0.075, y + c[1] * 0.075), Vector2(x + c[2] * 0.075, y + c[3] * 0.075)])
		P.letters(face, TranslationServer.translate(str((P.rows()[i] as Dictionary)["title"])), P.at(Vector3(x + 0.3, y, 0), Vector3(0, 0, [0.5, -0.4, 0.2, 0.7][i % 4])),
			0.27, P.CHALK, W - 1.1, false, P.hand())
	face.add_child(_lit(P.strokes_node(lines, 0.022, P.CHALK, P.at(Vector3(0, 0, 0.02)))))
	# Only when all ten have their tick; by another hand.
	var last: Label3D = P.letters(face, TranslationServer.translate("ALL DONE, SAM"), P.at(Vector3(0.9, -H * 0.5 + 0.26, 0), Vector3(0, 0, 1.5)), 0.32, P.CHALK_YELLOW, 2.4)
	last.name = "Last"
	last.visible = false
	for n: Node in face.get_children():
		if n is Label3D:  # the lamp over the board keeps it readable with the suns behind it
			(n as Label3D).shaded = false
			(n as Label3D).position.z = 0.02
			(n as Label3D).modulate = (n as Label3D).modulate.darkened(0.05)
	var quad := QuadMesh.new()
	quad.size = Vector2(W - 0.05, H - 0.1)
	var dust: MeshInstance3D = P.node(quad, P.shader("marks_early_dust"), P.at(Vector3(0, 0, 0.05)), false)
	dust.name = "Dust"
	dust.visible = false
	face.add_child(dust)
	return root


static func bench(what: String) -> Array[Node3D]:
	var n: Node3D = model()
	var t: Array[MeshInstance3D] = add_ticks(n)
	for i: int in t.size():
		t[i].visible = i < 4 or what == "done"
	(n.get_node("Face/Last") as Node3D).visible = what == "done"
	if what == "dust":
		var d: MeshInstance3D = n.get_node("Face/Dust")
		d.visible = true
		(d.material_override as ShaderMaterial).set_shader_parameter("wipe", 0.45)
	return [n]
