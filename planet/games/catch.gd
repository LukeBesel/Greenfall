extends "res://planet/games/yard_game.gd"
## Gull Drop: three gulls circle over the yard and let go of the trash they picked up. Lumi wears a basket and
## glides under it; a shadow on the ground shows where each piece will come down. One point a piece, three for
## a rubber duck, which falls faster. What he misses vanishes: none of it is litter, none comes out of his chest.

const YardProps := preload("res://planet/games/yard_props.gd")
const Birds := preload("res://planet/planets/tidewell/tide_band_props.gd")
const JUNK: Array = ["can_rusted", "dirty_football", "plastic_bottle_gallon", "rubber_boots", "oil_tin", "bleach_bottle"]
const DUCK: String = "rubber_duck_toy"
const DUCK_EVERY: int = 6
const MIDDLE_M: float = 6.0
const WIDE_M: float = 4.4        # so far from the middle the gulls let go
const GULLS_M: float = 9.0
const BASKET_M: float = 1.55     # its foot over Lumi's, on his head
const CATCH_M: float = 1.05
const IN_BASKET: int = 5

var _gulls: Array[Dictionary] = []
var _falls: Array[Dictionary] = []   # {node, at: up direction, t, s, duck, shade}
var _left: int = 0
var _come: int = 0
var _wait: float = 2.0
var _t: float = 0.0
var _basket: Node3D
var _kept: Array[Node3D] = []


func begin() -> void:
	_left = int(def["drops"])
	for i: int in 3:
		var bird: MultiMeshInstance3D = Birds.gull(true)
		add_child(bird)
		bird.scale = Vector3.ONE * 1.5
		_gulls.append({"node": bird, "a": TAU * i / 3.0, "r": 3.0 + i * 0.9, "w": 0.55 - i * 0.07})
	_basket = YardProps.basket(1)
	for l: Node in _basket.find_children("*", "Label3D", true, false):
		l.queue_free()
	add_child(_basket)
	_basket.scale = Vector3.ONE * 0.85
	to_line(-MIDDLE_M, -0.42, 9.5)
	games.hud.note(tr("Glide to where the shadow is and catch it in your basket"), 4.5)
	_show()
	_fly_gulls(0.0)


func room_m() -> float:
	return 15.0


func _show() -> void:
	var won: bool = YardGames.won(def["id"])
	games.hud.show_points(points, tr("Still to fall: %d") % _left, (tr("Master: %d points") if won else tr("To win: %d points")) % int(def["master"] if won else def["pass"]))


func _fly_gulls(delta: float) -> void:
	_t += delta
	for g: Dictionary in _gulls:
		g["a"] = float(g["a"]) + float(g["w"]) * delta
		var a: float = g["a"]
		var r: float = float(g["r"]) * (0.8 + 0.2 * sin(a * 2.3))
		var bird: MultiMeshInstance3D = g["node"]
		stand(bird, sin(a) * r, MIDDLE_M + cos(a) * r, -a - PI * 0.5, GULLS_M + 0.5 * sin(_t * 0.9 + a))
		bird.scale = Vector3.ONE * 1.5
		bird.multimesh.set_instance_custom_data(0, Color(fmod(_t * 9.0 + a, TAU), clampf(0.5 + sin(_t * 0.8 + a * 2.0), 0.0, 1.0), Birds.Shore.GULL_POSE, 0))


## From the slow first ones to the quick last ones.
func _pace(key: String) -> float:
	return lerpf(float(def[key][0]), float(def[key][1]), clampf(1.0 - _left / float(def["drops"]), 0.0, 1.0))


func _drop() -> void:
	_come += 1
	_left -= 1
	var duck: bool = _come % DUCK_EVERY == 0
	var g: Dictionary = _gulls[_come % _gulls.size()]
	var piece := _piece(DUCK if duck else str(JUNK.pick_random()))
	add_child(piece)
	piece.global_position = (g["node"] as Node3D).global_position
	var shade := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.55
	disc.bottom_radius = 0.55
	disc.height = 0.012
	disc.radial_segments = 28
	disc.rings = 0
	shade.mesh = disc
	var mat := StandardMaterial3D.new()  # as the aiming arc's mark, in a dark tone
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.03, 0.07, 0.09, 0.62)
	mat.disable_receive_shadows = true
	mat.render_priority = 18
	shade.material_override = mat
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.set_meta("no_collide", true)
	add_child(shade)
	var rim := MeshInstance3D.new()  # a light edge, so it is seen on any ground
	var edge := TorusMesh.new()
	edge.inner_radius = 0.55
	edge.outer_radius = 0.66
	edge.rings = 28
	edge.ring_segments = 6
	rim.mesh = edge
	var cream: StandardMaterial3D = mat.duplicate()
	cream.albedo_color = Color(1.0, 0.96, 0.84, 0.85)
	rim.material_override = cream
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.set_meta("no_collide", true)
	shade.add_child(rim)
	var up: Vector3 = piece.global_position.normalized()
	shade.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, (-line.basis.z).slide(up).normalized()), games.so.globe.terrain.ground(up) + up * 0.3)  # over the shallows too
	_falls.append({"node": piece, "up": up, "from": piece.global_position.length(), "t": 0.0, "s": _pace("fall_s") * (0.8 if duck else 1.0), "duck": duck, "shade": shade})
	if _come % 4 == 1:
		Audio.play("whoosh", 1.5, -16.0)
	_show()


static func _piece(model: String) -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = AssetLib.model_mesh(model)
	var box: AABB = m.mesh.get_aabb()
	var k: float = 0.62 / maxf(box.get_longest_axis_size(), 0.01)
	m.scale = Vector3.ONE * k
	m.position = -box.get_center() * k
	m.set_meta("no_collide", true)
	root.add_child(m)
	return root


func tick(delta: float) -> void:
	_fly_gulls(delta)
	var p: Patch = lumi()
	_basket.global_transform = Transform3D(p.global_basis.orthonormalized().scaled(Vector3.ONE * 0.85), p.global_position + p.up() * BASKET_M)
	_wait -= delta
	if _wait <= 0.0 and _left > 0:
		_drop()
		_wait = _pace("gap_s")
	for f: Dictionary in _falls.duplicate():
		_fall(f, delta)
	if _left <= 0 and _falls.is_empty():
		done = true


func _fall(f: Dictionary, delta: float) -> void:
	f["t"] = float(f["t"]) + delta
	var k: float = float(f["t"]) / float(f["s"])
	var piece: Node3D = f["node"]
	var up: Vector3 = f["up"]
	var foot: float = (f["shade"] as Node3D).global_position.length()
	piece.global_position = up * lerpf(float(f["from"]), foot, k * (0.35 + 0.65 * k))  # it gathers speed
	piece.rotate_object_local(Vector3(0.6, 0.3, 0.74).normalized(), delta * 3.0)
	(f["shade"] as Node3D).scale = Vector3(1, 1, 1) * lerpf(0.45, 1.0, clampf(k, 0.0, 1.0))
	var over: Vector3 = piece.global_position - lumi().global_position
	var high: float = over.dot(lumi().up())
	if high < BASKET_M + 0.55 and high > BASKET_M - 0.5 and over.slide(lumi().up()).length() < CATCH_M:
		_caught(f)
	elif k >= 1.0:
		Vfx.burst("puff", piece.global_position, Color(0.85, 0.85, 0.82, 0.5), 0.7)
		Audio.play("clunk", 0.9, -15.0)
		piece.queue_free()
		_forget(f)


func _forget(f: Dictionary) -> void:
	(f["shade"] as Node3D).queue_free()
	_falls.erase(f)


func _caught(f: Dictionary) -> void:
	var n: int = 3 if f["duck"] else 1
	points += n
	say_points(_basket.global_position + lumi().up() * 1.1, n)
	Audio.play("coin", 1.1, -10.0)
	var piece: Node3D = f["node"]
	piece.reparent(_basket)
	piece.position = Vector3(randf_range(-0.2, 0.2), 0.34, randf_range(-0.2, 0.2))
	_kept.append(piece)
	if _kept.size() > IN_BASKET:
		_kept.pop_front().queue_free()
	_forget(f)
	_show()
