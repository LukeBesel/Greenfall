extends MeshInstance3D
## The water robots lift one little catch and let it tumble into their hold. All transforms
## are local to the floating hull, including during a throw. This never owns gameplay junk.

static var _scrap: ArrayMesh
static var _finish: StandardMaterial3D

var _from := Transform3D.IDENTITY
var _toward := Vector3.ZERO
var _age := -1.0
var _duration := 0.0


func _init() -> void:
	if _scrap == null:
		# A teal glass bottle, its stopper, a dented can and a strip of bent card.
		var tip := ProcMesh.xf(Vector3(0.024, 0.018, -0.022), Vector3(14, -18, 73))
		var can := ProcMesh.xf(Vector3(-0.025, -0.013, 0.022), Vector3(64, -9, 14))
		var glass := Color("#389d84")
		var tin := Color("#ded1b5")
		var parts: Array = [
			ProcMesh.part(ProcMesh.cyl(0.024, 0.028, 0.103, 7), tip, glass),
			ProcMesh.part(ProcMesh.cyl(0.025, 0.028, 0.036, 7), tip.translated_local(Vector3(0, -0.01, 0)), tin),
			ProcMesh.part(ProcMesh.cyl(0.01, 0.014, 0.034, 6), tip.translated_local(Vector3(0, 0.066, 0)), glass),
			ProcMesh.part(ProcMesh.cyl(0.013, 0.013, 0.016, 6), tip.translated_local(Vector3(0, 0.083, 0)), Color("#efb14f")),
			ProcMesh.part(ProcMesh.cyl(0.034, 0.03, 0.096, 8), can, Color("#cc4b30")),
			ProcMesh.part(ProcMesh.cyl(0.034, 0.034, 0.014, 8), can.translated_local(Vector3(0, 0.047, 0)), tin),
			ProcMesh.part(ProcMesh.box(Vector3(0.11, 0.014, 0.097)), ProcMesh.xf(Vector3(0, -0.033, 0), Vector3(-13, 25, 12)), Color("#ca9866")),
		]
		for p: Dictionary in parts:
			if p["mesh"] is CylinderMesh:
				(p["mesh"] as CylinderMesh).rings = 0
		_scrap = ProcMesh.merge(parts)
		_finish = StandardMaterial3D.new()
		_finish.vertex_color_use_as_albedo = true
		_finish.vertex_color_is_srgb = true
		_finish.metallic = 0.2
		_finish.roughness = 0.28
	name = "WetSalvage"
	mesh = _scrap
	material_override = _finish
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	scale = Vector3.ONE * 0.001  # the far proxy bakes the empty boat


func carry(mount: Transform3D, amount: float) -> void:
	_age = -1.0
	visible = amount > 0.01
	transform = mount.scaled_local(Vector3.ONE * maxf(amount, 0.001))


func release(landing: Vector3, open: bool, delta: float) -> void:
	if not visible:
		return
	if not open or Settings.reduced_motion:
		visible = false
		return
	if _age < 0.0:
		_from = transform
		_toward = landing
		_duration = sqrt(2.0 * maxf(0.02, _from.origin.y - landing.y) / 9.8)
		_age = 0.0
	_age = minf(_duration, _age + delta)
	var u := _age / _duration
	var p := _from.origin.lerp(_toward, u)
	p.y += 4.9 * _age * (_duration - _age)
	transform = Transform3D(Basis(Vector3.RIGHT, _age * 4.8) * _from.basis, p)
	visible = u < 1.0
