extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 4%, Drill Camp: the score board beside the lane. The last match stands at seven all, with one kettle to go. E reads
## the house rules. Once that last kettle has been played (kettle_last.gd) it says eight all.

const WIDE: float = 2.9
const HIGH: float = 1.7
const MIDDLE: float = 1.75

var _points: Array[Label3D] = []
var _foot: Label3D
var _over: bool = false


func plan() -> void:
	lay(0, 26.4, -3.2, Vector2(2.0, 1.1))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(402)
	for sd: float in [-1.0, 1.0]:
		b.rod(Road.m("timber2"), Vector3(sd * (WIDE * 0.5 - 0.15), -0.6, -0.09), Vector3(sd * (WIDE * 0.5 - 0.15), MIDDLE + HIGH * 0.5 + 0.15, -0.09), 0.07, 8)
	b.box(Road.m("timber"), Vector3(WIDE + 0.16, HIGH + 0.16, 0.07), KitMesh.xf(Vector3(0, MIDDLE, 0)), 0.02)
	b.box("wood:#27343b", Vector3(WIDE, HIGH, 0.04), KitMesh.xf(Vector3(0, MIDDLE, 0.03)), 0.004)
	b.box(Road.m("timber2"), Vector3(WIDE + 0.4, 0.07, 0.42), KitMesh.xf(Vector3(0, MIDDLE + HIGH * 0.5 + 0.17, 0.06), Vector3(12, 0, 0)), 0.02)
	Road._lay(b, "snow", 3, Vector3(0, MIDDLE + HIGH * 0.5 + 0.21, 0.04), Vector3(WIDE * 0.52, 0.09, 0.22))
	b.box("paint:#e8e6da", Vector3(WIDE - 0.4, 0.018, 0.01), KitMesh.xf(Vector3(0, MIDDLE + 0.42, 0.055)), 0.002)
	# A little kettle in the team's paint before each name.
	for row: int in 2:
		Props.kettle(b, [0, 10][row], Transform3D(Basis.from_scale(Vector3(0.62, 0.62, 0.2)), Vector3(-WIDE * 0.5 + 0.28, _row_y(row) - 0.14, 0.08)))
	shown(b)
	words(tr("THE KETTLE CUP"), Vector3(0, MIDDLE + 0.6, 0.06), 0.3, WIDE - 0.5)
	_points.clear()
	for row: int in 2:
		var l: Label3D = words([tr("Drill Camp"), tr("Mess Hall")][row], Vector3(-WIDE * 0.5 + 0.56, _row_y(row), 0.06), 0.26, WIDE - 1.3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_points.append(words("7", Vector3(WIDE * 0.5 - 0.3, _row_y(row), 0.06), 0.34, 0.5))
	_foot = words(tr("One kettle to go"), Vector3(0, MIDDLE - 0.67, 0.06), 0.2, WIDE - 0.4, Color(0.96, 0.8, 0.42))
	solid(at, Vector3(WIDE, 2.6, 0.3))
	use_at(at.translated_local(Vector3(0, 0, 0.9)), tr("%s   read the house rules"), _rules, 2.6)
	_over = false
	tend(Vector3.ZERO)


func _row_y(row: int) -> float:
	return MIDDLE + 0.17 - row * 0.42


func play() -> void:
	await rise(2.9, 1.9)
	knock("thud", 1.1, -8.0)


func tend(_lumi: Vector3) -> void:
	if _over or not has_state("kettle_last", "played"):
		return
	_over = true
	for l: Label3D in _points:
		l.text = "8"
	_foot.text = tr("Eight all. The end.")


func _rules() -> void:
	used("read")
	read(tr("H O U S E   R U L E S"), tr("The Kettle Cup"), tr("1. Every base plays with one kettle. Fill it with tea and let it freeze.\n\n2. Slide it at the rings. The nearest kettle gets the point.\n\n3. Nobody touches a kettle that is still moving. Nobody talks to it either.\n\n4. Soup is not tea.\n\n5. No ramps.\n\n6. The last kettle of the winter is only played when everybody is there."))
