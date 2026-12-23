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


## At its end: whether it got as far as something to see. One cut short may be tried again soon.
func came_off() -> bool:
	return true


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


## Whether a robot may drive to `p`, a few metres off: dry, and clear of walls and big heaps the whole way. Only
## lookups in lists the crew keeps.
func open_ground(u: Dictionary, p: Vector3) -> bool:
	var crew: SphereCrew = stage.crew
	var b: SphereBot = u["bot"] as SphereBot
	var to: Vector3 = b.surface.up_at(p)
	var hint: int = int((u["rec"] as Dictionary).get("cell", 0))
	for k: float in [0.25, 0.5, 0.75, 1.0]:
		var d: Vector3 = b.dir.slerp(to, k).normalized()
		if crew.cells != null and crew.grid != null:
			var cell: int = crew.grid.cell_at_from(d, hint)
			if crew.cells.state[cell] == 5 or in_heap(d, cell, b.body_radius + 0.3):
				return false
		if b.swarm != null and not b.swarm.obstacles_near(d, b.body_radius + 0.4).is_empty():
			return false
	return true


## Everything a scene may have set on robot `i` back to normal. BotLife sets the head, the mood and
## the lift again by itself. A robot that has work by now keeps its way there.
func let_go(i: int) -> void:
	if not has_body(i):
		return
	var b: SphereBot = body(i)
	b.look_turn = 0.0
	up_and_doing(i, false)
	if CrewScenes.spare(who[i]):
		b.goal = Vector3.ZERO
		b.path.clear()
	var rv: RobotVisual = b.visual as RobotVisual
	if rv != null:
		rv.salute = 0.0
		rv.attend = Vector3.ZERO
		rv.act_work = false


## A free robot that may be sent a few metres: it has looked for work and found none (not the beat
## between two jobs), stands on land, and is not the one waiting for Lumi's help.
func can_stroll(u: Dictionary) -> bool:
	if not CrewScenes.spare(u) or str(u.get("idle", "")) == "" or (stage.crew != null and is_same(u, stage.crew.rescue)):
		return false
	var b: SphereBot = u["bot"] as SphereBot
	return not b.has_goal() and str(u.get("type", "")) not in SphereRobotKinds.AFLOAT and (b.crossing == null or not b.crossing.on_deck(b.dir))


## Where `p` lies seen from robot `u` looking along `way`: metres ahead, metres to its left.
static func seen_from(b: SphereBot, p: Vector3, way: Vector3) -> Vector2:
	var to: Vector3 = p - b.global_position
	return Vector2(to.dot(way), to.dot(b.dir.cross(way)))


## Whether Lumi stands where robot `i` is driving: robots don't steer round her by themselves.
func lumi_ahead(i: int) -> bool:
	var focus: Node3D = stage.crew.focus if stage.crew != null else null
	if focus == null or not is_instance_valid(focus):
		return false
	var at: Vector2 = seen_from(body(i), focus.global_position, body(i).heading)
	return at.x > -0.5 and at.x < 2.4 and absf(at.y) < 1.3


## Whether no other robot stands within a body's length of `p`.
func nobody_at(p: Vector3, me: Dictionary) -> bool:
	for u: Dictionary in stage.crew.near_units():
		if u["bot"] != null and not is_same(u, me) and (u["bot"] as Node3D).global_position.distance_squared_to(p) < 3.6:
			return false
	return true


## No "z" over a free robot while it does something in a scene. let_go() brings it back.
func up_and_doing(i: int, on: bool) -> void:
	var badge: BotBadge = body(i).get_node_or_null(^"Badge") as BotBadge
	if badge != null:
		badge.up = on


## Whether `d` lies in a trash heap or a wreck of hex `cell`, or nearer than `room` metres to it. The
## crew works its way through them; one that only strolls would stand in it to the eyes.
func in_heap(d: Vector3, cell: int, room: float) -> bool:
	var field: SphereField = stage.crew.field
	if field == null:
		return false
	var r: float = stage.crew.surface.radius
	if field._cell_landmark.has(cell):
		var wreck: Dictionary = field.landmarks[field._cell_landmark[cell]]
		if d.angle_to(wreck["pos"]) * r < float(wreck["clear"]) + room:
			return true
	if (field.hex_piles[cell] as Array).is_empty():
		return false
	var ctr: Vector3 = stage.crew.grid.centers[cell]
	var f: Basis = SphereGrid.frame(ctr)
	var at := Vector2((d - ctr).dot(f.x), (d - ctr).dot(f.z)) * r
	return (field.hex_piles[cell] as Array).any(func(p: Vector4) -> bool: return at.distance_to(Vector2(p.x, p.y)) < p.z + room)
