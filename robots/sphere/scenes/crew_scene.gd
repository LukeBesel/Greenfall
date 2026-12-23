class_name CrewScene
extends RefCounted
## One small scene among the robots near Lumi: somebody waves, two lend a hand, one naps by a lamp.
## CrewScenes casts it and steps it. A scene only shows: it never changes a robot's job, hopper, path
## to work or claims, and it may move only robots with nothing to do (CrewScenes.spare), a few metres,
## with go_near(). The moment a robot gets work the scene lets it go.

var stage: CrewScenes
var who: Array[Dictionary] = []     ## the units in it (SphereCrew's records), at least one
var t: float = 0.0                  ## seconds since it began


## Every look (CrewScenes.LOOK_S), whether or not it may be cast: a kind that waits for something to
## happen (Lumi comes home) keeps its notes in stage.memory. Must cost next to nothing.
static func watch(_stage: CrewScenes) -> void:
	pass


## Who plays, out of the robots with a body ([]: not now). Called on a scene that is not on yet, so it
## must be cheap: look at `near`, no routes and no physics rays.
func cast(_near: Array[Dictionary], _lumi: Vector3) -> Array[Dictionary]:
	return []


func begin() -> void:
	pass


## One frame. false: it is over.
func step(_delta: float) -> bool:
	return false


## Always called at the end, also when it is cut short: put away props, let go of heads and lights.
func end() -> void:
	pass


## Whether robot `u` may still be in it. A scene for robots at work says so for itself.
func holds(u: Dictionary) -> bool:
	return CrewScenes.spare(u)


## Seconds before the same scene may be cast again.
func pause_s() -> float:
	return 40.0


func body(i: int) -> SphereBot:
	return who[i]["bot"] as SphereBot


func look(i: int) -> RobotVisual:
	return body(i).visual as RobotVisual


## A free robot drives a few metres and stops there.
func go_near(i: int, p: Vector3) -> void:
	body(i).go_to_point(p)


func has_body(i: int) -> bool:
	return who[i].get("bot") != null and is_instance_valid(who[i]["bot"])


## A steady number 0..1 of robot `u`'s temper: "curious", "calm" or "brisk" (BotLife).
static func temper(u: Dictionary, what: String) -> float:
	var life: Node = (u["bot"] as Node).get_node_or_null(^"Life")
	return float(life.get(what)) if life != null else 0.5


## Turns a standing robot on the spot toward world point `p`, at most `rate` rad/s, and says how far
## (rad) it still is from facing it. let_go() or a last call stops it.
func turn_to(i: int, p: Vector3, rate: float, delta: float) -> float:
	var b: SphereBot = body(i)
	var off: float = b.heading.signed_angle_to(SphereMath.tangent_dir(p - b.global_position, b.dir, b.heading), b.dir)
	turn_by(i, off, rate, delta)
	return absf(off)


## The same by an angle (+ is to its left). It eases into the turn and out of it.
func turn_by(i: int, off: float, rate: float, delta: float) -> void:
	var b: SphereBot = body(i)
	var to: float = clampf(off * 3.0, -rate, rate) if absf(off) > 0.03 else 0.0
	b.look_turn = move_toward(b.look_turn, to, rate * 4.0 * delta)


## Whether a robot may drive to `p`, a few metres off: dry, and clear of walls the whole way. Only
## lookups in lists the crew keeps.
func open_ground(u: Dictionary, p: Vector3) -> bool:
	var crew: SphereCrew = stage.crew
	var b: SphereBot = u["bot"] as SphereBot
	var to: Vector3 = b.surface.up_at(p)
	var hint: int = int((u["rec"] as Dictionary).get("cell", 0))
	for k: float in [0.5, 1.0]:
		var d: Vector3 = b.dir.slerp(to, k).normalized()
		if crew.cells != null and crew.grid != null and crew.cells.state[crew.grid.cell_at_from(d, hint)] == 5:
			return false
		if b.swarm != null and not b.swarm.obstacles_near(d, b.body_radius + 0.25).is_empty():
			return false
	return true


## The lamp over robot `i` ("z": nothing to do) off while it plays. let_go() lights it again.
func show_badge(i: int, on: bool) -> void:
	var badge: Node3D = body(i).get_node_or_null(^"Badge") as Node3D
	if badge != null:
		badge.visible = on


## Everything a scene may have set on robot `i` back to normal. BotLife sets the head, the mood and
## the lift again by itself. A robot that has work by now keeps its way there.
func let_go(i: int) -> void:
	if not has_body(i):
		return
	var b: SphereBot = body(i)
	b.look_turn = 0.0
	show_badge(i, true)
	if CrewScenes.spare(who[i]):
		b.goal = Vector3.ZERO
		b.path.clear()
	var rv: RobotVisual = b.visual as RobotVisual
	if rv != null:
		rv.salute = 0.0
		rv.attend = Vector3.ZERO
		rv.act_work = false
