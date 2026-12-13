extends RefCounted
## Raised lettering, baked into the same mesh as the accessory. Centre by
## glyph bounds, including accents and narrow initials like I.

const Parts := preload("res://systems/glim/glim_parts.gd")
const CANVAS := Color("fff2d9")
const THREAD := Color("19243b")


static func embroider(p: Parts, shape: String, initial: String) -> void:
	var glyph := TextMesh.new()
	glyph.font = UITheme.face("bold")
	glyph.font_size = 64
	glyph.pixel_size = 1.0 / 64.0
	glyph.depth = 0.038
	glyph.text = initial
	match shape:
		"cap":
			_letter(p, glyph, Vector3(0, 0.207, -0.944), Vector3(-21, 180, 0), 0.283)
			_letter(p, glyph, Vector3(0.557, -0.074, 0.748), Vector3(0, 36, 0), 0.188)
		"bucket": _patch(p, glyph, Vector3(0, 0.272, -0.721), Vector3(-12, 180, 0), 0.21)
		"beanie": _letter(p, glyph, Vector3(-0.29, -0.044, -0.891), Vector3(0, 198, 0), 0.186)
		"cherry_bucket": _letter(p, glyph, Vector3(0, 0.215, -0.769), Vector3(-12, 180, 0), 0.281)
		"manta_plush": _patch(p, glyph, Vector3(-0.769, 0.219, -0.371), Vector3(-8, 216, 0), 0.146)
		"sleepy_fox": _patch(p, glyph, Vector3(-0.81, 0.311, -0.329), Vector3(-9, 196, 0), 0.156)
		"conductor": _patch(p, glyph, Vector3(0, 0.224, -0.916), Vector3(0, 180, 0), 0.153)
		"windup": _patch(p, glyph, Vector3(0, 0.002, -0.693), Vector3(0, 180, 0), 0.143)
		"baker": _patch(p, glyph, Vector3(-0.451, 0.495, -0.764), Vector3(0, 205, 0), 0.152)


static func _patch(p: Parts, glyph: TextMesh, center: Vector3, angles: Vector3, radius: float) -> void:
	var out := Basis.from_euler(angles * PI / 180.0).z
	p.oval(THREAD, center, Vector3(radius, radius, 0.036), angles, 16)
	p.oval(CANVAS, center + out * 0.021, Vector3(radius * 0.891, radius * 0.891, 0.033), angles, 16)
	_letter(p, glyph, center + out * 0.059, angles, radius * 1.135)


static func _letter(p: Parts, glyph: TextMesh, center: Vector3, angles: Vector3, size: float) -> void:
	var bounds := glyph.get_aabb()
	var span := maxf(bounds.size.x, bounds.size.y)
	if span <= 0.0:
		return
	var axes := Basis.from_euler(angles * PI / 180.0) * (size / span)
	p.parts.append(ProcMesh.part(glyph, Transform3D(axes, center - axes * bounds.get_center()), THREAD))
