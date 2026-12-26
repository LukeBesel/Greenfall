extends CleanMark
## 20%, Mirror Field: the miners' sundial stands up again. Ochre has two suns, so it has two shadows and two
## hands, and lunch is painted on it twice. Both hands really follow the suns.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(0.0, 54.5)  # beyond all three evening clearings
const R: float = 3.1
const POLE_M: float = 2.7

var _root: Node3D
var _suns: Array[DirectionalLight3D] = []
var _spread: float = 1.0   # 0: both hands lie together, 1: each where its sun puts it


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "dial", P.facing(self, SPOT.x, SPOT.y), Vector2(4.6, 4.6))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(), xf) as Node3D
	solid(xf, Vector3(0.5, POLE_M, 0.5))
	_spread = 1.0
	_suns.clear()
	_find_suns()
	_hands()
	if P.fresh(self):
		_before()


## The pole lies over, and there is no time at all.
func _before() -> void:
	_spread = 0.0
	(_root.get_node("Pole") as Node3D).rotation = Vector3(0, 0, 1.25)
	(_root.get_node("HandA") as Node3D).visible = false
	(_root.get_node("HandB") as Node3D).visible = false


func play() -> void:
	P.arrive(self, _root.global_transform, Vector2(3.2, 3.2))
	_before()
	var pole: Node3D = _root.get_node("Pole")
	P.sound("oc_dial_up", "servo", _root.global_position, 0.6, -10.0)
	var t: Tween = _root.create_tween()
	t.tween_property(pole, "rotation:z", 0.0, 2.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_callback(func() -> void:
		P.sound("oc_dial_set", "clunk", _root.global_position, 0.8, -8.0)
		P.dust(_root.to_global(Vector3(0, 0.2, 0)), 0.5)
		_hands())
	t.tween_interval(0.5)
	t.tween_method(func(k: float) -> void:
		_spread = k
		_hands(), 0.001, 1.0, 2.4).set_trans(Tween.TRANS_SINE)
	await t.finished


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if _root != null and _spread >= 1.0:
		_hands()


## The two brightest suns of this world, the brighter first.
func _find_suns() -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector if world != null else null
	if sky != null:
		for l: DirectionalLight3D in [sky.sun, sky.companion]:
			if is_instance_valid(l):
				_suns.append(l)


func _hands() -> void:
	var ways: Array[Vector3] = []
	for l: DirectionalLight3D in _suns:
		ways.append(_root.global_basis.inverse() * l.global_basis.z if is_instance_valid(l) and l.visible else Vector3.DOWN)
	while ways.size() < 2:
		ways.append(Vector3.DOWN)
	ways[1] = ways[0].slerp(ways[1], _spread) if ways[0].dot(ways[1]) > -0.9 else ways[1]
	set_hand(_root.get_node("HandA") as Node3D, ways[0])
	set_hand(_root.get_node("HandB") as Node3D, ways[1])


## Lays a hand where the pole's shadow falls. `sun`: the way to it, in the dial's frame.
static func set_hand(hand: Node3D, sun: Vector3) -> void:
	hand.visible = sun.y > 0.05
	if not hand.visible:
		return
	var flat := Vector2(-sun.x, -sun.z)
	var length: float = clampf(flat.length() / sun.y * POLE_M, 0.7, R - 0.45)
	if flat.length() > 0.02:
		hand.rotation.y = atan2(flat.x, flat.y)
	hand.scale = Vector3(1, 1, length)


static func model() -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(51, func(b: KitMesh.Builder) -> void:
		b.cyl("concrete", R + 0.18, 0.5, P.at(Vector3(0, -0.42, 0)), 0.04, 40)
		b.add("paint:#d9cdb2", KitMesh.lathe(PackedVector3Array([Vector3(R, 0.05, 0), Vector3(R, 0.1, 0), Vector3(R - 0.06, 0.11, 0), Vector3(0.55, 0.115, 0), Vector3(0, 0.115, 0)]), 40))
		b.add("paint:#2f7f7c", KitMesh.lathe(PackedVector3Array([Vector3(R - 0.32, 0.112, 0), Vector3(R - 0.32, 0.122, 0), Vector3(R - 0.38, 0.122, 0), Vector3(R - 0.38, 0.112, 0)]), 40))
		b.cyl("paint:#7e2f25", 0.42, 0.14, P.at(Vector3(0, 0.08, 0)), 0.03, 20)
		# The hours are what the miners had: twelve stones, one of them a lump of slag glass.
		for k: int in 12:
			var a: float = TAU * k / 12.0
			var s: float = 0.5 if k % 3 == 0 else 0.34
			OchreHinterProps._stone(b, Vector3(sin(a) * (R + 0.62), -0.05, cos(a) * (R + 0.62)), s, k * 47.0, 3 + k % 5, "concrete")
			var wide: float = 0.1 if k % 3 == 0 else 0.055
			b.box("paint:#7e2f25", Vector3(wide, 0.02, 0.3), P.at(Vector3(sin(a) * (R - 0.18), 0.112, cos(a) * (R - 0.18)), Vector3(0, rad_to_deg(a), 0)), 0.004)))
	var pole: MeshInstance3D = P.kit(52, func(b: KitMesh.Builder) -> void:
		b.add("paint:#c79a48", KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0, 0), Vector3(0.2, 0.08, 0), Vector3(0.09, 0.16, 0), Vector3(0.06, 0.3, 0), Vector3(0.045, POLE_M - 0.35, 0), Vector3(0.1, POLE_M - 0.33, 0), Vector3(0.1, POLE_M - 0.28, 0), Vector3(0.05, POLE_M - 0.25, 0), Vector3(0, POLE_M, 0)]), 14))
		# Two little suns on its tip, one a size smaller.
		for s: Array in [[Vector3(-0.17, POLE_M - 0.06, 0), 0.15, 0.0], [Vector3(0.21, POLE_M - 0.13, 0), 0.1, 0.2]]:
			b.cyl("paint:#e8a92e" if s[1] > 0.12 else "paint:#c8502a", s[1], 0.05, P.at((s[0] as Vector3) + Vector3(0, 0, -0.025), Vector3(90, 0, 0)), 0.012, 16)
			for k: int in 8:
				var a: float = TAU * k / 8.0 + s[2]
				var c: Vector3 = s[0]
				b.rod("paint:#e8a92e" if s[1] > 0.12 else "paint:#c8502a", c + Vector3(cos(a), sin(a), 0) * float(s[1]) * 1.12, c + Vector3(cos(a), sin(a), 0) * float(s[1]) * 1.55, 0.016, 5))
	pole.name = "Pole"
	pole.position.y = 0.2
	root.add_child(pole)
	for h: Array in [["HandA", Color(0.17, 0.09, 0.07, 0.86), 0.2, 0.128], ["HandB", Color(0.72, 0.27, 0.1, 0.72), 0.14, 0.132]]:
		var m: StandardMaterial3D = P.plain(h[1], 1.0)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var w: float = h[2]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for p: Vector2 in [Vector2(-w * 0.3, 0.12), Vector2(w * 0.3, 0.12), Vector2(w * 0.5, 0.86), Vector2(-w * 0.3, 0.12), Vector2(w * 0.5, 0.86), Vector2(-w * 0.5, 0.86),
				Vector2(-w * 1.1, 0.84), Vector2(w * 1.1, 0.84), Vector2(0, 1.0)]:
			st.add_vertex(Vector3(p.x, 0, p.y))
		var hand: MeshInstance3D = P.node(st.commit(), m, P.at(Vector3(0, h[3], 0)), false)
		hand.name = h[0]
		root.add_child(hand)
	# Lunch, and lunch: two hours of the dial, painted by two people.
	for w: Array in [[0.0, TranslationServer.translate("LUNCH"), P.INK, null, 0.5], [TAU / 6.0, TranslationServer.translate("also lunch"), Color(0.72, 0.24, 0.08), P.hand(), 0.46],
			[PI, TranslationServer.translate("START"), P.INK, null, 0.36], [-TAU / 4.0, TranslationServer.translate("HOME"), P.INK, null, 0.36]]:
		var a: float = w[0]
		var out_ := Vector3(sin(a), 0, cos(a))
		P.letters(root, w[1], Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -PI * 0.5), out_ * (R - 0.75) + Vector3(0, 0.126, 0)), w[4], w[2], 1.75, true, w[3])
	return root


static func bench(_what: String) -> Array[Node3D]:
	var n: Node3D = model()
	set_hand(n.get_node("HandA") as Node3D, Vector3(-0.5, 0.8, -0.65).normalized())
	set_hand(n.get_node("HandB") as Node3D, Vector3(-0.75, 0.7, -0.2).normalized())
	return [n]
