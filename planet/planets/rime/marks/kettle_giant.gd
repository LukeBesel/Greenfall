extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 30%, Melt Works: the biggest kettle of all, cast from copper, and a sign that counts how far it has ever slid.
## Every push with E adds a millimeter, for good.

const SO_FAR: int = 40  # millimeters, when Lumi comes
const BIG: float = 5.6

var _kettle: Node3D
var _count: Label3D


func plan() -> void:
	lay(0, 29.0, 3.7, Vector2(2.9, 2.0))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(405)
	for z: float in [-0.7, 0.7]:  # the sled it was meant to slide on
		b.box(Road.m("timber2"), Vector3(3.2, 0.2, 0.26), KitMesh.xf(Vector3(-0.4, 0.06, z)), 0.03)
	b.box(Road.m("timber"), Vector3(1.9, 0.08, 1.9), KitMesh.xf(Vector3(-0.4, 0.2, 0)), 0.02)
	sign_post(b, Vector3(2.0, 0, 0.9), 1.3, 0.72, 1.25, "paint:#f3ead6")
	shown(b)
	_kettle = Props.loose(4, body, BIG)
	_count = words(tr("MOVED SO FAR:\n%d mm") % SO_FAR, Vector3(2.0, 1.25, 0.94), 0.24, 1.15, Color(0.16, 0.18, 0.22))
	solid(at.translated_local(Vector3(-0.4, 0, 0)), Vector3(2.0, 2.4, 2.0))
	use_at(at.translated_local(Vector3(0.4, 0, 1.6)), tr("%s   push the giant kettle"), _push, 2.8)
	_show()


func play() -> void:
	await rise(3.2, 3.0)
	knock("thud", 0.6, -3.0)


func _show() -> void:
	var mm: int = SO_FAR + int(state().get("pushes", 0))
	_kettle.position = Vector3(-0.4 + minf(mm * 0.001, 0.5), 0.24, 0)
	_count.text = tr("MOVED SO FAR:\n%d mm") % mm


func _push() -> void:
	used("pushes", tr("It moved! One whole millimeter."))
	_show()
	wobble(_kettle, 1.2)
	knock("squeak", 0.5, -7.0)
	knock("thud", 0.7, -8.0)
