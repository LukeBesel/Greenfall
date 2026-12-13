extends GutTest
## CHECK-verdance-bus_depot-sleeping (issue #98): a Haul Bug drives straight through the rocket parked
## on the far pad. Measured in play at Bus Depot (site 5, asleep, yard built free, c11b84d9): the Haul
## Bug's bales lay south of the pad and its drop point north of it, and on 5 of 5 legs its centre
## crossed the pad 0.20-1.15 m from the pad centre, through the parked ship (Lumi's walk-ins stop
## against that ship 2-4 m out). The crew's obstacle circles (track "circle" lines) hold nothing on
## the pad: the parked rocket's solid (HubHop.set_solid, [v15qa]) is a PROP body under HubHop, and
## the crew's circles come only from SitePrefabs (orbit_crews.gd _watch_sites) and FarYard roots
## (far_yard.gd _block). Robots are kinematic, so nothing else stops them.
## (docs/qa/claude/CHECK-verdance-bus_depot-sleeping.md, _logs/check_probe.log)
##
## This replays one logged leg in isolation: a real tier-1 ShipModel parked at the pad with its real
## solid (HubHop.set_solid), one SphereBot set up as a Haul Bug (SphereRobotKinds.apply), its swarm
## holding the circles the crew held within 12 m of that pad, driven from where it rested after a
## drop, (-5.97, 10.28), to the bale it fetched next, (3.82, -8.83), at 60 fps. Every step its body
## (a 0.45 m ball, the Haul Bug's "body" size, 0.5 m up) is tested against the ship's solid.
## Fails at c11b84d9. A fix that puts the parked ship into the crew's obstacles should also add the
## ship's circles to OBST here (e.g. from SphereObstacles.circles of the ship's node).

const R: float = 1840.0
const DT: float = 1.0 / 60.0

## [x, z, r] pad-centred, as the crew's swarm held them at Bus Depot within 12 m of the pad.
const OBST: Array = [
	[5.99, -6.29, 0.18], [-6.64, -2.44, 0.14], [-1.75, -2.45, 0.14], [-5.98, -2.41, 0.98],
	[-4.05, -2.65, 0.98], [8.84, -2.34, 0.21], [-8.84, -2.34, 0.21], [-6.69, -2.44, 0.25],
	[-1.70, -2.44, 0.25], [-8.00, 5.20, 0.70], [-9.02, 6.71, 0.18], [-9.94, 3.35, 0.21],
	[8.94, 14.09, 1.52], [8.19, 12.80, 0.97], [8.19, 15.39, 0.97],
]


func _d(x: float, z: float) -> Vector3:
	return (Vector3.UP * R + Vector3.RIGHT * x + Vector3.BACK * z).normalized()


func _ship() -> ShipModel:
	var s := ShipModel.new()
	add_child_autofree(s)
	s.build(1)
	s.global_transform = Transform3D(Basis(), Vector3.UP * R)
	s.set_lift(0.0)
	HubHop.set_solid(s, true)
	return s


## Drives a Haul Bug from (x0, z0) to (x1, z1) past the parked ship; counts the steps its body
## overlaps the ship's solid and the closest its centre came to the pad centre.
func _drive(x0: float, z0: float, x1: float, z1: float) -> Dictionary:
	var ship: ShipModel = _ship()
	await wait_physics_frames(3)
	var space: PhysicsDirectSpaceState3D = ship.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	q.shape = ball
	q.collision_mask = PhysLayers.PROP
	var surf := SphereSurface.new(R)
	var swarm := SphereSwarm.new(surf)
	for c: Array in OBST:
		swarm.obstacles.append([_d(c[0], c[1]), float(c[2])])
	var root := Node3D.new()
	add_child_autofree(root)
	var b := SphereBot.new()
	root.add_child(b)
	b.set_process(false)
	var start: Vector3 = _d(x0, z0)
	var goal: Vector3 = _d(x1, z1)
	b.setup(surf, start, SphereMath.tangent_dir(goal - start, start))
	SphereRobotKinds.apply(b, "haulbug", 0)
	b.swarm = swarm
	swarm.add(b)
	b.go_to_point(surf.ground(goal))
	var hits: int = 0
	var first := Vector2.INF
	var closest: float = INF
	var t: float = 0.0
	while b.has_goal() and t < 30.0:
		b.step(DT)
		t += DT
		var l: Vector3 = b.dir * R
		closest = minf(closest, Vector2(l.x, l.z).length())
		q.transform = Transform3D(Basis(), b.dir * (R + 0.5))
		if not space.intersect_shape(q, 1).is_empty():
			hits += 1
			if first == Vector2.INF:
				first = Vector2(l.x, l.z)
	return {"hits": hits, "first": first, "closest": closest, "arrived": not b.has_goal(), "t": t}


func test_the_parked_ship_has_a_solid_on_the_pad() -> void:
	# Control for the measuring stick: the ship's solid is there and the query sees it.
	var ship: ShipModel = _ship()
	await wait_physics_frames(3)
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	q.shape = ball
	q.collision_mask = PhysLayers.PROP
	q.transform = Transform3D(Basis(), Vector3.UP * (R + 0.5))
	assert_false(ship.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(), "a body at the pad centre overlaps the parked ship's solid")


func test_haulbug_does_not_drive_through_the_parked_rocket() -> void:
	var r: Dictionary = await _drive(-5.97, 10.28, 3.82, -8.83)
	gut.p("Haul Bug arrived %s in %.1f s; closest to the pad centre %.2f m; %d steps (of 60/s) inside the parked ship's solid, first at %s" % [
		str(r["arrived"]), float(r["t"]), float(r["closest"]), int(r["hits"]), str(r["first"])])
	assert_true(bool(r["arrived"]), "the Haul Bug reaches the bale")
	assert_eq(int(r["hits"]), 0, "the Haul Bug's body never overlaps the rocket parked on the pad")


## Control: a leg that passes the pad 8 m out stays clear of the ship. Passes at c11b84d9.
func test_control_a_leg_past_the_pad_stays_clear() -> void:
	var r: Dictionary = await _drive(-8.0, 8.0, 8.0, 8.0)
	gut.p("control: closest %.2f m, %d steps inside, arrived %s" % [float(r["closest"]), int(r["hits"]), str(r["arrived"])])
	assert_true(bool(r["arrived"]))
	assert_eq(int(r["hits"]), 0)
