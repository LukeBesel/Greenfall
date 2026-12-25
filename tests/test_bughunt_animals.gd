extends GutTest
## Bugs found in the animals (fauna/): each of these tests failed before its repair.


class FakeWorld:
	extends Node3D
	var field: HexField
	var patch: Node3D
	var hub_index: int = 0


## Clean flat ground without a lake, and nobody near.
func _fauna() -> Fauna:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(4, 10.0, 5)
	f.generate(types, Vector2i(0, 0))
	for pid: int in f.piece_count():
		if f.piece_alive[pid] == 1:
			f.remove_piece(pid)
	f.hex_clean.fill(1)
	var w := FakeWorld.new()
	w.field = f
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	fa._plan_t = 1.0e9  # no plan: only the animals of the test
	fa._space_t = 1.0e9
	fa._space_done = true
	fa._lumi_pos = Vector3(500, 0, 500)
	return fa


func _animal(fa: Fauna, sp: String, pos: Vector3, k: int = 0) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = sp
	a.like = str(FaunaRules.def(sp).get("like", sp))
	a.kind = str(FaunaRules.def(sp)["kind"])
	a.key = "%s|0|%d" % [sp, k]
	a.hex = 0
	a.pos = pos
	a.home = pos
	a.target = pos
	a.act_t = 1.0e9
	a.look_t = 1.0e9
	a.t = 1.0e9
	a.sound_t = 1.0e9
	a.fade = 1.0
	a.state = Fauna.St.IDLE
	fa.animals.append(a)
	return a


## On the globe the animals stand in their base's own frame, far from the world's origin (the planet's
## middle). The camera was asked about that local point: nothing Lumi looked at ever counted as seen.
func test_an_animal_in_front_of_the_camera_is_seen_and_photographed_at_a_base() -> void:
	var had: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase("fauna_seen")
	var w: FakeWorld = add_child_autofree(FakeWorld.new())
	var base := Node3D.new()
	w.add_child(base)
	base.transform = Transform3D(Basis(Vector3(1, 0, 1).normalized(), 1.1), Vector3(300, 900, -200))
	var fa := Fauna.new()
	fa.world = w
	base.add_child(fa)
	fa.set_process(false)
	fa._globe = true
	fa._lumi_pos = Vector3(0, 0, 4)
	var cam := Camera3D.new()
	fa.add_child(cam)
	cam.position = Vector3(0, 1.5, 6)  # looks along -Z, at the fox
	fa._cam = cam
	var fox := _animal(fa, "fox", Vector3(0, 0, 0))
	var behind := _animal(fa, "rabbit", Vector3(0, 0, 12))
	fa._sightings()
	assert_true(fox.seen, "the fox in front of the camera counts as seen")
	assert_false(behind.seen, "the rabbit behind it does not")
	assert_true("fox" in fa.seen_list())
	assert_eq(fa.photo_subjects(cam), ["fox"] as Array[String], "and only the fox is in the photo")
	GameState.flags = had


## One frame of the whole Fauna after another, as in play (Lumi 20 m off).
func _frames(fa: Fauna, seconds: float) -> void:
	(fa.world as FakeWorld).patch.position = Vector3(20, 0, 0)
	for i: int in int(seconds / 0.05):
		fa._process(0.05)


## The clock of a circling bird was turned back as much as it was put on: the cranes hung in the air.
func test_a_circling_bird_circles() -> void:
	var fa := _fauna()
	var a := _animal(fa, "crane", Vector3(20, 20, 0))
	a.state = Fauna.St.SOAR
	a.home = Vector3.ZERO
	a.hex = -1
	a.alt = 20.0
	a.t = 0.0
	a.target = Vector3(20.0, 0.0, 0.1)
	_frames(fa, 0.1)
	var from: Vector3 = a.pos
	_frames(fa, 10.0)
	assert_gt(Vector2(a.pos.x - from.x, a.pos.z - from.z).length(), 10.0, "a good way round after ten seconds")


## The same clock and a fade that filled up again as fast as it ran out: a duck or a school of fish
## whose time was over stayed where it was, stiff, and birds climbed on for ever. Their places stayed
## taken, so none of them came back the next day either.
func test_animals_that_leave_are_gone_after_a_while() -> void:
	for seen: bool in [false, true]:
		for sp: String in ["duck", "fish", "firefly", "pigeon", "crane", "fox"]:
			var fa := _fauna()
			if seen:
				var cam := Camera3D.new()
				fa.add_child(cam)
				cam.position = Vector3(3, 1.5, 9)
				cam.make_current()
			var a := _animal(fa, sp, Vector3(3, 0, 0))
			a.t = 0.0
			fa._leave(a)
			_frames(fa, 14.0)
			assert_eq(fa.animals.size(), 0, "%s, %s" % [sp, "in front of the camera" if seen else "out of sight"])
