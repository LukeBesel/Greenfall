extends GutTest
## Sleep, drink, play, herds and robots (fauna/fauna_life.gd), and each planet's own animals.


func test_bedtime_has_a_gap_between_lying_down_and_getting_up() -> void:
	var day: Dictionary = {"sleep": "night"}
	assert_false(FaunaLife.bedtime(day, 0.5, false), "dusk: still up")
	assert_true(FaunaLife.bedtime(day, 0.5, true), "the same light at dawn: still asleep")
	assert_true(FaunaLife.bedtime(day, 0.9, false))
	assert_false(FaunaLife.bedtime(day, 0.1, true))
	var owl: Dictionary = {"sleep": "day"}
	assert_true(FaunaLife.bedtime(owl, 0.0, false))
	assert_false(FaunaLife.bedtime(owl, 1.0, true))
	assert_false(FaunaLife.bedtime({}, 1.0, false), "a species with no habits never lies down")


func test_a_planet_can_send_a_shared_animal_away_and_recolour_it() -> void:
	FaunaRules.cfg()
	FaunaRules._off["planet:nowhere"] = ["rabbit"]
	assert_true(FaunaRules.in_region(FaunaRules.def("rabbit"), ["wild"]))
	assert_false(FaunaRules.in_region(FaunaRules.def("rabbit"), ["wild", "planet:nowhere"]))
	assert_true(FaunaRules.in_region(FaunaRules.def("fox"), ["wild", "planet:nowhere"]))
	FaunaRules._off.erase("planet:nowhere")


func test_min_planet_waits_for_the_whole_planet() -> void:
	var d: Dictionary = {"id": "x", "regions": ["wild"], "where": "land", "levels": [1, 5], "min_planet": 0.4}
	var ctx: Dictionary = {"hex": 1, "level": 3, "clean": true, "area": 1.0}
	FaunaRules.planet_clean = 0.2
	assert_false(FaunaRules.suits(d, ctx, ["wild"], false))
	FaunaRules.planet_clean = 0.4
	assert_true(FaunaRules.suits(d, ctx, ["wild"], false))
	FaunaRules.planet_clean = 1.0


func test_young_come_with_a_group_and_know_their_mother() -> void:
	var duck: Dictionary = FaunaRules.def("duck")
	var with_young: int = 0
	for h: int in 200:
		var n: int = FaunaRules.young_for(duck, h, 5)
		assert_eq(n, FaunaRules.young_for(duck, h, 5), "the same every time")
		assert_true(n == 0 or (n >= 3 and n <= 5))
		with_young += 1 if n > 0 else 0
	assert_between(with_young, 70, 150, "about half of the ducks have ducklings")
	assert_eq(FaunaRules.young_for(FaunaRules.def("cat"), 3, 5), 0)
	assert_eq(FaunaLife.guide_key("deer|5|y0", false), "deer|5|0")
	assert_eq(FaunaLife.guide_key("fox|12|y1", false), "fox|12|0")
	assert_eq(FaunaLife.guide_key("duck|7|y0", true), "duck|7|0")
	assert_eq(FaunaLife.guide_key("duck|7|y3", true), "duck|7|y2", "ducklings swim in a line")


func test_who_must_sit_up_high() -> void:
	assert_true(FaunaLife.wants_perch(FaunaRules.def("sparrow")["life"], 1.0), "asleep on a perch")
	assert_false(FaunaLife.wants_perch(FaunaRules.def("sparrow")["life"], 0.0), "on the ground by day")
	assert_true(FaunaLife.wants_perch(FaunaRules.def("tawny_owl")["life"], 0.0), "an owl never comes down")
	assert_false(FaunaLife.wants_perch({}, 1.0))


func test_sleepers_have_a_lying_pose() -> void:
	for id: String in ["deer", "stag", "fox"]:
		var r: FaunaRig = FaunaRig.make(id)
		add_child_autofree(r)
		assert_true(r.anim.has_animation("Sleep"), id)
		var hips: int = r.skel.find_bone("hips")
		r.play("Idle", 1.0, 0.0)
		r.advance(0.1)
		var up: float = r.skel.get_bone_global_pose(hips).origin.y
		r.play("Sleep", 1.0, 0.0)
		r.advance(0.1)
		assert_lt(r.skel.get_bone_global_pose(hips).origin.y, up * 0.55, id + " lies on the ground")


## Every animal on every planet: a model, a page in the Codex, a photo in the Collection, sane habits.
func test_every_animal_is_complete() -> void:
	var known: Array = ["sleep", "lie", "nod", "drink", "play", "watch", "watch_m", "herd", "shy", "run", "nap", "roost", "perch", "flap", "walk", "tuck_m", "young"]
	var seen: Dictionary = {}
	for d: Dictionary in FaunaRules.defs():
		var id: String = str(d["id"])
		assert_false(seen.has(id), id + " is listed once")
		seen[id] = true
		assert_true(FaunaModels.has(id) or FaunaModels.has(id + "_fly"), id + " has a model")
		assert_false(Codex.entry("animals:" + id).is_empty(), id + " has a Codex page")
		assert_false(Collection.def("pic_" + id).is_empty(), id + " has a photo")
		for k: String in d.get("life", {}):
			assert_has(known, k, id)
		if d.has("rig"):
			assert_true(FaunaRig.available(str(d["rig"])), id + " has its skinned model")
	for pid: String in PlanetCfg.ids():
		for gone: String in PlanetFiles.read(pid, "fauna.json").get("not_here", []):
			assert_true(seen.has(gone), "%s sends away %s, which exists" % [pid, gone])
		for one: String in PlanetFiles.read(pid, "fauna.json").get("looks", {}):
			assert_true(seen.has(one), "%s recolours %s, which exists" % [pid, one])


# --- Nothing left behind (a small flat field: hex 18 is a clean lake, the rest clean land) ---------

class FakeWorld:
	extends Node
	var field: HexField
	var patch: Node3D
	var hub_index: int = 0


func _fauna() -> Fauna:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(4, 10.0, 5)
	f.water_ids = {18: true}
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
	fa._lumi_pos = Vector3(500, 0, 500)
	return fa


func _animal(fa: Fauna, sp: String, pos: Vector3, life: Dictionary, k: int = 0) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = sp
	a.like = sp
	a.kind = str(FaunaRules.def(sp)["kind"])
	a.key = "%s|0|%d" % [sp, k]
	a.hex = 0
	a.pos = pos
	a.home = pos
	a.target = pos
	a.life = life
	a.act_t = 1000.0
	a.look_t = 1000.0
	a.t = 1000.0
	a.fade = 1.0
	a.state = Fauna.St.SWIM if a.kind == "swim" else Fauna.St.IDLE
	fa.animals.append(a)
	return a


func _run(fa: Fauna, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		fa.age += 0.05
		for a: Fauna.Animal in fa.animals.duplicate():
			fa._update(a, 0.05)


func test_after_sleep_no_head_stays_turned_and_no_body_sunk() -> void:
	for sp: String in ["duck", "rabbit", "pigeon", "heron", "fennec", "seal"]:
		var fa := _fauna()
		var at: Vector3 = fa.world.field.hex_center(18) if sp == "duck" else Vector3(3, 0, 0)
		var a := _animal(fa, sp, at, {"sleep": "night", "lie": 0.1})
		fa._night = 1.0
		a.act = "sleep"
		_run(fa, 6.0)
		assert_eq(a.act, "sleep", sp)
		assert_gt(absf(a.head_yaw), 0.3, sp + " turned its head to sleep")
		fa._night = 0.0
		_run(fa, 0.1)
		assert_eq(a.act, "", sp + " got up")
		a.state = Fauna.St.SWIM if sp == "duck" else (Fauna.St.IDLE if sp == "rabbit" else Fauna.St.WALK)
		a.target = a.pos + Vector3(6, 0, 0)
		_run(fa, 3.0)
		assert_lt(absf(a.head_yaw), 0.08, sp + " looks ahead again")
		assert_gt(a.bob, -0.015, sp + " stands up again")


func test_a_sleeper_that_flies_off_looks_ahead() -> void:
	var fa := _fauna()
	var a := _animal(fa, "pigeon", Vector3(3, 0, 0), {"sleep": "night", "lie": 0.05})
	fa._night = 1.0
	a.act = "sleep"
	_run(fa, 5.0)
	a.state = Fauna.St.FLY
	a.alt = 1.0
	a.target = a.pos + Vector3(60, 0, 0)
	_run(fa, 2.0)
	assert_eq(a.act, "")
	assert_eq(a.state, Fauna.St.FLY)
	assert_lt(absf(a.head_yaw), 0.08)
	assert_gt(a.bob, -0.01)


func test_crumbs_wake_a_sleeping_duck() -> void:
	var fa := _fauna()
	var c: Vector3 = fa.world.field.hex_center(18)
	var a := _animal(fa, "duck", c, {"sleep": "night", "shy": 3.0})
	fa._night = 1.0
	a.state = Fauna.St.GRAZE  # it was dabbling
	a.act = "sleep"
	_run(fa, 3.0)
	assert_eq(a.state, Fauna.St.SWIM, "not tail up all night")
	assert_eq(fa.feed_flock("duck", c + Vector3(3, 0, 0)), 1)
	_run(fa, 1.0)
	assert_eq(a.act, "", "awake")
	assert_gt(a.pos.distance_to(c), 0.1, "and on its way to the crumbs")


func test_a_sleeper_in_junk_moves_on() -> void:
	var fa := _fauna()
	var a := _animal(fa, "rabbit", fa.world.field.hex_center(8), {"sleep": "night"})
	fa._night = 1.0
	a.act = "sleep"
	_run(fa, 1.0)
	fa.world.field.hex_clean[fa.world.field.hex_at(a.pos)] = 0  # junk came down here
	a.check_t = 0.0
	_run(fa, 0.1)
	assert_ne(a.act, "sleep")


func test_one_that_leaves_does_not_sleepwalk() -> void:
	var fa := _fauna()
	var a := _animal(fa, "deer", Vector3(3, 0, 0), {"sleep": "night", "lie": 0.42})
	fa._night = 1.0
	a.act = "sleep"
	_run(fa, 4.0)
	fa._leave(a)
	assert_eq(a.act, "", "eyes open (_drive_rig reads act)")
	assert_eq(a.state, Fauna.St.LEAVE)
	fa._update_leave(a, 0.0)
	FaunaLife.step(fa, a, 0.05)
	assert_eq(a.state, Fauna.St.LEAVE)


func test_companions_let_go_of_each_other_when_removed() -> void:
	var fa := _fauna()
	var life: Dictionary = {"play": 1.0, "run": 2.6, "shy": 3.0}
	var a := _animal(fa, "rabbit", Vector3(3, 0, 0), life)
	var b := _animal(fa, "rabbit", Vector3(6, 0, 0), life, 1)
	FaunaLife._choose(fa, a)
	assert_eq(a.mate, b)
	var refs: Array[WeakRef] = [weakref(a), weakref(b)]
	fa._remove(a)
	fa._remove(b)
	a = null
	b = null
	assert_null(refs[0].get_ref(), "freed")
	assert_null(refs[1].get_ref(), "freed")
	# And when the whole world goes in the middle of a chase (a planet change).
	a = _animal(fa, "rabbit", Vector3(3, 0, 0), life)
	b = _animal(fa, "rabbit", Vector3(6, 0, 0), life, 1)
	FaunaLife._choose(fa, a)
	assert_eq(b.mate, a)
	refs = [weakref(a), weakref(b)]
	a = null
	b = null
	fa.free()
	assert_null(refs[0].get_ref(), "freed with the Fauna")
	assert_null(refs[1].get_ref(), "freed with the Fauna")


func test_no_chase_with_one_still_walking_in() -> void:
	var fa := _fauna()
	var life: Dictionary = {"play": 1.0}
	var a := _animal(fa, "rabbit", Vector3(3, 0, 0), life)
	var b := _animal(fa, "rabbit", Vector3(6, 0, 0), life, 1)
	b.set_meta("arrive", FaunaArrival.Walk.new())
	assert_null(FaunaLife._friend(fa, a))
	b.remove_meta("arrive")
	assert_eq(FaunaLife._friend(fa, a), b)


## The arctic fox comes nearer than a walker lets Lumi: it bolted each time it came to look.
func test_one_that_comes_to_look_does_not_bolt_on_the_way() -> void:
	for sp: String in ["fox", "fennec", "arctic_fox"]:
		var fa := _fauna()
		var life: Dictionary = (FaunaRules.def(sp)["life"] as Dictionary).duplicate()
		life["watch"] = 1.0
		life["nap"] = 0.0
		var a := _animal(fa, sp, Vector3(-4, 0, 0), life)
		fa._lumi_pos = Vector3(5, 0, 0)
		fa._still_t = 10.0
		fa._night = 1.0 if sp == "fennec" else 0.0
		FaunaLife._choose(fa, a)
		assert_eq(a.act, "to_watch", sp)
		var watched: bool = false
		var bolted: bool = false
		for i: int in 340:
			_run(fa, 0.05)
			watched = watched or a.act == "watch"
			bolted = bolted or a.state == Fauna.St.FLEE
		assert_true(watched, sp + " came to look")
		assert_false(bolted, sp + " did not bolt from a Lumi who stood still")


func test_a_watcher_backs_off_when_lumi_walks_up_slowly() -> void:
	var fa := _fauna()
	var a := _animal(fa, "fox", Vector3(4.2, 0, 0), {"watch": 1.0, "watch_m": 4.2})
	fa._lumi_pos = Vector3.ZERO
	a.act = "watch"
	a.act_t = 10.0
	_run(fa, 0.5)
	assert_eq(a.act, "watch")
	fa._lumi_pos = Vector3(2.7, 0, 0)
	fa._lumi_speed = 1.0
	_run(fa, 0.1)
	assert_eq(a.state, Fauna.St.FLEE)


func test_nobody_lies_down_plays_or_goes_to_look_in_the_water() -> void:
	var fa := _fauna()
	var f: HexField = fa.world.field
	var c: Vector3 = f.hex_center(18)
	var out: Vector3 = -c.normalized()
	var a := _animal(fa, "fox", c + out * 10.5, {"sleep": "night", "play": 1.0, "run": 3.0})
	assert_false(f.is_water(f.hex_at(a.pos)))
	var wet: int = 0
	for i: int in 200:
		if f.is_water(f.hex_at(fa._wander_target(a, 5.0))):
			wet += 1
	assert_eq(wet, 0, "no stroll, bed or chase ends in the lake")
	assert_false(FaunaLife._path_ok(fa, a, c), "the lake is no place to step aside to")
	# Lumi across the lake: it does not wade over to look at him.
	fa._lumi_pos = c - out * 1.0
	fa._still_t = 10.0
	a.life = {"watch": 1.0, "watch_m": 4.0}
	for i: int in 20:
		FaunaLife._choose(fa, a)
	assert_ne(a.act, "to_watch")
	# A chase straight across it stops at the shore.
	fa._lumi_pos = Vector3(500, 0, 500)
	a.life = {"play": 1.0, "run": 3.0}
	var b := _animal(fa, "fox", c - out * 10.5, a.life, 1)
	a.act = "chase"
	b.act = "flee_play"
	a.mate = b
	b.mate = a
	a.act_t = 9.0
	b.act_t = 9.0
	for i: int in 120:
		a.act_t = 9.0 if a.act != "" else a.act_t
		_run(fa, 0.05)
		if a.act == "":
			break
		assert_false(f.is_water(f.hex_at(a.pos)), "dry feet")


func test_drinking_keeps_dry_and_ends() -> void:
	var fa := _fauna()
	var f: HexField = fa.world.field
	var c: Vector3 = f.hex_center(18)
	var a := _animal(fa, "fox", c - c.normalized() * 15.0, {"drink": 1.0, "shy": 3.0})
	FaunaLife._choose(fa, a)
	assert_eq(a.act, "to_drink")
	var drank: bool = false
	for i: int in 900:
		_run(fa, 0.05)
		drank = drank or a.act == "drink"
		assert_false(f.is_water(f.hex_at(a.pos)), "on the shore")
		if drank and a.act == "":
			break
	assert_true(drank)
	assert_eq(a.act, "", "and goes on with its day")
	assert_eq(a.wet, Vector3.ZERO)


func test_a_chase_far_off_keeps_every_frame() -> void:
	var fa := _fauna()
	var life: Dictionary = {"play": 1.0}
	var cam := Camera3D.new()
	fa.world.add_child(cam)
	cam.make_current()
	fa.world.patch.position = Vector3(20, 0, 0)
	cam.position = Vector3(20, 0, 0)
	fa._plan_t = 1000.0
	fa._crickets = AudioStreamPlayer.new()
	fa.add_child(fa._crickets)
	var a := _animal(fa, "pigeon", Vector3(0, 0, 0), life)
	var b := _animal(fa, "pigeon", Vector3(5, 0, 0), life, 1)
	a.look_t = 1000.0
	a.act = "chase"
	b.act = "flee_play"
	a.mate = b
	b.mate = a
	a.act_t = 5.0
	b.act_t = 5.0
	a.state = Fauna.St.WALK
	b.state = Fauna.St.WALK
	var still: int = 0
	for i: int in 12:
		var was: Vector3 = a.pos
		fa._process(0.016)
		still += 1 if a.pos == was else 0
	assert_eq(still, 0, "a bird at a run is no calm bird")


func test_a_voice_needs_no_habits() -> void:
	var fa := _fauna()
	var a := _animal(fa, "songbird", Vector3(3, 0, 0), {})
	fa._lumi_pos = Vector3.ZERO
	for id: String in ["ui_click", "chirp", "pop"]:
		if Audio.has_sound(id):
			a.voice = id
			break
	assert_true(Audio.has_sound(a.voice), "a sound to call with")
	for i: int in 4000:
		FaunaLife.step(fa, a, 0.05)
	assert_gt(fa.voice_next, 0.0, "it called")


func test_away_from_the_globe_the_whole_planet_counts_as_clean() -> void:
	FaunaRules.planet_clean = 0.1  # left by the last planet
	var fa := _fauna()
	fa._read_planet_clean()
	assert_eq(FaunaRules.planet_clean, 1.0)


func test_a_head_turns_to_a_robot_without_a_jump() -> void:
	var fa := _fauna()
	fa.robots_until = 1.0e9
	for sp: String in ["fox", "rabbit"]:
		var a := _animal(fa, sp, Vector3(3 if sp == "fox" else 8, 0, 0), {"shy": 3.0})
		a.look_t = 0.0
		fa.robots_at = PackedVector3Array([a.pos + Vector3(-4, 0, 0)])
		var most: float = 0.0
		var far: float = 0.0
		for i: int in 60:
			var was: float = a.head_yaw
			_run(fa, 0.05)
			most = maxf(most, absf(a.head_yaw - was))
			far = maxf(far, absf(a.head_yaw))
		assert_gt(far, 0.6, sp + " looks at the robot")
		assert_lt(most, 0.35, sp + " turns, it does not snap")
		fa.robots_at = PackedVector3Array()
		_run(fa, 3.0)
		if sp == "rabbit":
			assert_lt(absf(a.head_yaw), 0.1, "and looks away when it has gone")
		fa.animals.clear()


## A deer that gets up rises; it was drawn 0.4 m higher from one frame to the next.
func test_a_skinned_animal_rises_smoothly() -> void:
	var fa := _fauna()
	var a := _animal(fa, "deer", Vector3(3, 0, 0), {"sleep": "night", "lie": 0.42})
	fa._attach_rig(a, "deer")
	fa._night = 1.0
	a.act = "sleep"
	_run(fa, 5.0)
	fa._drive_rig(a, Transform3D(Basis.IDENTITY, a.pos), 0.05)
	assert_ne(FaunaLife.lying(fa, a), "", "it lies down with its own action, not by sinking into the ground")
	var low: float = a.rig.position.y
	assert_almost_eq(low, a.pos.y, 0.02)
	fa._night = 0.0
	_run(fa, 0.05)
	fa._drive_rig(a, Transform3D(Basis.IDENTITY, a.pos), 0.05)
	assert_lt(a.rig.position.y - low, 0.15)
	_run(fa, 3.0)
	fa._drive_rig(a, Transform3D(Basis.IDENTITY, a.pos), 0.05)
	assert_almost_eq(a.rig.position.y, a.pos.y, 0.01)


# --- No search in every frame (it cost Verdance 2 ms a frame on an old Mac) -----------------------

func test_a_young_one_without_a_way_looks_again_only_now_and_then_and_still_follows() -> void:
	var fa := _fauna()
	var c: Vector3 = fa.world.field.hex_center(18)
	var out: Vector3 = -c.normalized()
	var mother := _animal(fa, "deer", c, {})  # out in the lake: no way to her
	mother.hold = true
	var kid := _animal(fa, "deer", c + out * 12.0, {"run": 3.0}, 1)
	kid.young = true
	kid.guide = mother
	kid.size = 0.6
	kid.look_t = 0.0
	var looks: Dictionary = {}
	for i: int in 40:  # 2 s
		_run(fa, 0.051)
		looks[kid.try_at] = true
	assert_ne(kid.act, "follow")
	assert_between(looks.size(), 4, 7, "about every 0.4 s")
	mother.pos = c + out * 20.0
	_run(fa, 0.5)
	assert_eq(kid.act, "follow", "off to her as soon as there is a way")
	_run(fa, 6.0)
	assert_lt(kid.pos.distance_to(mother.pos), 3.0, "and it gets there")


func test_a_chase_with_nowhere_to_run_ends() -> void:
	var fa := _fauna()
	var c: Vector3 = fa.world.field.hex_center(18)
	var out: Vector3 = -c.normalized()
	var life: Dictionary = {"play": 1.0, "run": 3.0}
	var a := _animal(fa, "rabbit", c + out * 11.0, life)
	var b := _animal(fa, "rabbit", c + out * 15.0, life, 1)
	a.home = c  # every spot it may run to lies in the lake
	a.act = "flee_play"
	b.act = "chase"
	a.mate = b
	b.mate = a
	a.act_t = 9.0
	b.act_t = 9.0
	fa._rng.seed = 5
	var ended: float = -1.0
	for i: int in 60:
		_run(fa, 0.051)
		if a.act == "" and ended < 0.0:
			ended = fa.age
	assert_between(ended, 0.0, 3.0)
	assert_eq(b.act, "", "for both")


func test_a_sleeping_bird_is_moved_every_third_frame_and_wakes_at_once() -> void:
	var fa := _fauna()
	fa._plan_t = 1000.0
	fa._crickets = AudioStreamPlayer.new()
	fa.add_child(fa._crickets)
	fa.world.patch.position = Vector3(5, 0, 0)
	var a := _animal(fa, "sparrow", Vector3.ZERO, {"sleep": "night", "shy": 2.6})
	a.act = "sleep"
	a.state = Fauna.St.SLEEP
	a.nap_until = 1000.0
	assert_true(FaunaLife.still_asleep(a))
	var moved: int = 0
	for i: int in 12:
		var bob: float = a.bob
		fa._process(0.016)
		moved += 0 if a.bob == bob else 1
	assert_eq(moved, 4)
	fa.world.patch.position = Vector3(1.0, 0, 0)
	for i: int in 3:
		fa._process(0.016)
	assert_ne(a.act, "sleep", "Lumi stands beside it")


func test_who_counts_as_still_asleep() -> void:
	var a := Fauna.Animal.new()
	a.kind = "bird"
	a.act = "sleep"
	a.state = Fauna.St.FLY
	assert_false(FaunaLife.still_asleep(a), "on its way to the perch")
	a.state = Fauna.St.PERCH
	assert_true(FaunaLife.still_asleep(a))
	a.kind = "swim"
	assert_false(FaunaLife.still_asleep(a), "a duck rides the water")


## Two rabbits stood within reach after a catch and changed roles ten times a second, trembling on the spot.
func test_who_is_caught_gets_a_head_start() -> void:
	for k: int in 4:
		var fa := _fauna()
		fa._rng.seed = k
		var life: Dictionary = {"play": 1.0, "run": 2.6, "shy": 3.0}
		var a := _animal(fa, "rabbit", Vector3(3, 0, 0), life)
		var b := _animal(fa, "rabbit", Vector3(6, 0, 0), life, 1)
		a.act = "flee_play"
		b.act = "chase"
		a.mate = b
		b.mate = a
		a.act_t = 12.0
		b.act_t = 12.0
		var turns: int = 0
		var far: float = 0.0
		for i: int in 200:  # 10 s
			var was: String = a.act
			_run(fa, 0.051)
			if a.act == "":
				break
			turns += 1 if a.act != was else 0
			far = maxf(far, a.pos.distance_to(b.pos))
		assert_between(turns, 1, 11, "one catches the other now and then")
		assert_gt(far, 1.8, "and the other one gets away")


## Two deer lay on a zebra crossing by day.
func test_nobody_lies_down_on_a_street() -> void:
	var fa := _fauna()
	var lay := CityLayout.new()
	lay.wild = false
	fa.world.field.layout = lay
	var street: Vector3 = Vector3.INF
	for i: int in 400:
		var p := Vector3(-20.0 + float(i % 20) * 2.0, 0.0, -20.0 + float(i / 20) * 2.0)
		if lay.surface_at(p.x, p.z) == CityLayout.Surface.ROAD:
			street = p
			break
	assert_ne(street, Vector3.INF, "a street to stand on")
	assert_true(FaunaLife.on_road(fa, street))
	var a := _animal(fa, "deer", street, {"sleep": "night"})
	for i: int in 30:
		var bed: Vector3 = FaunaLife.bed_spot(fa, a, 3.0)
		assert_true(bed == Vector3.INF or not FaunaLife.on_road(fa, bed), "off the carriageway")
	a.act = "to_sleep"
	FaunaLife._arrive(fa, a)
	assert_eq(a.act, "", "stopped half way over the street: it stays on its feet")
	lay.wild = true
	a.act = "to_sleep"
	FaunaLife._arrive(fa, a)
	assert_eq(a.act, "sleep", "no streets in the wild")


## The prompt stood on the screen while the cat was still to come.
func test_no_petting_a_cat_nobody_sees_yet() -> void:
	var fa := _fauna()
	var a := _animal(fa, "cat", Vector3(3, 0, 0), {})
	a.fade = 0.0
	assert_false(fa._pet_enabled(a))
	a.fade = 1.0
	assert_true(fa._pet_enabled(a))
