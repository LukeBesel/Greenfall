extends GutTest
## CHECK-verdance-fairground-sleeping (issue #98): a Haul Bug drives straight through the far yard's
## Bot Bay. Measured in play at Fairground (site 2, asleep, machines built, c11b84d9): from where it
## rests by the pad, (-3.4, 6.8), to bales east of the yard (goal the cell centre (15.55, 17.06)), its centre passed 0.70-0.74 m
## from the centre of the bay's r 1.52 m circle, inside the bay's BaySide / BayBack colliders, in 3 of
## 3 trips (docs/qa/claude/CHECK-verdance-fairground-sleeping.md, _logs/track.log).
## This replays that leg in isolation: one SphereBot set up as a Haul Bug (SphereRobotKinds.apply),
## the swarm holding the very circles the crew had round that yard (pad-centred metres, as logged),
## a straight goal at that cell centre, stepped at 60 fps (1x time: not
## the probe's 4x; 2x, 4x and 8x steps give 0.49, 0.49 and 0.41 r). The rule is the game's own
## --bot-motion rule (robots/sphere/crew_probe.gd): a robot whose centre is inside 0.7 of a building
## circle's radius is "inside the box". Fails at c11b84d9 (the bot does not steer round the bay).

const R: float = 1840.0
const DT: float = 1.0 / 60.0

## [x, z, r] pad-centred, as the crew's swarm held them at Fairground (track.log "circle" lines).
const CIRCLES: Array = [
	[-1.70, -2.44, 0.25], [-1.75, -2.45, 0.14], [-10.89, -19.96, 1.36], [-12.00, -6.30, 0.18],
	[-12.83, -16.62, 0.18], [-2.96, -14.74, 1.36], [-21.24, 3.20, 1.45], [-21.24, 5.39, 1.45],
	[-21.24, 7.18, 1.60], [-21.24, 9.63, 1.60], [-23.18, -5.49, 0.18], [-4.05, -2.65, 0.98],
	[-4.50, -20.18, 1.27], [-4.91, -14.74, 1.36], [-5.98, -2.41, 0.98], [-6.64, -2.44, 0.14],
	[-6.69, -2.44, 0.25], [-8.00, 5.20, 0.70], [-8.84, -2.34, 0.21], [-8.84, 15.34, 0.21],
	[-9.02, 6.72, 0.18], [-9.49, -20.29, 1.36], [-9.49, -21.89, 1.36], [-9.94, 3.35, 0.21],
	[0.94, -14.74, 1.36], [10.89, -19.95, 1.38], [12.69, 1.58, 0.30], [12.83, -16.62, 0.18],
	[2.89, -14.74, 1.36], [23.99, -6.30, 0.18], [8.84, -2.34, 0.21], [8.84, 15.34, 0.21],
	[9.49, -20.29, 1.36], [9.49, -21.89, 1.36],
	# The Bot Bay (FarYard_2/Spot_bot_bay/BotBay_2): its back and its two sides.
	[8.94, 14.09, 1.52], [8.19, 12.80, 0.97], [8.19, 15.39, 0.97],
]
const BAY: Array = [[8.94, 14.09, 1.52], [8.19, 12.80, 0.97], [8.19, 15.39, 0.97]]


func _d(x: float, z: float) -> Vector3:
	return (Vector3.UP * R + Vector3.RIGHT * x + Vector3.BACK * z).normalized()


## Drives a Haul Bug from (x0, z0) to (x1, z1); returns the deepest it got into the bay's circles
## (centre distance / radius, the smallest seen) and where.
func _drive(x0: float, z0: float, x1: float, z1: float, dt: float = DT) -> Dictionary:
	var surf := SphereSurface.new(R)
	var swarm := SphereSwarm.new(surf)
	for c: Array in CIRCLES:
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
	var worst: float = INF
	var at := Vector2.ZERO
	var t: float = 0.0
	while b.has_goal() and t < 30.0:
		b.step(dt)
		t += dt
		for c: Array in BAY:
			var k: float = b.dir.angle_to(_d(c[0], c[1])) * R / float(c[2])
			if k < worst:
				worst = k
				var l: Vector3 = b.dir * R
				at = Vector2(l.x, l.z)
	return {"worst": worst, "at": at, "arrived": not b.has_goal(), "t": t, "speed": b.speed}


func test_haulbug_does_not_drive_through_the_bot_bay_to_a_bale_behind_it() -> void:
	# The goal the crew gave it (the bale's cell centre, logged "goal (15.55, 17.06)"); the bale
	# itself lay at (12.0-15.1, 14.4-15.7) on the three trips.
	var r: Dictionary = _drive(-3.42, 6.84, 15.55, 17.06)
	gut.p("Haul Bug at %.2f m/s, arrived %s in %.1f s; deepest in the Bot Bay: %.2f of a circle's radius at (%.2f, %.2f)" % [
		float(r["speed"]), str(r["arrived"]), float(r["t"]), float(r["worst"]), (r["at"] as Vector2).x, (r["at"] as Vector2).y])
	assert_true(bool(r["arrived"]), "the Haul Bug reaches the bale")
	assert_gt(float(r["worst"]), 0.7, "the Haul Bug's centre stays out of the Bot Bay's box (0.7 r, the --bot-motion rule)")


## Control: the same yard, a bale north-east that does not lie behind the bay. Passes at c11b84d9.
func test_control_a_leg_clear_of_the_bay_stays_clear() -> void:
	var r: Dictionary = _drive(-3.42, 6.84, 16.0, 2.0)
	gut.p("control: deepest %.2f r, arrived %s" % [float(r["worst"]), str(r["arrived"])])
	assert_true(bool(r["arrived"]))
	assert_gt(float(r["worst"]), 0.7)

