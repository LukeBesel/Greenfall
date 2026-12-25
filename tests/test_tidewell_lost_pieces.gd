extends "res://tests/support/pieces.gd"
## What the lost ferry is built of, piece by piece (planet/planets/tidewell/lost_*.gd): the wreck under
## the water glass, the desk, the lookouts, the sea marks and the bell; and the four pictures it opens
## (water glass, spyglass, chart, chart card) from their first moment until nothing of them is left.
## Its numbers and its saves are in test_tidewell_lost.gd.

const Wreck := preload("res://planet/planets/tidewell/lost_wreck.gd")
const Dive := preload("res://planet/planets/tidewell/lost_dive.gd")
const Scope := preload("res://planet/planets/tidewell/lost_scope.gd")
const Chart := preload("res://planet/planets/tidewell/lost_chart.gd")
const Card := preload("res://planet/planets/tidewell/lost_chart_card.gd")
const Props := preload("res://planet/planets/tidewell/lost_props.gd")
const DIR: String = "res://planet/planets/tidewell/"

var _mouse: Input.MouseMode


## The world as far as a picture over it asks: Lumi with his controls and a HUD beside him.
class World extends Node3D:
	var patch := Lumi.new()
	var hud := CanvasLayer.new()
	var eye := Camera3D.new()

	func _init() -> void:
		hud.layer = 5
		for n: Node in [patch, hud, eye]:
			add_child(n)


class Lumi extends Node3D:
	var input := PlayerInput.new()


func before_each() -> void:
	_mouse = Input.mouse_mode


func after_each() -> void:
	get_tree().paused = false
	Input.mouse_mode = _mouse


func _world() -> World:
	var world := World.new()
	add_child_autofree(world)
	world.eye.current = true
	return world


# --- the wreck ------------------------------------------------------------------------------------

func test_the_sunken_ferry_lies_in_the_sand_in_one_piece() -> void:
	var mats: Dictionary = Wreck.palette()
	var ship := Node3D.new()
	Wreck.hull(ship, mats)
	Wreck.names(ship, mats)
	Wreck.house(ship, mats)
	Wreck.fittings(ship, mats)
	Wreck.gallows(ship, mats)
	Wreck.hatch(ship, mats)
	# y = 0 is the sand: her keel is under it, her funnel and her mast stand well over it.
	_stands(ship, "the ship", [-2.2, -0.5], [5.0, 9.0], 70000)
	assert_between(_box(ship).size.z, 23.5, 25.5, "as long as her lines say")
	ship.free()
	for z: int in range(-8, 8):
		var keel: Vector3 = Wreck.to_world(Wreck.hull_point(z, 1.0, 1.0))
		assert_lt(keel.y, Wreck.sand_y(keel.x, keel.z), "she doesn't float %d m from her middle" % z)


func test_what_the_hook_fetches_lies_where_the_hook_can_take_it() -> void:
	var mats: Dictionary = Wreck.palette()
	var made: Array[Node3D] = []
	for k: int in 5:
		made.append(Node3D.new())
	Wreck.net(made[0], mats)
	Wreck.bell(made[1], mats)
	Wreck.tin(made[2], mats)
	Wreck.names(made[3], mats)  # the wheelhouse wears her name in the same paint
	Wreck.house(made[3], mats)
	Wreck.hook(made[4], mats)
	var bell: Vector3 = Wreck.bell_rest()
	var tin: Vector3 = Wreck.to_world(Wreck.box_rest())
	_stands(made[0], "the net", [-4.0, 2.5], [bell.y + 0.2, bell.y + 1.5], 20000)
	_stands(made[1], "the bell", [bell.y - 1.1, bell.y - 0.7], [bell.y - 0.1, bell.y + 0.2], 6000)
	_stands(made[2], "the tin box", [tin.y - 0.55, tin.y - 0.3], [tin.y, tin.y + 0.2], 6000)
	_stands(made[4], "the hook", [-0.3, 0.0], [1.1, 1.4], 4000)
	assert_true(_box(made[3]).encloses(_box(made[2])), "the tin box is inside the wheelhouse")
	for n: Node3D in made:
		n.free()

	var gone: Array = []
	for at: Vector3 in [Wreck.to_world(Wreck.net_grab()), bell, tin]:
		assert_true(Dive.REACH.has_point(Vector2(at.x, at.z)), "the boat's arm reaches it")
		if not gone.is_empty() and at == tin:
			assert_gt(Wreck.top_at(at.x, at.z, ["net"]), at.y, "the hatch is shut until the bell is up")
		assert_lt(Wreck.top_at(at.x, at.z, gone), at.y + 0.02, "nothing lies over it")
		gone.append(Dive.ORDER[gone.size()])


func test_the_sea_floor_round_her_is_flat_enough_and_planted() -> void:
	var mats: Dictionary = Wreck.palette()
	var floor_ := Node3D.new()
	Wreck.ground(floor_, mats)
	_sound(floor_, "the ground", 25000)
	var sand: AABB = _box(floor_.get_child(0))
	assert_between(sand.position.y, -1.0, 0.0, "its hollows")
	assert_between(sand.end.y, 0.0, 1.2, "its drifts")
	assert_gt(minf(sand.size.x, sand.size.z), Wreck.LENGTH * 2.0, "it goes on far past her")
	assert_between(_box(floor_.get_child(2)).position.y, -2.0, 0.5, "the stones lie in it")
	assert_gt(_box(floor_.get_child(1)).size.x, sand.size.x, "and the water closes the picture behind")
	floor_.free()

	var life := Node3D.new()
	Wreck.plants(life)
	var schools: Array[MultiMeshInstance3D] = Wreck.fishes(life)
	assert_eq(schools.size(), 2)
	assert_eq(_crowds(life).size(), 5, "kelp, sea grass, weed and two companies of fish")
	_sound(life, "plants and fish", 60000)
	for k: int in 3:
		var one: AABB = _crowds(life)[k].multimesh.mesh.get_aabb()
		assert_between(one.position.y, -0.3, 0.05, "plant %d grows from its foot" % k)
		assert_between(one.end.y, 0.2, 5.0, "plant %d doesn't reach the surface" % k)
	for t: float in [0.0, 3.7, 600.0]:
		Wreck.swim(schools, t)
	var mark: MeshInstance3D = Wreck.light_and_drift(life, Dive.SUN.normalized())
	assert_false(mark.visible, "nothing is marked yet")
	_sound(Wreck.line(life, 0.03, Color.WHITE), "a rope", 1000)
	assert_eq(_fault(life), "")
	var held: Array[WeakRef] = _hold(life)
	life.free()
	assert_eq(_left(held), [] as Array[String])


# --- the water glass ------------------------------------------------------------------------------

func _build(dive: CanvasLayer) -> void:
	for k: int in 60:
		if dive._port.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			return
		await get_tree().process_frame


func test_the_water_glass_brings_all_three_up_and_leaves_nothing() -> void:
	var world: World = _world()
	var dive: CanvasLayer = Dive.new()
	watch_signals(dive)
	dive.open(world, [])
	assert_true(get_tree().paused)
	assert_false(world.hud.visible)
	await _build(dive)
	assert_true(dive._built())
	_sound(dive._port, "all that is under the glass", 180000)
	var held: Array[WeakRef] = _hold(dive._port)
	held.append_array(_hold(dive._root))
	for k: int in 20:
		dive._process(0.1)
	for id: String in Dive.ORDER:
		assert_eq(dive.progress()["id"], id)
		assert_eq(dive._state, Dive.AIM, "the hook waits over %s" % id)
		var goal: Vector3 = dive._grab()
		dive._aim = Vector2(goal.x, goal.z)
		dive._at = dive._aim
		dive._drift = Vector2.ZERO
		for k: int in 80:
			if dive._state == Dive.AIM:
				dive._step_aim(0.1, true)
		assert_eq(dive._state, Dive.HAUL, "it catches %s" % id)
		dive._on_thing = Dive.EASY_AFTER_S + 1.0  # calm sea
		for k: int in 200:
			if dive._state == Dive.HAUL:
				dive._step_haul(0.1, true)
		assert_eq(dive._state, Dive.AWAY, "%s comes up" % id)
		for k: int in 22:
			dive._process(0.1)
		assert_true(dive._gone.has(id))
		assert_true(dive._things[id].transform.is_finite())
		assert_false(dive._things[id].visible)
	assert_signal_emit_count(dive, "raised", 3)
	assert_eq(dive._state, Dive.REST)
	dive.close()
	await _frames(2)
	for k: int in 6:
		dive._process(0.1)
	assert_signal_emit_count(dive, "closed", 1)
	assert_false(dive.is_open)
	assert_false(get_tree().paused, "the game goes on")
	assert_true(world.hud.visible)
	await _frames(2)
	assert_eq(_left(held), [] as Array[String], "the sea floor is freed")


func test_the_water_glass_can_be_left_at_any_moment() -> void:
	var world: World = _world()
	var dive: CanvasLayer = Dive.new()
	dive.open(world, ["net", "bell"])
	assert_eq(dive.progress()["id"], "box", "it goes on with the next thing")
	await _frames(3)  # still building
	var held: Array[WeakRef] = _hold(dive._port)
	dive.close()
	assert_false(get_tree().paused)
	assert_true(world.hud.visible)
	await _frames(12)
	assert_null(dive._port, "the old build has stopped")
	assert_eq(_left(held), [] as Array[String])

	dive.open(world, ["net", "bell"])  # the same glass again
	await _build(dive)
	assert_eq(dive._things.keys(), ["box"])
	held = _hold(dive)
	dive.free()  # the world goes with the glass still open
	assert_false(get_tree().paused)
	assert_true(world.hud.visible)
	await _frames(2)
	assert_eq(_left(held), [] as Array[String])


# --- the spyglass ---------------------------------------------------------------------------------

## A lookout on a round world, 30 degrees off north, with its mark 20 degrees further to the right.
func _glass(world: World, hide: Node3D) -> Node:
	var up := Vector3(0.6, 0.8, 0.0)
	return Scope.open(world, {"eye": up * 500.0, "up": up, "north": Vector3.FORWARD,
		"ahead": Vector3.FORWARD.rotated(up, -deg_to_rad(30.0)), "target": Vector3.FORWARD.rotated(up, -deg_to_rad(50.0)),
		"tolerance_deg": 1.5, "fingers": true, "finger_deg": 2.0, "note": "Two fingers right of the old mast.", "hide": hide})


func test_the_spyglass_takes_the_bearing_and_gives_everything_back() -> void:
	var world: World = _world()
	var stand := Node3D.new()
	world.add_child(stand)
	var glass: Node = _glass(world, stand)
	watch_signals(glass)
	assert_true(glass.is_in_group(StoryScene.FILMS))
	assert_almost_eq(float(glass.aim_error_deg()), 20.0, 0.01)
	assert_almost_eq(float(glass.bearing_deg()), 30.0, 0.01)
	for k: int in 14:
		glass._process(0.1)
	assert_eq(glass._phase, Scope.Phase.LOOK)
	var cam: Camera3D = glass._cam
	assert_true(cam.current)
	assert_true(cam.global_transform.is_finite())
	assert_almost_eq(cam.global_position, Vector3(300, 400, 0), Vector3.ONE * 0.01, "at the lookout's eye")
	assert_almost_eq(cam.global_basis.x.dot(Vector3(0.6, 0.8, 0.0)), 0.0, 0.001, "level on a round world")
	assert_false(world.hud.visible)
	assert_false(stand.visible)
	assert_false(world.patch.input.enabled)
	await _frames(2)  # drawn once
	for k: int in Scope.HINT_AFTER:
		glass._take()
	assert_eq(glass.tries, Scope.HINT_AFTER, "the hair line isn't there yet")
	glass._process(0.1)
	assert_true(glass._hint.visible, "somebody has pencilled the way")
	assert_signal_not_emitted(glass, "taken")

	glass._push(Vector2(20.0, 0.0))
	for k: int in 30:
		glass._process(0.1)
	assert_almost_eq(float(glass.aim_error_deg()), 0.0, 0.1)
	glass._take()
	var held: Array[WeakRef] = _hold(glass)
	for k: int in 80:
		glass._process(0.1)
	assert_signal_emit_count(glass, "closed", 1)
	assert_signal_emit_count(glass, "taken", 1)
	assert_almost_eq(float(get_signal_parameters(glass, "taken")[0]), 50.0, 0.01)
	assert_true(world.hud.visible)
	assert_true(stand.visible)
	assert_true(world.patch.input.enabled)
	assert_true(world.eye.current)
	await _frames(2)
	assert_eq(_left(held), [] as Array[String])


func test_the_spyglass_put_down_or_torn_away_takes_no_bearing() -> void:
	var world: World = _world()
	for early: bool in [true, false]:
		var glass: Node = _glass(world, null)
		# Counted by hand: GUT hangs when it lets go of two watched objects that are already freed.
		var heard: Dictionary = {"closed": 0, "taken": 0}
		glass.closed.connect(func() -> void: heard["closed"] += 1)
		glass.taken.connect(func(_deg: float) -> void: heard["taken"] += 1)
		for k: int in (2 if early else 20):
			glass._process(0.1)
		glass._leave()
		for k: int in 20:
			glass._process(0.1)
		assert_eq(heard, {"closed": 1, "taken": 0})
		assert_true(world.hud.visible)
		assert_true(world.patch.input.enabled)
		await _frames(2)
	var last: Node = _glass(world, null)
	for k: int in 14:
		last._process(0.1)
	assert_false(world.hud.visible)
	var held: Array[WeakRef] = _hold(last)
	last.free()
	assert_true(world.hud.visible)
	assert_true(world.patch.input.enabled)
	assert_eq(_left(held), [] as Array[String])


# --- the chart ------------------------------------------------------------------------------------

const HALF: float = 500.0
const ISLE := Vector2(-0.6, -0.5)  # in chart halves
const CROSS := Vector2(60, 40)


func _chart() -> CanvasLayer:
	var posts: Array[Dictionary] = []
	for at: Vector2 in [Vector2(-300, -250), Vector2(330, -120), Vector2(-40, 380)]:
		var by: Vector2 = CROSS - at
		posts.append({"at": at, "name": "Lookout %d" % (posts.size() + 1), "deg": fposmod(rad_to_deg(atan2(by.x, by.y)), 360.0)})
	var chart: CanvasLayer = Chart.new()
	add_child(chart)
	chart.setup({"image": Chart.bake(func(v: Vector2) -> bool: return v.distance_to(ISLE) < 0.25, 128),
		"half_m": HALF, "posts": posts, "cross": CROSS, "tolerance_m": 40.0})
	return chart


func test_the_chart_prints_the_island_and_the_three_lines() -> void:
	var img: Image = Chart.bake(func(v: Vector2) -> bool: return v.distance_to(ISLE) < 0.25, 128)
	assert_gt(img.get_pixel(26, 96).r, 0.5, "land in the south west")
	assert_lt(img.get_pixel(26, 32).r, 0.5, "and not in the north west")
	var chart: CanvasLayer = _chart()
	chart._wait_for_print()
	assert_eq(chart._land.size(), 1)
	assert_true(Geometry2D.is_point_in_polygon(chart._to_ref(ISLE * HALF), chart._land[0]))
	var paper := Rect2(0, 0, Chart.REF, Chart.REF)
	for p: Vector2 in chart._land[0]:
		if not paper.has_point(p):
			fail_test("a shore off the paper at %s" % p)
			break
	assert_eq(chart._names.size(), 3)
	assert_gt(chart._depths.size(), 20, "depths over the open water")
	for i: int in 3:
		var ray: PackedVector2Array = chart._ray(i)
		assert_true(ray[0].is_finite() and ray[1].is_finite())
		assert_true(paper.grow(0.01).has_point(ray[1]), "line %d ends at the edge" % i)
		var meet: Vector2 = Geometry2D.get_closest_point_to_segment(chart._to_ref(CROSS), ray[0], ray[1])
		assert_lt(meet.distance_to(chart._to_ref(CROSS)), 0.5, "line %d runs over the crossing" % i)
	var held: Array[WeakRef] = _hold(chart)
	chart.free()
	assert_eq(_left(held), [] as Array[String])


func test_the_chart_is_marked_once_and_closes() -> void:
	var world: World = _world()
	var chart: CanvasLayer = _chart()
	watch_signals(chart)
	chart.open(3, true, true)
	assert_true(get_tree().paused)
	assert_false(world.hud.visible)
	await _frames(2)
	for k: int in 25:
		chart._process(0.1)
	assert_eq(chart._state, Chart.MARKING, "the last line is drawn, now the dividers")
	assert_gt(chart.pin_at().distance_to(CROSS), 40.0, "there is something to do")
	chart._pressed(true)
	assert_eq(chart._state, Chart.MARKING)
	assert_true(chart._plate.visible, "and it says why not")
	chart._pin = CROSS + Vector2(10, 5)
	chart._pressed(true)
	await _frames(2)
	for k: int in 60:
		if chart.is_open:
			chart._process(0.1)
	assert_signal_emit_count(chart, "marked", 1)
	assert_signal_emit_count(chart, "closed", 1)
	assert_eq(chart.pin_at(), CROSS)
	assert_false(chart.is_open)
	assert_false(get_tree().paused)
	assert_true(world.hud.visible)
	chart.free()


func test_a_chart_torn_away_lets_the_game_go_on() -> void:
	var world: World = _world()
	var chart: CanvasLayer = _chart()
	remove_child(chart)  # while its shores are still being followed: it waits for them on its way out
	chart.free()
	assert_true(world.hud.visible)
	chart = _chart()
	chart.open(3, false, false)
	assert_false(world.hud.visible)
	var held: Array[WeakRef] = _hold(chart)
	chart.free()
	assert_true(world.hud.visible)
	assert_false(get_tree().paused)
	assert_eq(_left(held), [] as Array[String])


func test_the_chart_card_has_north_up_and_the_boat_on_it() -> void:
	var card: Control = Card.new()
	add_child(card)
	card.setup(200.0)
	card.ring_m = 150.0
	card.caption = "24 m"
	assert_eq(card.size, Vector2(Card.SIDE, Card.SIDE + Card.FOOT))
	assert_almost_eq(card._at(Vector2.ZERO), Vector2.ONE * Card.SIDE * 0.5, Vector2.ONE * 0.01)
	assert_almost_eq(card._at(Vector2(200, 0)).x, Card.SIDE - Card.PAD, 0.01, "east is right")
	assert_almost_eq(card._at(Vector2(0, 200)).y, Card.PAD, 0.01, "north is up")
	var casts: Array = [[Vector2(20, -30), 24, 0.8], [Vector2(-90, 60), 41, 0.1]]
	card.show_at(Vector2(50, -20), 90.0, casts)
	assert_eq(card._boat, Vector2(50, -20))
	await _frames(2)
	card.show_at(Vector2(50.1, -20), 90.0, casts)
	assert_eq(card._boat, Vector2(50, -20), "a move nobody sees isn't drawn")
	card.show_at(Vector2(5000, 900), 400.0, casts)  # far off the card: the boat waits at its rim
	await _frames(2)
	var held: Array[WeakRef] = _hold(card)
	card.free()
	assert_eq(_left(held), [] as Array[String])


## lost_sounds.gd plays the recorded sound or its stand-in. A name nobody knows would be silence.
func test_every_sound_of_the_ferry_is_recorded_or_has_a_stand_in() -> void:
	var said := RegEx.create_from_string("Sounds\\.play\\(\"(\\w+)\", \"(\\w+)\"")
	var n: int = 0
	for file: String in ["lost_dive", "lost_scope", "lost_chart", "lost_run", "lost_bell"]:
		for m: RegExMatch in said.search_all(FileAccess.get_file_as_string(DIR + file + ".gd")):
			n += 1
			assert_true(Audio.has_sound("tw_lost_" + m.get_string(1)) or Audio.has_sound(m.get_string(2)), "%s: %s" % [file, m.get_string(1)])
	assert_gt(n, 10)


# --- on land and at sea ---------------------------------------------------------------------------

func test_the_desk_the_lookouts_and_the_bell_stand_on_their_feet() -> void:
	var loose: int = _loose()
	var full: Node3D = Props.dock_desk(false)
	var bare: Node3D = Props.dock_desk(true)
	for desk: Node3D in [full, bare]:
		_stands(desk, "the harbour master's desk", [-0.02, 0.02], [1.5, 1.75], 25000)
	assert_lt(_tris(bare), _tris(full), "the spyglass is taken")
	full.free()
	bare.free()
	for k: int in 3:
		for taken: bool in [false, true]:
			var post: Node3D = Props.lookout(k, taken)
			# Its legs go deep, because the shore slopes.
			_stands(post, "lookout %d" % k, [-1.6, -1.5], [4.0, 5.2], 30000)
			var deck: CollisionShape3D = post.find_children("*", "CollisionShape3D", true, false)[0]
			assert_almost_eq(_in(post, deck).origin.y + (deck.shape as BoxShape3D).size.y * 0.5, Props.DECK_M, 0.01, "Lumi stands on its boards")
			post.free()
	for hung: bool in [false, true]:
		var frame: Node3D = Props.bell_frame(hung)
		_stands(frame, "the bell's frame", [-0.02, 0.02], [2.4, 2.6], 25000)
		assert_eq(frame.find_child("Swing", true, false) != null, hung)
		frame.free()
	var old: Node3D = Props.ferry_bell(false)
	_stands(old, "the bell from the sea", [-0.01, 0.01], [0.5, 0.65], 12000)
	assert_almost_eq((old.get_node("Swing") as Node3D).position.y, Props.BELL_M, 0.001)
	old.free()
	var clean: Node3D = Props.ferry_bell(true)
	_stands(clean, "the clean bell with its lanyard", [-0.2, -0.1], [0.5, 0.65], 12000)
	clean.free()
	assert_eq(_loose(), loose, "nothing is left over")


func test_the_sea_marks_stand_in_the_water_and_the_corks_float() -> void:
	var loose: int = _loose()
	for kind: String in ["red_ball", "red_plain", "green_cone", "white_post", "black_post", "lean_mast", "barrel", "cross"]:
		var mark: Node3D = Props.sea_mark(kind)
		_stands(mark, kind, [-5.2, -3.9], [10.0, 16.5], 15000)
		mark.free()
	for near: float in [0.0, 0.5, 1.0]:
		var flag: Node3D = Props.sounding_flag(37, near)
		_stands(flag, "a cork with its depth", [-0.8, -0.6], [1.5, 1.8], 5000)
		flag.free()
	var cork := MeshInstance3D.new()
	cork.mesh = Props.ring_float_mesh()
	_stands(cork, "a cork of the ring", [-0.15, -0.05], [0.3, 0.45], 3000)
	cork.free()
	var lead: Node3D = Props.sounding_lead()
	_stands(lead, "the lead under its line", [-0.45, -0.35], [0.0, 0.12], 3000)
	lead.free()
	for aboard: bool in [false, true]:
		var kit: Node3D = Props.boat_kit(aboard)
		_stands(kit, "the winch on the boat's deck", [0.66, 0.72], [2.2, 2.5], 30000)
		kit.free()
	assert_eq(_loose(), loose, "nothing is left over")
