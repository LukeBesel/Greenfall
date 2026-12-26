extends "res://planet/planets/anvil/marks/gate_mark.gd"
## 20%, Cinder Gate: a small forge fire beside the small anvil. From now on somebody works here. Lumi pumps the bellows.

const CALM: float = 1.0
const BRIGHT: float = 2.6
const MOUTH := Vector3(0.0, 0.86, 0.05)

var _coals: Node3D
var _cold: Node3D
var _glow: ShaderMaterial
var _light: OmniLight3D
var _bellows: Node3D
var _pump: Tween


func plan() -> void:
	at = yard(7.6, 1.2, -0.75)
	claim("hearth", at, Vector2(1.7, 1.6))


func make() -> void:
	part(60, _forge)
	_coals = joint(MOUTH)
	_glow = Parts.own_glow(part(61, _embers.bind(Parts.EMBER), _coals, false))
	_cold = joint(MOUTH)
	part(62, _embers.bind(Parts.DARK), _cold, false)
	_bellows = joint(Vector3(0.78, 0.8, 0.05))
	part(63, func(b: KitMesh.Builder) -> void:
		for y: float in [0.0, 0.3]:
			b.box(Parts.TIMBER, Vector3(0.7, 0.035, 0.4), KitMesh.xf(Vector3(0.36, y * 0.5, 0), Vector3(0, 0, -8.0 if y == 0.0 else 8.0)), 0.01)
		b.box("paint:#6b3a2c", Vector3(0.6, 0.16, 0.34), KitMesh.xf(Vector3(0.36, 0.075, 0)), 0.04)
		b.box("paint:#9c6043", Vector3(0.19, 0.115, 0.012), KitMesh.xf(Vector3(0.42, 0.075, 0.172), Vector3(0, 0, 8)), 0.005)
		b.rod(Parts.TIMBER, Vector3(0.68, 0.2, 0), Vector3(1.0, 0.25, 0), 0.02, 6), _bellows)
	if not Parts.low():
		_light = Parts.lamp(Parts.FIRE, CALM, 7.0)
		put(_light, at.translated_local(MOUTH + Vector3(0, 0.35, 0.45)))
	wall(Vector3(0, 0, -0.05), Vector3(1.3, 2.0, 1.0))
	press(Vector3(0.75, 0.0, 0.9), tr("%s   pump the bellows"), _blow, 1.9)
	after()


static func _forge(b: KitMesh.Builder) -> void:
	b.box("brick", Vector3(1.2, 1.1, 0.95), KitMesh.xf(Vector3(0, 0.25, 0)), 0.02)
	b.box("dark_steel", Vector3(1.28, 0.06, 1.02), KitMesh.xf(Vector3(0, 0.82, 0)), 0.01)
	b.box("brick", Vector3(1.2, 0.75, 0.2), KitMesh.xf(Vector3(0, 1.2, -0.38)), 0.02)
	b.add(Parts.IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.72, 0, 1), Vector3(0.7, 0.08, 1), Vector3(0.2, 0.62, 0), Vector3(0.17, 0.66, 0)]), 4), Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(1.05, 1.0, 0.85)), Vector3(0, 1.5, -0.05)))
	b.cyl(Parts.IRON, 0.15, 1.35, KitMesh.xf(Vector3(0, 2.05, -0.05)), 0.01, 12)
	b.cyl(Parts.DARK, 0.2, 0.06, KitMesh.xf(Vector3(0, 3.36, -0.05)), 0.01, 12)
	b.rod("dark_steel", Vector3(0.6, 0.86, 0.05), Vector3(0.82, 0.86, 0.05), 0.05, 8)
	b.rod(Parts.IRON, Vector3(-0.75, -0.1, 0.3), Vector3(-0.62, 1.05, 0.2), 0.014, 5)  # tongs, leaning
	b.rod(Parts.IRON, Vector3(-0.8, -0.1, 0.2), Vector3(-0.62, 1.05, 0.22), 0.014, 5)


static func _embers(b: KitMesh.Builder, key: String) -> void:
	for k: int in 11:
		var r: float = 0.09 + 0.21 * float(k % 4) / 3.0
		b.add(key if k % 3 != 2 else Parts.DARK, KitMesh.pebble(k % 5), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3.ONE * (0.09 + 0.02 * (k % 3))), Vector3(cos(k * 2.4) * r * 1.3, 0.0, sin(k * 2.4) * r)))


func before() -> void:
	_coals.visible = false
	_cold.visible = true
	if _light != null:
		_light.light_energy = 0.0


func come() -> void:
	for k: int in 3:
		_squeeze()
		knock("whoosh", 0.7 + 0.1 * k, -9.0)
		await rest(0.55)
		if k == 1:
			knock("steam", 1.5, -14.0)
			_coals.visible = true
			_cold.visible = false
			_set_glow(0.15)
		if k > 0:
			sparks(MOUTH, 0.3 + 0.2 * k)
	var tw: Tween = create_tween()
	tw.tween_method(_set_glow, 0.15, BRIGHT, 0.7)
	tw.tween_method(_set_glow, BRIGHT, CALM, 1.2)
	await tw.finished


func after() -> void:
	_coals.visible = true
	_cold.visible = false
	_set_glow(CALM)


func _set_glow(v: float) -> void:
	if Settings.calm_light():
		v = minf(v, CALM)
	_glow.set_shader_parameter("energy", 1.1 * v)
	if _light != null:
		_light.light_energy = v


func _squeeze() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(_bellows, "scale:y", 0.45, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_bellows, "scale:y", 1.0, 0.3).set_trans(Tween.TRANS_SINE)


func _blow() -> void:
	used()
	if Settings.reduced_motion:
		knock("whoosh", 0.75, -8.0)
		return
	if _pump != null and _pump.is_running():
		return
	_squeeze()
	knock("whoosh", 0.75, -8.0)
	sparks(MOUTH, 0.5)
	_pump = create_tween()
	_pump.tween_method(_set_glow, CALM, BRIGHT, 0.25)
	_pump.tween_method(_set_glow, BRIGHT, CALM, 1.6)
