extends GutTest
## Bugs found in the animals (fauna/): each of these tests failed before its repair.


class FakeWorld:
	extends Node3D
	var field: HexField
	var patch: Node3D
	var hub_index: int = 0


var _flags: Dictionary
var _planet: String
var _orbit: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_planet = PlanetCfg.current
	_orbit = GameState.orbit.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags
	PlanetCfg.current = _planet
	GameState.orbit = _orbit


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
	fa._crickets = AudioStreamPlayer.new()  # setup() makes it; _process looks at it
	fa.add_child(fa._crickets)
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
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	w.add_child(film)
	fa._sightings_tick(1.0)
	assert_false(fox.seen, "a film has the camera: Lumi is not looking")
	film.free()
	fa._sightings_tick(1.0)
	assert_true(fox.seen, "the fox in front of the camera counts as seen")
	assert_false(behind.seen, "the rabbit behind it does not")
	assert_true("fox" in fa.seen_list())
	assert_eq(str(fa.photo_subjects(cam)), str(["fox"]), "and only the fox is in the photo")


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


## When the first pigeon chose a roof or a lamp, the rest of the flock came down on the ground under it:
## inside the house, several on one spot.
func test_a_scared_flock_lands_on_free_ground_each_on_its_own_spot() -> void:
	var fa := _fauna()
	fa._lumi_pos = Vector3(-2, 0, 0)
	for x: int in range(4, 30, 5):
		for z: int in range(-20, 21, 5):
			fa.space.add_disc(Vector2(x, z), 1.2)
			fa.space.perches.append(Vector3(x, 6, z))
	var up: int = 0
	var bad: int = 0
	var crowded: int = 0
	var away: int = 0
	for k: int in 40:
		fa.animals.clear()
		fa._rng.seed = 100 + k
		for i: int in 5:
			var b := _animal(fa, "pigeon", Vector3(0.3 * i, 0, 0.6 * (i % 2)), i)
			b.state = Fauna.St.PECK
		fa._take_off(fa.animals[0], true)
		up += 1 if fa.animals[0].perch else 0
		for i: int in range(1, 5):
			var o: Fauna.Animal = fa.animals[i]
			away += 1 if o.state == Fauna.St.FLY else 0
			bad += 1 if fa.space.blocked(o.target, 0.05) else 0
			for j: int in range(i):
				crowded += 1 if o.target.distance_to(fa.animals[j].target) < 0.3 else 0
	assert_gt(up, 4, "the first bird often picks a perch")
	assert_gt(away, 150, "nearly all of the other 160 go with it")
	assert_eq(bad, 0, "no bird comes down in a house or a post")
	assert_eq(crowded, 0, "and no two on one spot")


## With no free ground anywhere a bird up on a lamp "landed" where it was, in the air, and pecked there.
func test_a_perched_bird_with_nowhere_to_land_stays_or_flies_away() -> void:
	var fa := _fauna()
	fa._lumi_pos = Vector3(0, 0, 1)
	fa.space.add_disc(Vector2.ZERO, 40.0)
	var a := _animal(fa, "pigeon", Vector3(0, 2, 0))
	a.state = Fauna.St.PERCH
	a.perch = true
	fa._take_off(a, false)
	assert_eq(a.state, Fauna.St.PERCH, "it only wanted a change: it stays")
	assert_true(a.perch)
	fa._take_off(a, true)
	assert_eq(a.state, Fauna.St.LEAVE, "scared: it flies away")


func _cat_at(planet: String, base: int) -> bool:
	PlanetCfg.current = planet
	var fa := _fauna()
	fa.base_index = base
	fa._rp_apply_rest()
	return fa._desired.has("named_cat")


## "She lives at this base now": the cat Lumi made friends with stood at every base of every planet.
func test_the_adopted_cat_lives_at_her_own_base_only() -> void:
	GameState.flags.erase("fauna_cat")
	PlanetCfg.current = "verdance"
	var fa := _fauna()
	fa.base_index = 2
	fa.adopt(_animal(fa, "cat", Vector3.ZERO))
	GameState.flags["fauna_cat"] = JSON.parse_string(JSON.stringify(GameState.flags["fauna_cat"]))  # saved and loaded
	assert_true(_cat_at("verdance", 2), "at the base where she chose him")
	assert_false(_cat_at("verdance", 0), "not at another base")
	assert_false(_cat_at("rime", 2), "nor on another planet")
	assert_true(_cat_at("verdance", 2), "and still there when he comes back")


func test_an_older_saves_cat_settles_where_lumi_finds_her_first() -> void:
	GameState.flags["fauna_cat"] = {"name": "Biscuit", "coat": 1.0, "hub": 0.0}
	assert_true(_cat_at("verdance", 3), "she is not lost")
	assert_false(_cat_at("verdance", 1), "and has one home from now on")
	assert_true(_cat_at("verdance", 3))


## On a planet without cats she does not turn up at all, and does not settle there either.
func test_an_older_saves_cat_does_not_settle_on_a_planet_without_cats() -> void:
	GameState.flags["fauna_cat"] = {"name": "Biscuit", "coat": 1.0, "hub": 0.0}
	PlanetCfg.current = "rime"
	var fa := _fauna()
	fa._globe = true
	fa.regs.assign(["rime"])
	fa._desired.clear()
	fa._rp_apply_rest()
	assert_false(fa._desired.has("named_cat"))
	assert_false((GameState.flags["fauna_cat"] as Dictionary).has("planet"), "still free to settle on Verdance")


## A base that is still asleep is empty: she waits for one that Lumi has woken.
func test_an_older_saves_cat_waits_for_a_base_that_is_awake() -> void:
	GameState.flags["fauna_cat"] = {"name": "Biscuit", "coat": 1.0, "hub": 0.0}
	GameState.orbit["hub_plan"] = {}
	PlanetCfg.current = "verdance"
	var fa := _fauna()
	fa._globe = true
	fa.regs.assign(["city"])
	fa.base_index = 3
	fa._desired.clear()
	fa._rp_apply_rest()
	assert_false(fa._desired.has("named_cat"), "nobody lives there yet")
	assert_false((GameState.flags["fauna_cat"] as Dictionary).has("planet"))
	HubPlan.state(3)["woken"] = true
	fa._rp_apply_rest()
	assert_true(fa._desired.has("named_cat"), "now she moves in")
	assert_eq(int(GameState.flags["fauna_cat"]["base"]), 3)


## She came up to a metre off her warm spot without a look at what stood there.
func test_the_adopted_cat_does_not_wake_up_inside_a_machine() -> void:
	GameState.flags["fauna_cat"] = {"name": "Biscuit", "coat": 1, "hub": 0}
	var fa := _fauna()
	fa._warm.assign([Vector3(5, 0, 5)])
	fa.space.add_rect(Rect2(5.6, 3.0, 2.0, 4.0))
	for k: int in 12:
		fa._rng.seed = k
		assert_true(fa._spawn("named_cat", {"sp": "cat", "hex": -2, "n": 1}))
		var cat: Fauna.Animal = fa.animals[0]
		assert_false(fa.space.blocked(cat.pos, 0.1), "beside it (%.2f, %.2f)" % [cat.pos.x, cat.pos.z])
		fa._remove(cat)


## A long wall across the way (x = `x`, 0.3 m thick), solid as the houses' walls are.
func _wall(fa: Fauna, x: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 3.0, 60.0)
	cs.shape = box
	body.add_child(cs)
	body.position = Vector3(x, 1.5, 0)
	fa.world.add_child(body)


## Only the end of the way was looked at, so a scared deer ran straight through a house.
func test_a_scared_animal_does_not_run_through_a_wall() -> void:
	for sp: String in ["deer", "fox", "rabbit"]:
		var fa := _fauna()
		_wall(fa, 5.0)
		await wait_physics_frames(2)
		var a := _animal(fa, sp, Vector3(2, 0, 0))
		fa._rng.seed = 7
		fa._lumi_pos = Vector3(0, 0, 0)
		var far: float = 0.0
		for i: int in 160:
			fa.age += 0.05
			fa._update(a, 0.05)
			far = maxf(far, a.pos.x)
		assert_lt(far, 4.85, sp + " stays on its side")
		assert_gt(a.pos.distance_to(fa._lumi_pos), 3.0, sp + " still gets away from Lumi")


## The whole herd took the first one's way, whatever stood in front of each of them.
func test_a_herd_does_not_follow_through_a_wall() -> void:
	var fa := _fauna()
	_wall(fa, 5.0)
	await wait_physics_frames(2)
	var a := _animal(fa, "deer", Vector3(3, 0, 0), 0)
	var b := _animal(fa, "deer", Vector3(4, 0, 2), 1)
	fa._lumi_pos = Vector3(-6, 0, 0)
	a.state = Fauna.St.FLEE
	a.t = 4.0
	a.target = Vector3(4.4, 0, 0)  # the first one stops short of the wall ...
	assert_true(FaunaLife._herd(fa, b))
	assert_lt(b.target.x, 4.85, "... the second one, a metre nearer to it, does not go through")


## A cat that comes along to Lumi walked through the house between them. She now sits down in front of it.
func test_a_cat_does_not_follow_through_a_wall() -> void:
	var fa := _fauna()
	_wall(fa, 5.0)
	await wait_physics_frames(2)
	var cat := _animal(fa, "cat", Vector3(3, 0, 0))
	cat.state = Fauna.St.SIT
	fa._lumi_pos = Vector3(8, 0, 0)
	fa._still_t = 5.0
	var walking: int = 0
	for i: int in 400:
		fa.age += 0.05
		cat.t = 10.0
		fa._update(cat, 0.05)
		assert_lt(cat.pos.x, 4.85)
		walking += 1 if i > 200 and cat.state == Fauna.St.FOLLOW else 0
	assert_lt(walking, 20, "and does not keep walking on the spot")


## The covey is behind a house: a bird that wants to catch up ran through it, or on the spot in front of it.
func test_a_sandgrouse_does_not_run_at_a_wall() -> void:
	var fa := _fauna()
	_wall(fa, 5.0)
	await wait_physics_frames(2)
	var a := _animal(fa, "sandgrouse", Vector3(4, 0, 0))
	var running: int = 0
	for i: int in 100:
		fa.age += 0.05
		a.home = Vector3(8, 0, 0)  # the first bird of its covey
		fa._update(a, 0.05)
		running += 1 if a.base > 0.0 else 0
	assert_lt(a.pos.x, 4.85, "it stays on its side")
	assert_lt(running, 5, "and stands still there")


## A street is repaired and a lamp post is gone: the bird on it sat on in the air.
func test_a_bird_whose_perch_is_gone_flies_off() -> void:
	var fa := _fauna()
	fa.space.perches.append(Vector3(10, 5, 0))
	fa.space.perches.append(Vector3(14, 5, 0))
	var a := _animal(fa, "pigeon", Vector3(10, 5, 0), 0)
	var b := _animal(fa, "pigeon", Vector3(14, 5, 0), 1)
	for o: Fauna.Animal in fa.animals:
		o.state = Fauna.St.PERCH
		o.perch = true
	fa._space_next = FaunaSpace.new()  # the next look round finds only the second lamp
	fa._space_next.perches.append(Vector3(14, 5, 0))
	fa._space_step()
	assert_eq(fa.space.perches.size(), 1)
	for i: int in 300:
		fa.age += 0.05
		fa._update(a, 0.05)
	assert_lt(a.pos.y, 0.2, "it came down to the ground")
	assert_eq(b.state, Fauna.St.PERCH, "the other one stays on its lamp")
	assert_true(b.perch)
