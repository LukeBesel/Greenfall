extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 80%, Relay Ridge: a loudspeaker on a post and a bench before it. The matches went out over the radio from here; E
## plays the next bit of an old one.

var _horn: Node3D


func plan() -> void:
	lay(0, 28.0, 3.2, Vector2(1.7, 1.3))


## What the speaker says, one line after the other.
func lines() -> Array[String]:
	return [
		tr("Radio: \"And it slides.\""),
		tr("Radio: \"It is still sliding.\""),
		tr("Radio: \"The brooms are out. Look at them sweep! You cannot, of course. This is radio.\""),
		tr("Radio: \"It is getting slower. So is the Mess Hall.\""),
		tr("Radio: \"It has stopped. Nobody breathes.\""),
		tr("Radio: \"Somebody has sneezed.\""),
		tr("Radio: \"They are measuring. They have dropped the tape measure into the tea.\""),
		tr("Radio: \"One point! We will be back after the soup.\""),
	]


func stand() -> void:
	set_stage()
	var b: KitMesh.Builder = Road.kit(445)
	b.rod(Road.m("timber2"), Vector3(-0.95, -0.6, -0.1), Vector3(-0.95, 2.55, -0.1), 0.07, 8)
	b.box("paint:#2f8f8a", Vector3(0.36, 0.46, 0.22), KitMesh.xf(Vector3(-0.95, 1.25, 0.08)), 0.03)
	b.rod("paint:#f3ead6", Vector3(-0.95, 1.33, 0.18), Vector3(-0.95, 1.33, 0.21), 0.09, 12)
	b.rod("paint:#b5392f", Vector3(-0.95, 1.12, 0.18), Vector3(-0.95, 1.12, 0.23), 0.03, 8)
	Props.tube(b, "paint:#2a2f36", Transform3D.IDENTITY, [Vector3(-0.95, 1.46, 0.02), Vector3(-0.86, 1.7, -0.02), Vector3(-0.88, 2.1, -0.04), Vector3(-0.94, 2.3, 0.0)], 0.014, 5)
	# The bench, turned to it, with a cushion for one.
	for x: float in [0.1, 1.15]:
		b.box(Road.m("timber2"), Vector3(0.1, 0.46, 0.36), KitMesh.xf(Vector3(x, 0.2, 0.1)), 0.015)
	b.box(Road.m("timber"), Vector3(1.4, 0.06, 0.42), KitMesh.xf(Vector3(0.62, 0.46, 0.1)), 0.015)
	b.box(Road.m("timber"), Vector3(1.4, 0.2, 0.05), KitMesh.xf(Vector3(0.62, 0.86, -0.12), Vector3(-10, 0, 0)), 0.015)
	for x: float in [0.1, 1.15]:
		b.rod(Road.m("timber2"), Vector3(x, 0.4, -0.08), Vector3(x, 0.96, -0.16), 0.03, 6)
	b.box("paint:#b5392f", Vector3(0.42, 0.09, 0.36), KitMesh.xf(Vector3(0.32, 0.53, 0.1), Vector3(0, 6, 0)), 0.04)
	Props.kettle(b, 8, Transform3D(Basis(Vector3.UP, 0.7) * Basis.from_scale(Vector3.ONE * 0.9), Vector3(0.95, 0.49, 0.1)))
	shown(b)
	_horn = Node3D.new()
	body.add_child(_horn)
	_horn.position = Vector3(-0.95, 2.35, 0.0)
	var h: KitMesh.Builder = Road.kit(446)
	h.add("paint:#f3ead6", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.07, -0.1, 0), Vector3(0.08, 0.08, 0), Vector3(0.13, 0.26, 0), Vector3(0.32, 0.5, 0), Vector3(0.34, 0.5, 0), Vector3(0.31, 0.47, 0), Vector3(0.1, 0.22, 0), Vector3(0, 0.2, 0)]), 20), KitMesh.look_y(Vector3.ZERO, Vector3(0.35, -0.16, 1)))
	shown(h, _horn)
	solid(at.translated_local(Vector3(0.62, 0, 0)), Vector3(1.4, 0.95, 0.5))
	use_at(at.translated_local(Vector3(-0.4, 0, 0.7)), tr("%s   listen to an old match"), _listen, 2.8)


func play() -> void:
	await rise(3.0, 2.0)
	knock("click", 0.7, -6.0)


func _listen() -> void:
	var all: Array[String] = lines()
	tell(all[(used("heard") - 1) % all.size()])
	knock("click", 0.8, -8.0)
	knock("sweep", 1.6, -14.0)
	wobble(_horn, 2.5)
