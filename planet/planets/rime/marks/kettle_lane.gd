extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 90%, Drill Camp: the lane itself comes out of the snow, with its rings, two brooms, and the Mess Hall's kettle where
## it stopped. One kettle was still to go. E sweeps the ice. The last kettle: kettle_last.gd.

## Where the Mess Hall's kettle stopped: metres along the lane past the middle of the rings, and to the side.
const THEIRS := Vector2(0.55, 0.42)

var _rows: Array[Transform3D] = []
var _ice: MeshInstance3D
var _snow: CPUParticles3D
var _busy: bool = false


func plan() -> void:
	at = beside(0, TARGET, 0.0, PI)
	for m: float in [27.5, 31.5, 35.5]:
		keep_free("ice%d" % int(m), beside(0, m, 0.0, 0.0), Vector2(LANE_HALF + 0.5, 2.4))


## Lumi comes to it at its near end.
func stand_point() -> Variant:
	return at.origin


func stand() -> void:
	set_stage()
	_rows = on_stage(strip(0, LANE_FROM + 2.0, LANE_TO, 0.0))
	_ice = Props.strip(_rows, LANE_HALF)
	body.add_child(_ice)
	var b: KitMesh.Builder = Road.kit(455)
	_paint(b, "paint:#3f7fb0", 0.86, 1.25)
	_paint(b, "paint:#e9f1f5", 0.42, 0.86)
	_paint(b, "paint:#c9432e", 0.13, 0.42)
	_paint(b, "paint:#e9f1f5", 0.0, 0.13)
	b.box("paint:#c9432e", Vector3(LANE_HALF * 2.0, 0.006, 0.09), _on(LANE_FROM + 4.0, 0.0, 0.01), 0.001)
	for m: int in range(int(LANE_FROM) + 2, int(LANE_TO) + 1, 2):  # what was swept to its sides
		for sd: float in [-1.0, 1.0]:
			var t: Transform3D = _on(m, sd * (LANE_HALF + 0.16), -0.02)
			Road._lay(b, "snow", m, t.origin, Vector3(0.26, 0.13, 0.95), atan2(t.basis.z.x, t.basis.z.z))
	var by: Transform3D = _on(TARGET - 3.0, -LANE_HALF - 0.42, 0.0)
	Props.broom(b, by * Vector3(0, 1.5, 0.1), by * Vector3(0.1, 0.05, -0.25))
	b.rod(Road.m("timber2"), by * Vector3(-0.15, -0.3, 0.1), by * Vector3(-0.15, 1.15, 0.1), 0.045, 7)
	b.rod(Road.m("timber2"), by * Vector3(-0.15, 1.1, -0.55), by * Vector3(-0.15, 1.1, 0.7), 0.03, 6)
	b.rod(Road.m("timber2"), by * Vector3(-0.15, -0.3, 0.6), by * Vector3(-0.15, 1.15, 0.6), 0.045, 7)
	Props.broom(b, by * Vector3(0, 1.45, 0.6), by * Vector3(0.12, 0.05, 0.35))
	shown(b, null, false)
	var theirs: Node3D = Props.loose(10, body)
	theirs.transform = _on(TARGET + THEIRS.x, THEIRS.y, 0.02) * Transform3D(Basis(Vector3.UP, 2.2), Vector3.ZERO)
	_snow = Props.puff(0.6)
	_snow.one_shot = false
	_snow.explosiveness = 0.0
	body.add_child(_snow)
	var here: Transform3D = _on(TARGET - 3.4, 0.0, 0.0)
	use_at(at * here, tr("%s   sweep the ice"), _sweep, 3.4)


## One ring of the target, r0 to r1 metres, laid on the ice point by point: the ice is not quite level.
func _paint(b: KitMesh.Builder, color: String, r0: float, r1: float) -> void:
	var prim: Array = KitMesh.lathe(PackedVector3Array([Vector3(r1, 0, 0), Vector3(r0, 0, 0)]), 40).duplicate()
	var v: PackedVector3Array = prim[0]
	for i: int in v.size():
		v[i] = _on(TARGET + v[i].z, v[i].x, 0.02).origin
	prim[0] = v
	b.add(color, prim, Transform3D.IDENTITY, 0.5, 0.0)


## A place on the ice in the stage's frame: metres from the middle of the yard, metres to the side.
func _on(m: float, x: float, up: float) -> Transform3D:
	return on_strip(_rows, m - LANE_FROM - 2.0, x).translated_local(Vector3(0, up, 0))


func play() -> void:
	knock("crunch", 0.7, -5.0)
	body.position.y = -0.7
	var tw: Tween = create_tween()
	tw.tween_property(body, "position:y", 0.0, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(knock.bind("sweep", 0.8, -6.0)).set_delay(1.2)
	await tw.finished
	knock("chime", 0.9, -8.0)


## A broom's cloud of snow runs up the lane to the rings.
func _sweep() -> void:
	if _busy:
		return
	_busy = true
	used("sweeps", tr("Smooth as glass. A kettle would like this."))
	_snow.emitting = true
	var tw: Tween = create_tween()
	for k: int in 6:
		tw.tween_callback(knock.bind("sweep", 1.2 + 0.1 * (k % 2), -7.0))
		tw.tween_property(_snow, "position", _on(TARGET - 3.0 + k * 0.8, 0.7 if k % 2 else -0.7, 0.1).origin, 0.42).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_snow.emitting = false
		_busy = false)
