extends CleanMark
## 95%, Old Haul Depot, slip No. 2: who eats Sam's sandwich. The robots dug out the shift's lunch shelf and put up
## what they know: four names, red string, one sandwich. The answer lies in Sam's second tin, in his own hand.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const AT := Vector2(38.0, 25.0)
const YAW: float = -2.25

var _xf: Transform3D
var _lid: Node3D


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "shelf", on_ground(AT.x, AT.y, YAW), Vector2(3.6, 3.0))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(90, _hut), _xf)
	_lid = put(P.kit(91, _lid_model), _xf * _lid_at(true)) as Node3D
	put(clues(), _xf)
	names(put(Node3D.new(), _xf))
	solid(_xf * Transform3D(Basis(), Vector3(0, 0, -0.5)), Vector3(4.6, 2.9, 1.0))
	use_at(_xf * Transform3D(Basis(), Vector3(0.0, 0, 1.3)), tr("%s   read the note in Sam's tin"), _read, 2.6)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


## Closed until now.
func play() -> void:
	P.arrive(self, _xf, Vector2(2.2, 1.2))
	var shut: Transform3D = _xf * _lid_at(false)
	var open: Transform3D = _xf * _lid_at(true)
	_lid.global_transform = shut
	await get_tree().create_timer(1.2).timeout
	P.sound("oc_tin_open", "tick", _lid.global_position, 0.8, -6.0)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: _lid.global_transform = shut.interpolate_with(open, k), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


func _read() -> void:
	P.sound("oc_paper", "tick", _lid.global_position, 1.1, -12.0)
	tell(note())


static func note() -> String:
	return TranslationServer.translate("\"I knew by Tuesday. It was all four of you. There are five in here now. Eat slower. Sam\"")


# --- How it looks -----------------------------------------------------------------------------------

static func _spot(k: int) -> Vector3:
	return Vector3(-1.5 + 0.75 * k, 1.02, -0.14)


static func _lid_at(open: bool) -> Transform3D:
	return P.X(_spot(2) + Vector3(0, 0.29, -0.17), Vector3(-104 if open else 0, 0, 0))


## The clues on the wall: four cards round a drawn sandwich.
static func _card(k: int) -> Vector3:
	return [Vector3(-1.55, 2.12, -0.42), Vector3(-0.95, 1.66, -0.42), Vector3(0.95, 1.66, -0.42), Vector3(1.55, 2.12, -0.42)][k]


static func names(on: Node3D) -> void:
	var who: Array[String] = ["MEI", "ANA", "LARS", "PRIYA"]
	for k: int in 4:
		P.words(on, who[k], P.X(_card(k) + Vector3(0, -0.05, 0.025), Vector3(0, 0, [3, -2, 2, -4][k])), 0.13, P.INK, 30.0, 0.44)
	var tins: Array[String] = ["MEI", "ANA", "SAM", "LARS", "PRIYA"]
	for k: int in 5:
		P.words(on, tins[k], P.X(_spot(k) + Vector3(0, -0.12, 0.24)), 0.09, Color(0.93, 0.88, 0.74), 25.0, 0.43)
	P.words(on, TranslationServer.translate("WHO?"), P.X(Vector3(0, 2.46, -0.4)), 0.22, P.OFFICE, 50.0, 0.80)


static func _hut(b: KitMesh.Builder) -> void:
	for i: int in 9:
		b.box("wood:#c9a878" if i % 3 else "wood:#b8925f", Vector3(4.2, 0.29, 0.06), P.X(Vector3(0, 0.2 + 0.295 * i, -0.5)), 0.012)
	for sx: float in [-1.0, 1.0]:
		b.box(P.PLANK_DARK, Vector3(0.14, 2.8, 0.14), P.X(Vector3(sx * 2.14, 1.35, -0.5)), 0.02)
		b.box(P.PLANK_DARK, Vector3(0.12, 2.6, 0.12), P.X(Vector3(sx * 2.14, 1.26, 0.42)), 0.02)
		b.rod(P.PLANK_DARK, Vector3(sx * 2.14, 2.74, -0.5), Vector3(sx * 2.14, 2.56, 0.42), 0.05, 6)
	for i: int in 6:
		b.box("paint:#9aa0a0" if i % 2 else "paint:#8a8f90", Vector3(0.84, 0.04, 1.3), P.X(Vector3(-2.05 + 0.82 * i, 2.77 + 0.012 * (i % 2), -0.1), Vector3(13, 0, 0)), 0.01)
	# The shelf and its five tins; a brass hook under each.
	b.box(P.PLANK, Vector3(3.9, 0.07, 0.6), P.X(Vector3(0, 0.98, -0.2)), 0.012)
	b.box(P.TEAL, Vector3(3.9, 0.13, 0.04), P.X(Vector3(0, 0.9, 0.07)), 0.01)
	for sx: float in [-1.6, 0.0, 1.6]:
		b.box(P.PLANK_DARK, Vector3(0.08, 0.95, 0.4), P.X(Vector3(sx, 0.47, -0.24)), 0.01)
	for k: int in 5:
		if k == 2:
			continue
		P.tin(b, P.X(_spot(k), Vector3(0, [8, -12, 0, 6, -5][k], 0)) * Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3.ZERO), [P.TEAL, "paint:#c27a1c", P.RED, P.BLUE, "paint:#5d7a35"][k])
	# Sam's second tin: twice the size, open, and full.
	var s: Vector3 = _spot(2)
	b.box(P.RED, Vector3(0.62, 0.03, 0.36), P.X(s + Vector3(0, 0.015, 0)), 0.0)
	for sz: float in [-0.17, 0.17]:
		b.box(P.RED, Vector3(0.62, 0.28, 0.025), P.X(s + Vector3(0, 0.14, sz)), 0.008)
	for sx: float in [-0.3, 0.3]:
		b.box(P.RED, Vector3(0.025, 0.28, 0.36), P.X(s + Vector3(sx, 0.14, 0)), 0.008)
	for k: int in 5:
		b.box("paint:#e8dcc0", Vector3(0.085, 0.2, 0.24), P.X(s + Vector3(-0.22 + 0.11 * k, 0.19, 0.02), Vector3(0, 0, [4, -3, 2, -5, 3][k])), 0.012)
		b.box(P.SHIFT[[1, 2, 0, 3, 4][k]], Vector3(0.09, 0.205, 0.03), P.X(s + Vector3(-0.22 + 0.11 * k, 0.19, 0.02), Vector3(0, 0, [4, -3, 2, -5, 3][k])), 0.0)


## The robots' wall of clues: cards, a drawing, red string.
static func clues() -> MeshInstance3D:
	var c := Vector3(0, 2.0, -0.43)
	var red := Color("#c8321f")
	var rows: Array = [[Vector3(0.86, 0.3, 0.015), P.X(Vector3(0, 2.46, -0.43), Vector3(0, 0, -2)), P.PAPER], [Vector3(0.62, 0.52, 0.015), P.X(c), P.PAPER]]
	for k: int in 4:
		rows.append([Vector3(0.5, 0.36, 0.015), P.X(_card(k), Vector3(0, 0, [3, -2, 2, -4][k])), P.PAPER])
		var a: Vector3 = _card(k) + Vector3(0, 0.13, 0.03)
		var z := Vector3(signf(a.x) * 0.36, 2.0 + 0.08 * signf(a.y - 2.0), a.z)  # to the edge of the drawing, not over it
		rows.append([Vector3(0.06, 0.06, 0.03), P.X(a), red])
		rows.append([Vector3(0.022, a.distance_to(z), 0.022), KitMesh.look_y((a + z) * 0.5, z - a), red])
	for q: Array in [[0.0, 0.09, 0.44, 0.1, "#9a5a28"], [0.01, 0.018, 0.5, 0.04, "#4f7a2c"], [0.0, -0.024, 0.44, 0.04, "#d08f1c"], [0.0, -0.09, 0.44, 0.09, "#9a5a28"], [0.2, 0.12, 0.1, 0.1, ""], [0.2, -0.1, 0.08, 0.08, ""]]:
		rows.append([Vector3(q[2], q[3], 0.004), P.X(c + Vector3(q[0], q[1], 0.01 if q[4] != "" else 0.013), Vector3(0, 0, 0.0 if q[4] != "" else 45.0)), Color(q[4]) if q[4] != "" else P.PAPER])
	return P.plain(rows)

## Its origin is the hinge.
static func _lid_model(b: KitMesh.Builder) -> void:
	b.box(P.RED, Vector3(0.64, 0.03, 0.37), P.X(Vector3(0, 0, 0.17)), 0.008)
	b.box(P.CREAM, Vector3(0.4, 0.006, 0.24), P.X(Vector3(0, -0.018, 0.17)), 0.0)
	for i: int in 4:
		b.box("paint:#6b6258", Vector3(0.3 - 0.06 * (i % 2), 0.003, 0.012), P.X(Vector3(0, -0.0225, 0.1 + 0.045 * i)), 0.0)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(90, _hut))
	var l: MeshInstance3D = P.kit(91, _lid_model)
	l.transform = _lid_at(true)
	n.add_child(l)
	n.add_child(clues())
	names(n)
	return [n]
