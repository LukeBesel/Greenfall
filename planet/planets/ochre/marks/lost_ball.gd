extends CleanMark
## 30%, Truck Stop OH-7: B shift's ball comes down from the tin roof, and rolls to its old spot in front of the
## goal painted on a wall of tin. The old result stays chalked up beside the keeper.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(-1.0, 31.0)       # the pitch ends outside the yard of the base
const GOAL := Vector2(3.6, 2.3)       # the painted goal, metres
const BALL_R: float = 0.34
const REST := Vector3(0, BALL_R, 6.2)  # the ball's spot, in the wall's frame
const RECORD: int = 41
const ROOF := Vector3(0, 3.29, -0.50)
const PITCH: float = 8.0
const DROP_S: float = 0.78
const RUN_M: float = 1.66
const ROLL_S: float = 1.82

var _root: Node3D


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "pitch", P.facing(self, SPOT.x, SPOT.y).translated_local(Vector3(0, 0, 3.4)), Vector2(4.3, 5.0))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(goals()), xf) as Node3D
	solid(xf, Vector3(5.2, 3.0, 0.3))
	if P.fresh(self):
		(_root.get_node("Ball") as Node3D).position = roof_ball(0.0)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if not P.fresh(self) and marks.playing_id != id:
		(_root.get_node("Ball") as Node3D).position = REST


## The roof and the ball use the same frame. The ball starts between the raised seams.
static func roof_ball(k: float) -> Vector3:
	return P.at(ROOF, Vector3(PITCH, 0, 0)) * Vector3(0.8125, BALL_R + 0.03, 1.0 - RUN_M * (1.0 - k * k))


func play() -> void:
	var ball := _root.get_node("Ball") as Node3D
	ball.position = roof_ball(0.0)
	P.arrive(self, _root.global_transform, Vector2(3.0, 1.0))
	if Settings.reduced_motion:
		ball.position = REST
		return
	if not bool(get_meta("waited", false)):
		await get_tree().create_timer(0.48).timeout
	var t := _root.create_tween()
	t.tween_method(func(k: float) -> void:
		ball.position = roof_ball(k)
		ball.rotation.x = RUN_M * k * k / BALL_R, 0.0, 1.0, ROLL_S)
	await t.finished
	# Keep the speed off the lip. Each impact loses half the vertical speed.
	var edge: Vector3 = roof_ball(1.0)
	var forward: float = 2.0 * RUN_M * cos(deg_to_rad(PITCH)) / ROLL_S
	var land := Vector3(edge.x, BALL_R, edge.z + forward * DROP_S)
	await fly(ball, edge, land, DROP_S, 0.0, false)
	for i: int in 3:
		P.sound("oc_ball", "thud", ball.global_position, 1.35, -12.0 - i * 4.0)
		var secs: float = 0.78 * pow(0.5, i)
		var next := land + Vector3(-0.18, 0, forward) * secs
		await fly(ball, land, next, secs, 9.81 * secs * secs / 8.0, false)
		land = next
	await fly(ball, land, REST, 2.0 * land.distance_to(REST) / forward, 0.0, true)


## Retain any old chalk tally without starting a scoring session.
func goals() -> int:
	return int(state().get("goals", 0))


func fly(ball: Node3D, a: Vector3, b: Vector3, secs: float, high: float, rolling: bool) -> void:
	var t: Tween = _root.create_tween()
	var turn: Vector3 = Vector3.UP.cross(b - a)
	var axis: Vector3 = turn.normalized()
	var last: Array[float] = [0.0]
	t.tween_method(func(k: float) -> void:
		var f: float = k * (2.0 - k) if rolling else k
		ball.position = arc(a, b, f, high)
		ball.rotate(axis, (f - last[0]) * turn.length() / BALL_R)
		last[0] = f, 0.0, 1.0, secs)
	await t.finished


static func arc(a: Vector3, b: Vector3, k: float, high: float) -> Vector3:
	var p: Vector3 = a.lerp(b, k)
	if a.y > b.y:
		var drop: float = 2.0 * RUN_M * sin(deg_to_rad(PITCH)) * DROP_S / ROLL_S
		p.y = a.y - drop * k - (a.y - b.y - drop) * k * k
	return p + Vector3.UP * 4.0 * high * k * (1.0 - k)


static func _awning(b: KitMesh.Builder) -> void:
	var plane := P.at(ROOF, Vector3(PITCH, 0, 0))
	for i: int in 8:
		var x: float = (i - 3.5) * 0.65
		var key: String = ["paint:#887d68", "paint:#8d9089", "paint:#a07a5c"][i % 3]
		b.box(key, Vector3(0.65, 0.06, 2.0), plane * P.at(Vector3(x, 0, 0)), 0.008)
		for ridge: float in [-0.325, 0.0]:
			b.box("dark_steel", Vector3(0.026, 0.032, 1.99), plane * P.at(Vector3(x + ridge, 0.04, 0)), 0.006)
	for z: float in [-0.82, 0.82]:
		b.box(P.TIMBER, Vector3(5.2, 0.11, 0.12), plane * P.at(Vector3(0, -0.085, z)), 0.01)
	for x: float in [-2.3, 0.0, 2.3]:
		b.box(P.TIMBER, Vector3(0.14, 0.12, 2.0), plane * P.at(Vector3(x, -0.19, 0)), 0.01)
		b.rod("dark_steel", Vector3(x, 2.25, -0.12), plane * Vector3(x, -0.2, -0.88), 0.045, 6)


static func show_score(root: Node3D, n: int) -> void:
	P.set_text(root.get_node("Mine") as Label3D, TranslationServer.translate("LUMI %d") % n, 0.34, 1.7)


static func model(score: int) -> Node3D:
	var root := Node3D.new()
	root.add_child(P.kit(72, _awning))
	var w: float = 5.2
	var h: float = 3.1
	root.add_child(P.kit(71, func(b: KitMesh.Builder) -> void:
		for k: int in 8:  # sheets of tin on rails, no two the same height
			b.box("paint:#8f8a7e" if k % 3 == 0 else ("paint:#a07a5c" if k % 3 == 1 else "paint:#7f8783"), Vector3(w / 8.0 + 0.03, h - 0.1 * ((k * 5) % 3), 0.06 + 0.012 * (k % 2)), P.at(Vector3((k - 3.5) * w / 8.0, h * 0.5 - 0.05 * ((k * 5) % 3), 0), Vector3(0, 0, 0.4 * (k % 3 - 1))), 0.01)
			for y: float in [0.45, 1.6, 2.55]:
				b.add("dark_steel", KitMesh.bolt(0.03, 0.03), P.at(Vector3((k - 3.5) * w / 8.0 + 0.2, y, 0.04), Vector3(90, 0, 0)))
		for sx: float in [-2.3, 0.0, 2.3]:
			b.box(P.TIMBER, Vector3(0.14, h + 0.6, 0.14), P.at(Vector3(sx, h * 0.5 - 0.3, -0.12)), 0.02)
			b.rod(P.TIMBER, Vector3(sx, h * 0.75, -0.15), Vector3(sx, -0.2, -1.5), 0.05, 6)
		# A tyre at each side to sit on.
		for sx: float in [-1.0, 1.0]:
			b.add("rubber", KitMesh.lathe(PackedVector3Array([Vector3(0.3, 0, 0), Vector3(0.52, 0, 0), Vector3(0.6, 0.08, 0), Vector3(0.6, 0.26, 0), Vector3(0.52, 0.34, 0), Vector3(0.3, 0.34, 0), Vector3(0.3, 0, 0)]), 20), P.at(Vector3(sx * 3.5, 0, 1.6 + sx * 0.3)))))
	var white := Color(0.94, 0.92, 0.86)
	var g: Vector2 = GOAL
	root.add_child(P.strokes_node([[Vector2(-g.x * 0.5, 0.05), Vector2(-g.x * 0.5, g.y)], [Vector2(-g.x * 0.5 - 0.05, g.y), Vector2(g.x * 0.5 + 0.05, g.y)], [Vector2(g.x * 0.5, g.y), Vector2(g.x * 0.5, 0.05)]],
		0.12, white, P.at(Vector3(0, 0, 0.05))))
	# The keeper: chalk, a hard hat, arms wide.
	var man: Array = [[Vector2(0, 1.32), Vector2(0, 0.72)], [Vector2(-0.02, 1.2), Vector2(-0.62, 1.5)], [Vector2(0.02, 1.2), Vector2(0.64, 1.42)], [Vector2(0, 0.74), Vector2(-0.26, 0.12)], [Vector2(0, 0.74), Vector2(0.3, 0.14)],
		[Vector2(-0.26, 0.12), Vector2(-0.4, 0.12)], [Vector2(0.3, 0.14), Vector2(0.44, 0.14)]]
	for k: int in 10:
		var a: float = TAU * k / 10.0
		var a2: float = TAU * (k + 1.1) / 10.0
		man.append([Vector2(cos(a), sin(a)) * 0.17 + Vector2(0, 1.5), Vector2(cos(a2), sin(a2)) * 0.17 + Vector2(0, 1.5)])
	man.append([Vector2(-0.06, 1.45), Vector2(0.07, 1.44)])
	for p: Vector2 in [Vector2(-0.62, 1.5), Vector2(0.64, 1.42)]:
		for a: float in [0.4, 1.2, 2.0, 2.8]:
			man.append([p, p + Vector2(cos(a), sin(a)) * 0.13])
	root.add_child(P.strokes_node(man, 0.07, white, P.at(Vector3(0, 0, 0.052))))
	root.add_child(P.strokes_node([[Vector2(-0.24, 1.58), Vector2(0.24, 1.58)], [Vector2(-0.15, 1.63), Vector2(0.15, 1.63)], [Vector2(-0.12, 1.69), Vector2(0.12, 1.69)]], 0.07, Color(0.95, 0.65, 0.12), P.at(Vector3(0, 0, 0.055))))
	P.letters(root, TranslationServer.translate("B SHIFT %d") % RECORD, P.at(Vector3(-1.2, 2.64, 0.055), Vector3(0, 0, 1)), 0.34, white, 1.7, true, P.hand())
	if score > 0:
		var mine: Label3D = P.letters(root, "", P.at(Vector3(1.2, 2.64, 0.055), Vector3(0, 0, -1)), 0.34, Color(0.98, 0.72, 0.25), 1.7, true, P.hand())
		mine.name = "Mine"
		show_score(root, score)
	var ball := MeshInstance3D.new()
	ball.name = "Ball"
	ball.mesh = _ball()
	var m: StandardMaterial3D = P.plain(Color.WHITE, 0.75)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	ball.material_override = m
	ball.position = REST
	root.add_child(ball)
	return root


## A leather ball in red and cream, scuffed: twelve patches, each point in the colour of the patch it is nearest to.
static func _ball() -> ArrayMesh:
	var g: float = (1.0 + sqrt(5.0)) * 0.5
	var mid: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-g, g]:
			mid.append_array([Vector3(0, a, b).normalized(), Vector3(a, b, 0).normalized(), Vector3(b, 0, a).normalized()])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 30 if Settings.quality == Settings.Quality.LOW else 60
	var rows: int = n >> 1  # half as many latitude bands as meridians
	for i: int in n:
		for j: int in rows:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var a: float = TAU * (i + q.x) / n
				var e: float = PI * (j + q.y) / rows
				var d := Vector3(sin(e) * cos(a), cos(e), sin(e) * sin(a))
				var best: float = -1.0
				for c: Vector3 in mid:
					best = maxf(best, d.dot(c))
				st.set_color(Color(0.66, 0.16, 0.1) if best > 0.925 else (Color(0.3, 0.22, 0.16) if best > 0.9 else Color(0.86, 0.78, 0.62)))
				st.set_normal(d)
				st.add_vertex(d * BALL_R)
	return st.commit()


static func bench(_what: String) -> Array[Node3D]:
	return [model(0)]
