extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 1%, Drill Camp: a kettle with a number stands on a round of swept ice in the way out of the yard. Nobody knows yet
## what for. It is the one that was never played: at 95% it comes loose here (kettle_last.gd) and leaves this place.

var _kettle: Node3D
var _hat: MeshInstance3D
var _use: Node3D


func plan() -> void:
	lay(0, START, 0.0, Vector2(1.6, 1.6))


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(401)
	var on_ice := Transform3D(Basis(), Vector3(0, 0.06, 0))
	Props.ring(b, "paint:#a9c6d6", on_ice, 0.0, 1.05)
	Props.ring(b, "paint:#d9772e", on_ice.translated(Vector3(0, 0.012, 0)), 0.86, 0.95)
	Props.bank(b, 1.16, 0.34, 11)  # the snow that was swept off it
	shown(b, null, false)
	_kettle = Props.loose(0, body)
	_kettle.position.y = 0.07
	words("1", Vector3(0.0, 0.13, 0.29), 0.17, 0.2, Color(0.16, 0.18, 0.22), _kettle)
	_use = use_at(at, tr("%s   knock on the kettle"), _knock_on_it, 2.4)
	tend(Vector3.ZERO)


func play() -> void:
	await rise(0.9, 1.5)
	wobble(_kettle, 7.0)
	knock("clink", 0.55, -6.0)


## The hat from the pegs at the lane (kettle_hats.gd), and the day it is played.
func tend(_lumi: Vector3) -> void:
	_kettle.visible = other("kettle_last") == null
	_use.visible = _kettle.visible  # what is hidden takes no E: that is the last kettle's then
	var warm: bool = has_state("kettle_hats", "hat")
	if _hat == null and warm:
		_hat = Props.hat_on(_kettle, 0)
	if _hat != null:
		_hat.visible = warm


func _knock_on_it() -> void:
	used("knocks", tr("Clonk. It is full to the lid, and frozen solid."))
	wobble(_kettle)
	knock("clink", 0.5, -4.0)
