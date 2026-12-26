extends CleanMark
## 30%, Truck Stop OH-7: B shift's ball comes down from the diner roof, and rolls to its old spot in front of the
## goal painted on a wall of tin. Lumi kicks it. It always comes back. The score is still up; his is kept beside it.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const SPOT := Vector2(-1.0, 31.0)       # the pitch ends outside the yard of the base
const GOAL := Vector2(3.6, 2.3)       # the painted goal, metres
const BALL_R: float = 0.34
const REST := Vector3(0, BALL_R, 6.2)  # the ball's spot, in the wall's frame
const RECORD: int = 41
## Where the kicks go (x, y on the wall), in turn. The keeper stands in the middle and gets every fifth.
const SHOTS: Array[Vector2] = [Vector2(-1.25, 1.55), Vector2(1.2, 0.7), Vector2(1.35, 1.8), Vector2(0.05, 1.05), Vector2(-1.3, 0.55)]
const SAVED: int = 3

var _root: Node3D
var _busy: bool = false


func stand_point() -> Variant:
	return P.spot(self, SPOT)


func plan() -> void:
	P.clear_ground(self, "pitch", P.facing(self, SPOT.x, SPOT.y).translated_local(Vector3(0, 0, 3.4)), Vector2(3.0, 5.0))


func stand() -> void:
	var xf: Transform3D = P.facing(self, SPOT.x, SPOT.y)
	_root = put(model(goals()), xf) as Node3D
	solid(xf, Vector3(5.2, 3.0, 0.3))
	use_at(xf.translated_local(REST), _words, kick, 2.6)
	_busy = P.fresh(self)
	(_root.get_node("Ball") as Node3D).visible = not _busy  # still up on the roof


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _root.global_transform, Vector2(3.0, 1.0))
	_busy = true
	var ball: Node3D = _root.get_node("Ball")
	var from := Vector3(3.4, 5.2, 9.5)
	ball.position = from
	ball.visible = true
	await fly(ball, from, Vector3(1.6, BALL_R, 7.6), 1.1, 2.6, 0.75)
	await fly(ball, Vector3(1.6, BALL_R, 7.6), REST, 1.6, 0.5, 0.0)
	_busy = false


func goals() -> int:
	return int(state().get("goals", 0))


func _words() -> String:
	return "" if _busy else tr("%s   kick it") % "E"


func kick() -> void:
	if _busy or _root == null:
		return
	_busy = true
	var n: int = int(state().get("kicks", 0))
	state()["kicks"] = n + 1
	var k: int = n % SHOTS.size()
	var hit := Vector3(SHOTS[k].x, SHOTS[k].y, 0.12 + BALL_R)
	var ball: Node3D = _root.get_node("Ball")
	P.sound("oc_ball_kick", "thunk", ball.global_position, 1.5, -6.0)
	await fly(ball, REST, hit, 0.5, 0.35, 0.0)
	if not is_instance_valid(ball):
		return
	P.sound("oc_ball_tin", "clunk", ball.global_position, 1.25, -5.0)
	P.dust(ball.global_position, 0.3)
	if k != SAVED:
		state()["goals"] = goals() + 1
		show_score(_root, goals())
	await fly(ball, hit, REST, 1.7, 0.6, 0.35)
	if not is_instance_valid(ball):
		return
	_busy = false
	if n == 0:
		chat([{"juno": tr("He has not let one in for years. Do that again.")}])
	elif n == SAVED:
		chat([{"lumi": tr("Good keeper.")}])
	elif k != SAVED and goals() == RECORD + 1:
		chat([{"juno": tr("Forty-two. That is the pit record, Lumi. The keeper took it well.")}])


## The ball from a to b in `secs`: `high` metres over the straight line, `hops` more bounces of falling height
## on the way (0..1). The wall's frame.
func fly(ball: Node3D, a: Vector3, b: Vector3, secs: float, high: float, hops: float) -> void:
	var t: Tween = _root.create_tween()
	var axis: Vector3 = (b - a).cross(Vector3.UP)
	axis = -axis.normalized() if axis.length() > 0.01 else Vector3.RIGHT
	var last: Array[float] = [0.0]
	t.tween_method(func(k: float) -> void:
		ball.position = arc(a, b, k, high, hops)
		ball.rotate(axis, (k - last[0]) * a.distance_to(b) / BALL_R)
		last[0] = k, 0.0, 1.0, secs)
	await t.finished


static func arc(a: Vector3, b: Vector3, k: float, high: float, hops: float) -> Vector3:
	if hops <= 0.0:
		var p: Vector3 = a.lerp(b, 1.0 - pow(1.0 - k, 1.6))
		return p + Vector3(0, sin(k * PI) * high * (1.0 if a.y != b.y else 0.0), 0)
	var flat: Vector3 = a.lerp(b, 1.0 - pow(1.0 - k, 1.5))
	var first: float = 0.38
	if k < first:
		var f: float = k / first
		flat.y = lerpf(a.y, b.y, f * f) + sin(f * PI) * high * 0.4
	else:
		var f: float = (k - first) / (1.0 - first)
		flat.y = b.y + absf(sin(f * PI * 3.0)) * high * hops * pow(1.0 - f, 1.5) * 1.6
	return flat


static func show_score(root: Node3D, n: int) -> void:
	P.set_text(root.get_node("Mine") as Label3D, TranslationServer.translate("LUMI %d") % n, 0.34, 1.7)


static func model(score: int) -> Node3D:
	var root := Node3D.new()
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
	var n: int = 60
	for i: int in n:
		for j: int in 30:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var a: float = TAU * (i + q.x) / n
				var e: float = PI * (j + q.y) / 30.0
				var d := Vector3(sin(e) * cos(a), cos(e), sin(e) * sin(a))
				var best: float = -1.0
				for c: Vector3 in mid:
					best = maxf(best, d.dot(c))
				st.set_color(Color(0.66, 0.16, 0.1) if best > 0.925 else (Color(0.3, 0.22, 0.16) if best > 0.9 else Color(0.86, 0.78, 0.62)))
				st.set_normal(d)
				st.add_vertex(d * BALL_R)
	return st.commit()


static func bench(_what: String) -> Array[Node3D]:
	return [model(7)]
