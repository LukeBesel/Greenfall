extends GutTest
## "The glass bells" (planet/planets/ochre/moments/ochre_moment_bells.gd) on flat ground without the
## planet: the colours, the rules of tray, furnace and hooks, what is saved, and the marker's way.

const SCRIPT: String = "res://planet/planets/ochre/moments/ochre_moment_bells.gd"

class World extends Node3D:
	var interactables: Interactables


var world: World
var lumi: Node3D
var all: OchreMoments
var land: OchreHinter
var m: OchreMoment
var B: GDScript
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	B = load(SCRIPT)
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	lumi = Node3D.new()
	world.add_child(lumi)
	land = OchreHinter.new()
	land.focus = lumi
	all = OchreMoments.new()
	all.set_process(false)
	all.land = land
	all.world = world
	m = _moment()


func after_each() -> void:
	m.clear()
	all.free()
	land.free()
	GameState.flags = _old[0]
	GameState.stats = _old[1]


## The moment with a flat ground under it.
func _moment() -> OchreMoment:
	var flat := GDScript.new()
	flat.source_code = """extends "%s"
func on_ground(x: float, z: float, yaw: float = 0.0, _site: int = -1) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, z))
func ground_xf(at: Vector3, front: Vector3) -> Transform3D:
	var z := Vector3(front.x, 0.0, front.z).normalized()
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), at)
""" % SCRIPT
	flat.reload()
	var n: OchreMoment = flat.new()
	n.id = "bells"
	n.all = all
	world.add_child(n)
	n.built = true
	n.build()
	return n


## Through a save and back: every number returns as a float.
func _reload() -> void:
	m.clear()
	m.free()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	m = _moment()


## The bell grows for some seconds: here it is done at once.
func _blown() -> void:
	m._use_oven()
	m._busy = false
	m._show_hand()


func _make(sands: Array, hook: int) -> void:
	for s: int in sands:
		m._scoop(s)
	m._use_oven()
	_blown()
	m._use_hook(hook)


func test_every_mix_has_its_own_colour_and_the_order_does_not_matter() -> void:
	var seen: Array[Color] = []
	for a: int in 4:
		seen.append(B.mix([a]))
		for b: int in range(a, 4):
			assert_eq(B.mix([a, b]), B.mix([b, a]))
			seen.append(B.mix([a, b]))
	assert_eq(seen.size(), 14)
	for i: int in seen.size():
		for k: int in i:
			var d := Vector3(seen[i].r - seen[k].r, seen[i].g - seen[k].g, seen[i].b - seen[k].b)
			assert_gt(d.length(), 0.12, "%d and %d" % [i, k])
	assert_eq(B.mix([2.0, 3.0]), B.mix([2, 3]), "as a save gives them back")


func test_the_last_two_sands_count() -> void:
	assert_eq(B.pour([], [1]), [1])
	assert_eq(B.pour([0], [1]), [0, 1])
	assert_eq(B.pour([0, 1], [2]), [1, 2])


func test_a_bell_hangs_in_the_colour_that_was_tipped_in_on_the_hook_he_chose() -> void:
	_make([2, 0], 4)
	var s: Dictionary = m.state()
	assert_eq(s["hooks"][4]["m"], [2, 0])
	assert_eq(m.count(), 1)
	assert_true(s["held"].is_empty() and s["pot"].is_empty() and s["tray"].is_empty())
	var glass: ShaderMaterial = (m._bell_n[4].get_node("Glass") as MeshInstance3D).material_override
	assert_eq(glass.get_shader_parameter("tint"), B.mix([0, 2]))


func test_an_empty_furnace_makes_nothing_and_a_held_bell_stops_the_scooping() -> void:
	m._use_oven()
	assert_true(m.state()["held"].is_empty())
	m._scoop(1)
	m._use_oven()
	_blown()
	m._scoop(0)
	assert_eq(m.state()["tray"], [])
	assert_false(m.state()["held"].is_empty())


func test_a_full_row_can_be_changed_and_never_counts_down() -> void:
	for i: int in 6:
		_make([i % 4], i)
	assert_true(m.is_done())
	assert_null(m.target())
	var old: Dictionary = m.state()["hooks"][2]
	_make([0, 1], 2)
	assert_eq(m.state()["held"], old, "the old bell is in his hands")
	m._use_oven()
	assert_eq(m.state()["pot"], old["m"], "melted, its colour is back in the furnace")
	assert_eq(m.count(), 6)


func test_a_save_in_the_middle_comes_back() -> void:
	_make([3, 2], 1)
	m._scoop(0)
	m._use_oven()
	m._use_oven()
	assert_true(m._busy, "it still grows when the game is closed")
	_reload()
	assert_eq(m.count(), 1)
	assert_true(m._bell_n[1] != null and m._bell_n[0] == null)
	assert_not_null(m._hand, "the bell is his")
	m._use_hook(0)
	assert_eq(m.count(), 2)
	_reload()
	m._scoop(1)
	_reload()
	assert_eq(m.state()["tray"].size(), 1)
	assert_not_null(m._hand)


func test_build_clear_build_leaves_nothing_behind() -> void:
	_make([1], 0)
	await wait_physics_frames(2)
	var uses: int = world.interactables.count()
	var kids: int = m.get_child_count()
	assert_eq(uses, 11, "four bins, the furnace, six hooks")
	m._scoop(1)
	m._use_oven()
	m._use_oven()
	for i: int in 3:
		m.clear()
		assert_eq(world.interactables.count(), 0)
		await wait_physics_frames(2)
		m.build()
	assert_eq(world.interactables.count(), uses)
	assert_eq(m.get_child_count(), kids + 1, "and the bell in his hands")
	assert_false(m._busy)


func test_the_marker_leads_through_six_different_bells() -> void:
	var made: Array = []
	for step: int in 60:
		var at: Variant = m.target()
		if at == null:
			break
		lumi.global_position = at
		assert_true(world.interactables.prompt(at) != "", "E is wanted there")
		world.interactables.try_use(at)
		if m._busy:
			m._busy = false
			m._show_hand()
	assert_true(m.is_done())
	for b: Dictionary in m.state()["hooks"]:
		made.append(B.mix(b["m"]))
	for i: int in 6:
		assert_eq(made.count(made[i]), 1)


func test_a_grown_bell_reaches_his_hands_by_itself() -> void:
	m._scoop(2)
	m._use_oven()
	m._use_oven()
	assert_true(m._busy)
	await wait_seconds(B.BLOW_S + 1.6)
	assert_false(m._busy)
	assert_not_null(m._hand)


func test_the_tray_is_hidden_with_him_aboard_the_rocket() -> void:
	m._scoop(1)
	lumi.visible = false
	m._physics_process(0.0)
	assert_false(m._hand.visible, "it does not hang over the empty pad")
	lumi.visible = true
	m._physics_process(0.0)
	assert_true(m._hand.visible)


func test_the_notes_are_one_pentatonic_scale() -> void:
	for n: int in B.NOTES:
		assert_has([0, 2, 4, 7, 9], n % 12)
	assert_almost_eq(B.note_pitch(5), 2.0, 0.001)
