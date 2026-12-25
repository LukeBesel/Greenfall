extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 25%, Pim's Hill: a boot for a weathercock. It sways a little, always, and spins when it is pushed.

const HIGH: float = 2.6
const WIND: float = 0.5

var _vane: Node3D
var _tw: Tween


func plan() -> void:
	place = on_ground(28.0, -0.6)
	keep_free("vane", place, Vector2(1.2, 1.2))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(0.35, HIGH, 0.35))
	_vane = pivot(Vector3.UP * HIGH)
	_vane.rotation.y = WIND
	hang(_turning(), _vane)
	_sway()
	toy(tr("%s   spin the boot"), _spin)


func _parts(b: KitMesh.Builder) -> void:
	Boots.post(b, Vector3(0, -0.3, 0), HIGH + 0.28, 0.06)
	for i: int in 4:  # the four winds; north is the red one
		var d := Vector3(0, 0, -1).rotated(Vector3.UP, i * PI * 0.5)
		b.rod("dark_steel", Vector3(0, HIGH - 0.35, 0), Vector3(0, HIGH - 0.35, 0) + d * 0.5, 0.018)
		b.cyl("paint:" + (Boots.RED if i == 0 else Boots.CREAM), 0.055, 0.09, KitMesh.xf(Vector3(0, HIGH - 0.395, 0) + d * 0.52), 0.02, 8)
	for i: int in 5:  # stones round its foot
		var a: float = i * TAU / 5.0 + 0.3
		b.add("paint:#a79f8e", KitMesh.pebble(i), Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3.ONE * (0.2 + 0.03 * (i % 3))), Vector3(cos(a) * 0.3, 0.0, sin(a) * 0.3)))


## The arrow and the boot on it, its toe the way the wind goes.
func _turning() -> MeshInstance3D:
	var b := KitMesh.Builder.new(3, {}, "restored")
	b.cyl("dark_steel", 0.075, 0.1, Transform3D.IDENTITY, 0.02, 10)
	b.rod(Boots.WOOD, Vector3(0, 0.1, -0.75), Vector3(0, 0.1, 0.8), 0.028)
	b.box("paint:" + Boots.CREAM, Vector3(0.02, 0.26, 0.34), KitMesh.xf(Vector3(0, 0.12, -0.66)), 0.006)
	for s: float in [-1.0, 1.0]:
		b.box(Boots.WOOD, Vector3(0.05, 0.05, 0.26), KitMesh.xf(Vector3(s * 0.075, 0.1, 0.72), Vector3(0, -s * 40.0, 0)), 0.01)
	Boots.boot(b, KitMesh.xf(Vector3(0, 0.12, 0.02)), true, Boots.RED, 2.1)
	var n: MeshInstance3D = KitMesh.instance(b, "restored", true)
	n.visibility_range_end = 200.0
	return n


func _sway() -> void:
	if _tw != null:
		_tw.kill()
	_tw = create_tween().set_loops()
	_tw.tween_property(_vane, "rotation:y", WIND + 0.24, 2.6).set_trans(Tween.TRANS_SINE)
	_tw.tween_property(_vane, "rotation:y", WIND - 0.16, 3.1).set_trans(Tween.TRANS_SINE)


func _spin() -> void:
	_tw.kill()
	_vane.rotation.y = wrapf(_vane.rotation.y, -PI, PI)
	sound("squeak", 0.7, -8.0)
	_tw = create_tween()
	_tw.tween_property(_vane, "rotation:y", WIND + TAU * 4.0, 3.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _tw.finished
	_vane.rotation.y = WIND
	_sway()


func play() -> void:
	busy = true
	await grow(_vane, 0.7).finished
	await _spin()
	busy = false
