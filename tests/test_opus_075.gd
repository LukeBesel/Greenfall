extends GutTest
## [O075] Machine goals: the beam's place and the E the player gets there.
## The world-level evidence is tools/opus/o075/probe.gd (docs/opus/O075.md); these pin the parts
## that do not need a world: what Interactables offers vs what E uses, and the goal mapping of
## "Retire a robot" (proposed fix in docs/opus/O075.md: pending until it lands).

var _r: float


func before_each() -> void:
	_r = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0


func after_each() -> void:
	JunkCube.planet_radius = _r


func _anchor(x: float) -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_position = Vector3(x, 0, 0)
	return n


## Just inside a machine's reach it is offered and used; just outside it is neither.
func test_reach_edge_inside_offered_outside_not() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(0.0), 2.2, "E   open locker", func() -> void: used.append("locker"))
	assert_eq(ia.prompt(Vector3(1.8, 0, 0)), "E   open locker", "0.4 m inside the Locker's 2.2 m reach")
	assert_eq(ia.prompt(Vector3(2.6, 0, 0)), "", "0.4 m outside it")
	assert_false(ia.try_use(Vector3(2.39, 0, 0)), "where the Locker goal's beam stood (2.39 m): E does nothing")
	assert_true(ia.try_use(Vector3(1.8, 0, 0)))
	assert_eq(used, ["locker"] as Array[String])


## The prompt and E pick the same entry whenever the nearest one has words to show.
func test_prompt_and_e_pick_the_same_entry() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(1.0), 2.2, "E   open locker", func() -> void: used.append("locker"))
	ia.register(_anchor(-1.2), 1.6, "E   CD player: mood music", func() -> void: used.append("radio"))
	for x: float in [-1.5, -0.3, 0.0, 0.2, 0.5, 1.5]:
		used.clear()
		var shown: String = ia.prompt(Vector3(x, 0, 0))
		ia.try_use(Vector3(x, 0, 0))
		var want: String = "radio" if shown.begins_with("E   CD") else "locker"
		assert_eq(used, [want] as Array[String], "at x=%.1f the prompt '%s' and E agree" % [x, shown])


## Documented, latent: an entry whose prompt is empty (the bin when its upgrade can't be paid) still
## takes E as the nearest thing, while SliceOrbit.interact_prompt falls through to the next thing's
## words. Not reachable at the machine goals sampled (the bin and the bench are 8.8 m apart), so it
## is pinned here as current behaviour, not flagged.
func test_silent_nearest_entry_still_takes_e() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(0.5), 1.6, func() -> String: return "", func() -> void: used.append("bin"))
	assert_eq(ia.prompt(Vector3.ZERO), "", "no words from the bin")
	assert_true(ia.try_use(Vector3.ZERO), "but E is spent on it")
	assert_eq(used, ["bin"] as Array[String])


## "Retire a robot to the nursery": the Retire button is in the Locker's builder (and the pause
## menu's Extras), the nursery has no E of its own. The beam belongs on the Locker.
func test_retire_goal_points_at_a_machine_that_can_retire() -> void:
	var m: String = str(Objectives.YARD_STATS.get("robots_retired", ""))
	if m == "nursery":
		pending("O075: robots_retired still beams the nursery (no E there); proposed fix maps it to the Locker")
		return
	assert_eq(m, "locker")
