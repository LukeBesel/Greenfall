extends CleanMark
## 3%, the depot: the shift whistle has steam again. Lumi pulls the chain. Sam's note says it sounds like a duck.
## It does. After DUCK_AFTER pulls somebody has put a rubber duck on it.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(-9.0, 19.5)
const DUCK_AFTER: int = 5
const TOP_Y: float = 3.75

var _root: Node3D
var _busy: bool = false


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "whistle", P.facing(self, SPOT.x, SPOT.y), Vector2(2.4, 3.4))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(pulls() >= DUCK_AFTER), xf) as Node3D
	solid(xf, Vector3(0.9, 3.0, 0.9))
	use_at(xf.translated_local(Vector3(0.55, 0.8, 0.7)), _words, pull, 3.0)
	_busy = P.fresh(self)  # no steam yet
	if _busy:
		(_root.get_node("Needle") as Node3D).rotation.z = 2.2


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _root.global_transform, Vector2(1.2, 1.2))
	_busy = true
	var needle: Node3D = _root.get_node("Needle")
	needle.rotation.z = 2.2
	P.sound("oc_steam_up", "steam", _root.global_position, 1.3, -14.0)
	var t: Tween = _root.create_tween()
	t.tween_property(needle, "rotation:z", -0.9, 2.2).set_trans(Tween.TRANS_SINE)
	t.tween_property(needle, "rotation:z", -0.6, 0.5).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		_puff(0.4)
		_busy = false)
	await t.finished


func pulls() -> int:
	return int(state().get("pulls", 0))


func _words() -> String:
	return "" if _busy else tr("%s   pull the whistle") % Settings.glyph("interact")


func pull() -> void:
	if _busy or _root == null:
		return
	_busy = true
	state()["pulls"] = pulls() + 1
	var n: int = pulls()
	var chain: Node3D = _root.get_node("Chain")
	var t: Tween = _root.create_tween()
	t.tween_property(chain, "position:y", -0.22, 0.22).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(_quack.bind(0.0))
	t.tween_interval(0.35)
	t.tween_property(chain, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK)
	t.tween_interval(0.35)
	t.tween_callback(_quack.bind(-13.0))  # the far wall of the pit answers
	t.tween_interval(0.9)
	t.tween_callback(func() -> void:
		_busy = false
		_after(n))


func _quack(db: float) -> void:
	var up: Vector3 = _root.to_global(Vector3(0, TOP_Y, 0))
	if db > -1.0:
		_puff(1.0)
		P.sound("oc_whistle_steam", "steam", up, 1.0, -12.0)
	P.sound("oc_duck_whistle", "rubber_duck", up, 0.55, -2.0 + db)


func _after(n: int) -> void:
	match n:
		1: chat([{"lumi": tr("It sounds like a duck.")}])
		2: chat([{"juno": tr("The echo does too.")}])
		DUCK_AFTER:
			_show_duck(_root)
			chat([{"lumi": tr("I could do this all shift.")}])
		42: chat([{"juno": tr("Forty-two. The whole pit knows it is lunch, Lumi.")}])


func _puff(amount: float) -> void:
	var s: CPUParticles3D = _root.get_node("Steam")
	s.amount = int(22.0 * amount)
	s.restart()


static func model(duck: bool) -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(31, func(b: KitMesh.Builder) -> void:
		b.box("concrete", Vector3(1.2, 0.5, 1.2), P.at(Vector3(0, 0.0, 0)), 0.06)
		# The little boiler: riveted drum, domed head, gauge, a valve wheel at the side.
		b.add("paint:#7e2f25", KitMesh.lathe(PackedVector3Array([Vector3(0.42, 0, 0), Vector3(0.42, 0.06, 0), Vector3(0.38, 0.07, 0), Vector3(0.38, 1.1, 0), Vector3(0.42, 1.11, 0), Vector3(0.42, 1.17, 0), Vector3(0.36, 1.2, 0), Vector3(0.24, 1.34, 0), Vector3(0.09, 1.4, 0), Vector3(0, 1.4, 0)]), 22), P.at(Vector3(0, 0.25, 0)))
		for k: int in 14:
			var a: float = TAU * k / 14.0
			b.add("dark_steel", KitMesh.bolt(0.022, 0.02), P.at(Vector3(cos(a) * 0.4, 1.42, sin(a) * 0.4)))
		b.cyl("paint:#e9e2d0", 0.17, 0.05, P.at(Vector3(0, 1.12, 0.36), Vector3(90, 0, 0)), 0.01, 18)
		b.add("paint:#b98a3c", KitMesh.lathe(PackedVector3Array([Vector3(0.165, 0, 0), Vector3(0.2, 0, 0), Vector3(0.2, 0.07, 0), Vector3(0.165, 0.07, 0)]), 18), P.at(Vector3(0, 1.12, 0.36), Vector3(90, 0, 0)))
		b.rod("steel", Vector3(-0.36, 0.7, 0), Vector3(-0.58, 0.7, 0), 0.03, 6)
		b.add("paint:#2f7f7c", KitMesh.lathe(PackedVector3Array([Vector3(0.12, -0.02, 0), Vector3(0.15, 0, 0), Vector3(0.12, 0.02, 0), Vector3(0.1, 0, 0), Vector3(0.12, -0.02, 0)]), 14), P.at(Vector3(-0.58, 0.7, 0), Vector3(0, 0, 90)))
		# The standpipe and the whistle: a brass bell over a bowl with a slot between, a lever to pull.
		b.cyl("paint:#b98a3c", 0.055, 1.3, P.at(Vector3(0, 1.6, 0)), 0.01, 12)
		for y: float in [1.72, 2.72]:
			b.cyl("paint:#8d6526", 0.095, 0.07, P.at(Vector3(0, y, 0)), 0.015, 8)
		b.add("paint:#c79a48", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.15, 0.09, 0), Vector3(0.15, 0.14, 0), Vector3(0.05, 0.14, 0), Vector3(0.05, 0.22, 0), Vector3(0.11, 0.22, 0), Vector3(0.155, 0.23, 0), Vector3(0.155, 0.72, 0), Vector3(0.12, 0.8, 0), Vector3(0.03, 0.83, 0), Vector3(0.03, 0.88, 0), Vector3(0, 0.9, 0)]), 20), P.at(Vector3(0, 2.86, 0)))
		b.rod("steel", Vector3(-0.1, 2.8, 0), Vector3(0.62, 2.86, 0.12), 0.022, 6)
		for k: int in 2:  # stays, so it never sways
			b.rod("dark_steel", Vector3(0, 2.6, 0), Vector3(-0.5 + k, 0.2, -0.5), 0.018, 5)))
	for k: int in 7:
		var a: float = lerpf(2.2, -2.2, k / 6.0) + PI * 0.5
		root.add_child(P.strokes_node([[Vector2(cos(a), sin(a)) * 0.11, Vector2(cos(a), sin(a)) * 0.145]], 0.014, P.INK if k < 5 else Color(0.8, 0.1, 0.06), P.at(Vector3(0, 1.12, 0.416))))
	var needle: MeshInstance3D = P.strokes_node([[Vector2(0, -0.03), Vector2(0, 0.12)]], 0.02, P.INK, P.at(Vector3(0, 1.12, 0.42)))
	needle.name = "Needle"
	needle.rotation.z = -0.6
	root.add_child(needle)
	var chain := P.kit(32, func(b: KitMesh.Builder) -> void:
		for k: int in 13:
			b.box("dark_steel", Vector3(0.05, 0.09, 0.016), P.at(Vector3(0.62, 2.82 - k * 0.083, 0.12), Vector3(0, 90.0 * (k % 2), 0)), 0.008)
		b.cyl(P.TIMBER, 0.035, 0.3, P.at(Vector3(0.47, 1.72, 0.12), Vector3(0, 0, -90)), 0.012, 10))
	chain.name = "Chain"
	root.add_child(chain)
	root.add_child(P.kit(33, func(b: KitMesh.Builder) -> void:
		b.box("paint:#e9e2d0", Vector3(1.24, 0.5, 0.05), P.at(Vector3(0, 2.2, 0.1)), 0.02)))
	P.letters(root, TranslationServer.translate("SHIFT WHISTLE"), P.at(Vector3(0, 2.3, 0.13)), 0.2, P.INK, 1.1)
	P.letters(root, TranslationServer.translate("one pull is enough"), P.at(Vector3(0, 2.1, 0.13)), 0.15, P.INK, 1.0, true, P.hand())
	root.add_child(_steam())
	if duck:
		_show_duck(root)
	return root


static func _show_duck(root: Node3D) -> void:
	if root.has_node("Duck"):
		return
	var d: MeshInstance3D = EggProps.model("rubber_duck_toy", Vector3(0, 3.7, 0), 0.0, 1.7)
	d.name = "Duck"
	root.add_child(d)


static func _steam() -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.name = "Steam"
	s.position = Vector3(0, 3.08, 0)
	s.emitting = false
	s.one_shot = true
	s.amount = 22
	s.lifetime = 1.5
	s.explosiveness = 0.35
	s.local_coords = true
	s.direction = Vector3(0, 0.5, 1)
	s.spread = 50.0
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.6
	s.gravity = Vector3(0, 0.9, 0)
	s.damping_min = 0.8
	s.damping_max = 1.4
	s.scale_amount_min = 0.5
	s.scale_amount_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1))
	s.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 0.98, 0.94, 0.5))
	fade.set_color(1, Color(1, 0.97, 0.92, 0.0))
	s.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = g
	m.albedo_texture = soft
	q.material = m
	s.mesh = q
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


static func bench(_what: String) -> Array[Node3D]:
	return [model(false), model(true)]
