extends CleanMark
## 50%, Old Haul Depot: B shift's suggestion box, and the press the robots built to answer it. The board shows
## the ten slips with the office's NO on them. For every slip that has been carried out since (the later marks)
## Lumi may bring the press down on it.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const AT := Vector2(35.0, 15.0)
const YAW: float = -2.0          # the board looks at the yard
const HEAD_Y: float = 1.62
const DOWN: float = 0.62

var _xf: Transform3D
var _head: MeshInstance3D
var _paper: MeshInstance3D
var _board: Node3D
var _busy: bool = false


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "box", on_ground(AT.x, AT.y, YAW), Vector2(4.2, 3.6))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(1, _frame), _xf)
	_head = put(P.kit(2, _stamp), _xf * Transform3D(Basis(), Vector3(-1.5, HEAD_Y, 0.2))) as MeshInstance3D
	_board = put(Node3D.new(), _xf * Transform3D(Basis(), Vector3(1.0, 0, -0.5)))
	fill_board(_board, int(state().get("stamped", 0)))
	_paper = P.kit(3, func(b: KitMesh.Builder) -> void: b.box(P.CREAM, Vector3(0.36, 0.012, 0.44), Transform3D.IDENTITY, 0.0))
	put(_paper, _xf * Transform3D(Basis(), Vector3(-1.5, 0.995, 0.2)))
	_paper.visible = false
	solid(_xf * Transform3D(Basis(), Vector3(-1.5, 0, 0.1)), Vector3(1.5, 2.6, 1.0))
	solid(_xf * Transform3D(Basis(), Vector3(1.0, 0, -0.55)), Vector3(3.0, 2.3, 0.3))
	use_at(_xf * Transform3D(Basis(), Vector3(-1.0, 0, 1.3)), _words, _press, 2.6)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _xf, Vector2(2.4, 1.2))
	_busy = true
	await _bang(null)
	_busy = false


func _words() -> String:
	if _busy:
		return ""
	return tr("%s   stamp a slip") % Settings.glyph("interact") if _stamped() < P.slips_done() else tr("%s   read the next slip") % Settings.glyph("interact")


func _stamped() -> int:
	return clampi(int(state().get("stamped", 0)), 0, P.SLIPS.size())


func _press() -> void:
	if _busy:
		return
	var k: int = _stamped()
	if k >= P.SLIPS.size():
		tell(tr("The box is empty. Somebody has swept it."))
	elif k >= P.slips_done():
		P.sound("oc_paper", "tick", _paper.global_position, 1.2, -12.0)
		tell(P.slip(k) + "\n" + tr("They are working on it."))
	else:
		_busy = true
		state()["stamped"] = k + 1
		tell(P.slip(k) + "\n" + tr("Done."))
		await _bang(k)
		_busy = false


## The head comes down once, on slip k (null: on nothing yet, to try it).
func _bang(k: Variant) -> void:
	var up: Vector3 = _xf.basis.y
	var top: Vector3 = (_xf * Transform3D(Basis(), Vector3(-1.5, HEAD_Y, 0.2))).origin
	_paper.visible = k != null
	P.sound("oc_press_wind", "servo", top, 0.7, -12.0)
	var tw := create_tween()
	tw.tween_property(_head, "global_position", top + up * 0.22, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.25)
	tw.tween_property(_head, "global_position", top - up * DOWN, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	P.sound("oc_press_bang", "clunk", top - up * DOWN, 0.7, -4.0)
	Calm.shake_at(self, 0.12, top)
	tw = create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_head, "global_position", top, 0.9).set_trans(Tween.TRANS_SINE)
	await tw.finished
	_paper.visible = false
	if k != null:
		done_stamp(_board, int(k))
		P.sound("oc_paper", "tick", _board.global_position, 1.0, -10.0)


# --- How it looks -----------------------------------------------------------------------------------

static func _slot(k: int) -> Transform3D:
	return P.X(Vector3(-1.1 + 0.55 * (k % 5), 1.72 if k < 5 else 1.08, 0.115), Vector3(0, 0, [2.0, -3.0, 1.0, -1.5, 3.0, -2.0, 1.5, 2.5, -1.0, -2.5][k]))


static func fill_board(on: Node3D, stamped: int) -> void:
	on.add_child(P.kit(4, _board_model))
	var slips: Array = []
	for k: int in P.SLIPS.size():
		slips.append([Vector3(0.42, 0.52, 0.012), _slot(k), P.PAPER if k % 3 != 1 else P.PAPER.darkened(0.12)])
		for l: int in 3:
			slips.append([Vector3(0.28 - 0.05 * ((k + l) % 3), 0.012, 0.004), _slot(k) * P.X(Vector3(-0.02, -0.06 - 0.055 * l, 0.008)), Color("#6b6258")])
	on.add_child(P.plain(slips))
	P.words(on, TranslationServer.translate("SUGGESTIONS"), P.X(Vector3(0, 2.25, 0.12)), 0.26, P.INK, 70.0, 2.35)
	for k: int in P.SLIPS.size():
		P.words(on, TranslationServer.translate("NO %d") % (10 - k), _slot(k) * P.X(Vector3(-0.02, 0.12, 0.02), Vector3(0, 0, 6)), 0.13, P.OFFICE, 32.0, 0.35)
		if k < stamped:
			done_stamp(on, k)


static func done_stamp(on: Node3D, k: int) -> void:
	P.words(on, TranslationServer.translate("DONE"), _slot(k) * P.X(Vector3(0, -0.07, 0.024), Vector3(0, 0, -14)), 0.15, P.YES, 40.0, 0.37)


static func _board_model(b: KitMesh.Builder) -> void:
	for sx: float in [-1.45, 1.45]:
		b.box(P.PLANK_DARK, Vector3(0.12, 2.5, 0.12), P.X(Vector3(sx, 1.2, 0)), 0.015)
	for i: int in 7:
		b.box(P.PLANK, Vector3(2.9, 0.215, 0.05), P.X(Vector3(0, 0.82 + 0.225 * i, 0.06)), 0.01)
	b.box(P.CREAM, Vector3(2.5, 0.34, 0.03), P.X(Vector3(0, 2.25, 0.09)), 0.01)
	b.box("paint:#8a8f90", Vector3(3.3, 0.04, 0.7), P.X(Vector3(0, 2.56, 0.1), Vector3(-9, 0, 0)), 0.01)
	for k: int in 10:
		b.cyl("dark_steel", 0.018, 0.03, _slot(k) * P.X(Vector3(0, 0.22, 0), Vector3(90, 0, 0)), 0.0, 6)
	# The box itself hangs at the board's end: red tin, a slot, a lid that no longer shuts.
	b.box(P.RED, Vector3(0.42, 0.5, 0.3), P.X(Vector3(1.78, 1.2, 0.1)), 0.03)
	b.box(P.RED, Vector3(0.46, 0.05, 0.36), P.X(Vector3(1.78, 1.5, 0.04), Vector3(-24, 0, 0)), 0.015)
	b.box("paint:#1c1814", Vector3(0.26, 0.03, 0.02), P.X(Vector3(1.78, 1.34, 0.25)), 0.0)


## The press: a loading ramp's jack over a workbench.
static func _frame(b: KitMesh.Builder) -> void:
	var o := Vector3(-1.5, 0, 0.1)
	b.box("concrete", Vector3(1.8, 0.16, 1.2), P.X(o + Vector3(0, 0.04, 0)), 0.03)
	for sx: float in [-0.62, 0.62]:
		b.box(P.RIG, Vector3(0.16, 2.7, 0.24), P.X(o + Vector3(sx, 1.45, 0)), 0.03)
		b.box("hazard", Vector3(0.17, 0.3, 0.25), P.X(o + Vector3(sx, 0.32, 0)), 0.02)
	b.box(P.RIG, Vector3(1.6, 0.26, 0.34), P.X(o + Vector3(0, 2.72, 0)), 0.04)
	b.cyl("dark_steel", 0.13, 0.5, P.X(o + Vector3(0, 2.45, 0.1)), 0.02, 14)
	b.box(P.PLANK, Vector3(1.2, 0.09, 0.95), P.X(o + Vector3(0, 0.94, 0.05)), 0.015)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.3, 0.4]:
			b.box(P.PLANK_DARK, Vector3(0.1, 0.8, 0.1), P.X(o + Vector3(sx, 0.52, sz)), 0.01)
	# The ink: a paint tray of green, with a boot print where a robot has no boots.
	b.box("dark_steel", Vector3(0.3, 0.05, 0.3), P.X(o + Vector3(-0.42, 1.01, 0.3)), 0.01)
	b.box("paint:#23683d", Vector3(0.26, 0.012, 0.26), P.X(o + Vector3(-0.42, 1.035, 0.3)), 0.0)
	b.tube("rubber", PackedVector3Array([o + Vector3(0.62, 2.5, 0.16), o + Vector3(0.95, 2.1, 0.2), o + Vector3(0.9, 0.9, 0.15), o + Vector3(0.75, 0.12, 0.1)]), 0.035, 6, 0.2)


## A rubber stamp as an office would have it, only as big as a bucket. The origin is its face.
static func _stamp(b: KitMesh.Builder) -> void:
	b.box("rubber", Vector3(0.44, 0.06, 0.5), P.X(Vector3(0, 0.03, 0)), 0.01)
	b.box("wood:#6e3f22", Vector3(0.48, 0.16, 0.54), P.X(Vector3(0, 0.14, 0)), 0.03)
	b.add("wood:#6e3f22", KitMesh.lathe(PackedVector3Array([Vector3(0.13, 0.2, 0), Vector3(0.07, 0.3, 0), Vector3(0.07, 0.42, 0), Vector3(0.14, 0.52, 0), Vector3(0.16, 0.62, 0), Vector3(0.1, 0.72, 0), Vector3(0, 0.75, 0)]), 16), Transform3D.IDENTITY)
	b.cyl("steel", 0.05, 0.75, P.X(Vector3(0, 0.7, 0)), 0.01, 10)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(1, _frame))
	var h: MeshInstance3D = P.kit(2, _stamp)
	h.position = Vector3(-1.5, HEAD_Y, 0.2)
	n.add_child(h)
	var bd := Node3D.new()
	bd.position = Vector3(1.0, 0, -0.5)
	n.add_child(bd)
	fill_board(bd, 4)
	return [n]
