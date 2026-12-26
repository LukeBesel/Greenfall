extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 50%, Drill Camp: twelve knitted hats on a row of pegs beside the lane, one for each base's kettle. E puts the
## orange one on the kettle with the 1 (kettle_one.gd, kettle_last.gd), or hangs it back.

const PEG: float = 0.46
const ROW_Y: Array[float] = [1.62, 1.05]

var _own: MeshInstance3D  # Drill Camp's, on its peg


func plan() -> void:
	lay(0, 28.4, 3.4, Vector2(2.0, 0.9), 0.0)


func stand() -> void:
	set_stage()
	var teams: Array = Props.TEAMS.keys()
	var wide: float = PEG * 6.0 + 0.2
	var b: KitMesh.Builder = Road.kit(407)
	for sd: float in [-1.0, 1.0]:
		b.rod(Road.m("timber2"), Vector3(sd * (wide * 0.5 - 0.06), -0.5, -0.06), Vector3(sd * (wide * 0.5 - 0.06), 2.1, -0.06), 0.06, 7)
	for y: float in ROW_Y:
		b.box(Road.m("timber"), Vector3(wide, 0.16, 0.05), KitMesh.xf(Vector3(0, y + 0.12, 0)), 0.012)
	b.box(Road.m("timber2"), Vector3(wide + 0.3, 0.06, 0.5), KitMesh.xf(Vector3(0, 2.12, 0.08), Vector3(10, 0, 0)), 0.015)
	Road._lay(b, "snow", 2, Vector3(0, 2.16, 0.06), Vector3(wide * 0.52, 0.08, 0.24))
	for k: int in teams.size():
		var p := _peg(k)
		b.rod(Road.m("timber2"), p + Vector3(0, 0.12, -0.12), p + Vector3(0, 0.15, 0.1), 0.018, 6)
		if int(teams[k]) != 0:
			Props.hat(b, int(teams[k]), _hung(k))
	shown(b)
	var o: KitMesh.Builder = Road.kit(408)
	Props.hat(o, 0, _hung(teams.find(0)))
	_own = shown(o)
	solid(at, Vector3(wide, 2.0, 0.25))
	use_at(at.translated_local(Vector3(0, 0, 0.9)), _words, _swap, 2.6)
	_show()


func _peg(k: int) -> Vector3:
	return Vector3((k % 6 - 2.5) * PEG, ROW_Y[floori(k / 6.0)], 0.12)


## A hat on a peg hangs by its brim, a little to one side.
func _hung(k: int) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.25, 0, 0.12 * sin(k * 2.1))), _peg(k) + Vector3(0, -0.06, 0.02))


func play() -> void:
	await rise(2.6, 1.9)


func _on_kettle() -> bool:
	return int(state().get("hat", 0)) > 0


func _show() -> void:
	_own.visible = not _on_kettle()


func _words() -> String:
	return prompt(tr("%s   hang the orange hat back") if _on_kettle() else tr("%s   put the orange hat on the kettle"))


func _swap() -> void:
	state()["hat"] = 0 if _on_kettle() else 1
	if _on_kettle():
		used("times", tr("It fits the kettle with the 1. It fits very well."))
	_show()
	for id: String in ["kettle_one", "kettle_last"]:
		if other(id) != null:
			other(id).tend(Vector3.ZERO)
	knock("pop", 0.8, -8.0)
