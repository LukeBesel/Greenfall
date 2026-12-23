extends GutTest
## The wind organ of Bench Cut (planet/planets/ochre/moments/ochre_moment_organ.gd) on a small globe
## of its own: the pipes that are put up, the phrases, what is saved. The real base, Lumi's walk
## between the pipes and his presses are played by tools/ochre_moment_preview.gd.

class World extends Node3D:
	var interactables: Interactables


class Organ extends "res://planet/planets/ochre/moments/ochre_moment_organ.gd":
	func site_xf(_site_i: int = -1) -> Transform3D:
		return Transform3D(Basis(), Vector3(0.0, all.land.terrain.R, 0.0))

	func _site() -> SitePrefab:
		return null


var world: World
var all: OchreMoments
var organ: Organ
var lumi: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	lumi = Node3D.new()
	world.add_child(lumi)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	var step: float = 620.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	var land := OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)
	land.focus = lumi
	all = OchreMoments.new()
	all.land = land
	all.world = world
	world.add_child(all)
	all.set_process(false)
	organ = _organ()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _organ() -> Organ:
	var o := Organ.new()
	o.id = "organ"
	o.all = all
	all.add_child(o)
	o.build()
	o.built = true
	lumi.global_position = o._f.origin
	o.tend(lumi.global_position)
	o.set_process(false)
	return o


func _run(seconds: float) -> void:
	for i: int in int(seconds * 20.0):
		organ._step(0.05)
		organ.set_process(false)


func _put_up() -> void:
	for i: int in organ.FALLEN:
		organ._raise(i)
	_run(2.0)


func _play(what: Array) -> void:
	for i: int in what:
		organ.play_pipe(i)
		_run(0.4)


## The pipes the organ sounds within this time.
func _hear(seconds: float) -> Array:
	var heard: Array = []
	for i: int in int(seconds * 20.0):
		var before: Array[Vector2] = organ._queue.duplicate()
		organ._step(0.05)
		if organ._queue.size() < before.size():
			heard.append(int(before[0].y))
	return heard


func test_three_pipes_lie_and_four_can_be_played() -> void:
	assert_eq(organ.parts(), 7)
	assert_eq(organ.count(), 0)
	assert_eq(organ._bits(), "1010101")
	assert_eq(organ._phrase(), -1, "no phrase before all of them stand")
	_play([0, 2, 4, 6, 2, 4])
	assert_eq(organ.count(), 0)
	assert_eq(world.interactables.nearest(organ.front(3))["node"], organ._uses[3][0], "in front of a gap its own pipe is meant")


func test_a_pipe_put_up_counts_at_once_and_plays_when_it_stands() -> void:
	organ._raise(3)
	assert_eq(organ.count(), 1)
	assert_eq(str(organ.state()["up"]), "1011101")
	organ._raise(3)
	assert_eq(organ.count(), 1, "once")
	_run(2.0)
	assert_false(organ._loose.has(3))
	assert_true((world.interactables.prompt(organ.front(3)) as String).contains("play"))


func test_the_organ_shows_the_phrase_by_itself_and_again_at_the_vane() -> void:
	_put_up()
	assert_eq(_hear(9.0), organ.notes(0) as Array)
	assert_eq(_hear(5.0), [], "then it waits for Lumi")
	organ._ask_again()
	assert_eq(_hear(6.0), organ.notes(0) as Array)


func test_the_phrases_grow_and_finish_it() -> void:
	_put_up()
	for k: int in organ.SONG.size():
		assert_eq(organ.notes(k).size(), 3 + k)
		_play(organ.notes(k))
		assert_eq(organ.count(), 4 + k)
	assert_true(organ.is_done())
	assert_null(organ.target())
	assert_eq(_hear(40.0).size(), 18, "the wind plays the whole song")
	organ.play_pipe(6)
	assert_eq(organ.count(), 7, "and the pipes stay free to play")


func test_a_wrong_note_is_no_failure() -> void:
	_put_up()
	_play([2, 3, 6])
	assert_eq(organ.count(), 3)
	assert_eq(_hear(6.0), organ.notes(0) as Array, "the organ plays it again")
	_play([2, 2, 3, 5])
	assert_eq(organ.count(), 4, "a note too many before it does no harm")


func test_running_along_the_pipes_solves_nothing() -> void:
	_put_up()
	for k: int in organ.SONG.size():
		organ.state()["phrases"] = k
		organ._played.clear()
		_play([0, 1, 2, 3, 4, 5, 6, 5, 4, 3, 2, 1, 0])
		assert_eq(organ.phrases(), k, "phrase %d" % k)


func test_the_marker_leads_through_it() -> void:
	for k: int in 3:
		var at: Vector3 = organ.target()
		assert_true(organ.wants_press())
		assert_true(world.interactables.try_use(at))
		_run(2.0)
	for k: int in 18:
		organ._queue.clear()
		assert_true(world.interactables.try_use(organ.target()))
	assert_true(organ.is_done())


func test_a_save_in_the_middle_is_kept() -> void:
	_put_up()
	_play(organ.notes(0))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	organ.clear()
	organ.queue_free()
	organ = _organ()
	assert_eq(organ.count(), 4)
	assert_true(organ._loose.is_empty())
	assert_eq(_hear(8.0), organ.notes(1) as Array, "the second phrase is next")


func test_a_game_closed_while_a_pipe_rises_has_it_standing() -> void:
	organ._raise(1)
	organ.clear()
	organ.build()
	assert_true(organ.is_up(1))
	assert_false(organ._loose.has(1))
	assert_eq(organ.count(), 1)


func test_build_and_clear_again_and_again() -> void:
	organ._raise(5)
	organ._perform(0.0)
	for k: int in 3:
		organ.clear()
		organ._step(0.1)
		assert_eq(world.interactables.count(), 0)
		await get_tree().process_frame
		assert_eq(organ.get_child_count(), 0)
		organ.build()
		assert_gt(world.interactables.count(), 7)
	organ.finish_all()
	organ.build()
	await get_tree().process_frame
	assert_true(organ._shown_done)
	assert_true(organ.is_done())


func test_he_walks_between_the_pipes() -> void:
	for i: int in range(1, organ.N):
		var m: float = organ.front(i - 1).distance_to(organ.front(i))
		assert_between(m, 1.5, 4.0)
		assert_gt(organ._p[i].origin.distance_to(organ._p[i - 1].origin) - organ._fork(i) - organ._fork(i - 1), 1.3, "and out between them")


func test_a_pipe_is_heard_and_does_not_click() -> void:
	organ._sound(0, 0.0)
	var w: AudioStreamWAV = Audio.streams_of(organ.TONE)[0]
	var peak: int = 0
	for k: int in range(0, w.data.size(), 2):
		peak = maxi(peak, absi(w.data.decode_s16(k)))
	assert_between(peak, 6000, 24000)
	assert_lt(absi(w.data.decode_s16(0)), 60)
	assert_lt(absi(w.data.decode_s16(w.data.size() - 2)), 60)
