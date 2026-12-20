extends GutTest
## O098: rescue rewards and companion availability when the polluted spot is already restored
## (restored before Lumi gets there, by robots while she waits, or across a reload).
## Real production calls only: Locker pets (fauna/trail_cat.gd, fauna/pet_friends.gd), the
## stuck-cleaner rescue (robots/sphere/sphere_crew.gd _check_rescue), stray-cat adoption
## (fauna/fauna.gd pet/adopt/_rp_apply_rest), "clean" eggs (story/eggs.gd) and treasures
## (story/treasures.gd). Seeds: SphereGrid level 5, SphereTerrain seed 7 (as test_sphere_crew).

const Cat := preload("res://fauna/trail_cat.gd")
const PetFriends := preload("res://fauna/pet_friends.gd")

var flags: Dictionary
var stats: Dictionary
var toasts: Array[String] = []
var _g5: SphereGrid
var _t5: SphereTerrain


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	flags = GameState.flags
	stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}
	toasts.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = flags
	GameState.stats = stats


func _on_toast(msg: String, _kind: String = "") -> void:
	toasts.append(msg)


func _count(sub: String) -> int:
	return toasts.filter(func(t: String) -> bool: return sub in t).size()


# --- 1. Locker pets (incl. the rescued Bandit / Waffles) ---------------------------------------

## Every pet's meeting place and its reward ignore the junk under it: pet_friends.gd never reads
## the field, so a spot restored before (or after) Lumi arrives changes nothing.
func test_pet_encounters_do_not_read_pollution_state() -> void:
	for path: String in ["res://fauna/pet_friends.gd", "res://fauna/trail_cat.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		for word: String in ["is_clean", "is_dirty", "junk", "cells", "hex_cleaned", "field"]:
			assert_false(word in src, "%s reads %s" % [path, word])


func test_each_pet_reward_is_paid_once_through_every_entry_path() -> void:
	for id: int in Cat.NAMES.size():
		assert_true(Cat.befriend(id), "first treat for %s" % Cat.NAMES[id])
		assert_false(Cat.befriend(id), "second treat for %s" % Cat.NAMES[id])
	assert_eq((GameState.flags["pet_friends"] as Array).size(), Cat.NAMES.size())
	# Legacy cats (pre-encounter saves) and a companion carried in by the Locker count as owned:
	# the encounter can't pay or list them a second time.
	GameState.flags = {"legacy_cats": true, "trail_cat": 8}
	for id: int in Cat.NAMES.size():
		var expect_owned: bool = id < 6 or id == 8
		assert_eq(Cat.owned(id), expect_owned, "owned %d" % id)
		assert_eq(Cat.befriend(id), not expect_owned, "befriend %d" % id)
	assert_eq((GameState.flags["pet_friends"] as Array).size(), Cat.NAMES.size() - 7)


func test_rescued_pet_feeds_once_and_a_replaced_encounter_pays_nothing() -> void:
	for id: int in [6, 8]:  # Bandit (night lens) and Waffles (spring paw)
		var pets := PetFriends.new()
		add_child_autofree(pets)
		pets.registry = Interactables.new()
		pets.add_child(pets.registry)
		var point := Vector3.UP * 1840 + Vector3.RIGHT * id * 40
		pets._place(id, point)
		assert_true(pets.registry.try_use(point))
		assert_false(pets.registry.try_use(point), "pressing E again does nothing")
		# A reload re-runs _plan, which skips owned pets. Even if a stale encounter were placed
		# again (e.g. the same frame as the save), feeding it pays nothing.
		var again := PetFriends.new()
		add_child_autofree(again)
		again.registry = Interactables.new()
		again.add_child(again.registry)
		again._place(id, point)
		again.registry.try_use(point)
		assert_eq(_count("%s is your friend" % Cat.NAMES[id]), 1, "one friend toast for %s" % Cat.NAMES[id])
	assert_eq(GameState.flags["pet_friends"], ["Bandit", "Waffles"])


func test_locker_round_trips_do_not_duplicate_or_drop_pets() -> void:
	Cat.befriend(6)
	Cat.befriend(8)
	Cat.select(8)
	var profile := {}
	for i: int in 3:
		CradleMode.LockerItems.archive(profile, GameState.flags)
		CradleMode.LockerItems.restore(profile, GameState.flags, GameState.stats)
	assert_eq(GameState.flags["pet_friends"], ["Bandit", "Waffles"])
	# A fresh world restored from the Locker keeps both friends without a second encounter.
	GameState.flags = {}
	CradleMode.LockerItems.restore(profile, GameState.flags, GameState.stats)
	assert_true(Cat.owned(6) and Cat.owned(8))
	assert_false(Cat.befriend(6))
	assert_eq(Cat.chosen(), 8)


## Pets are perks or looks only: no objective, goal or chapter gate names them.
func test_no_progression_gate_needs_a_pet() -> void:
	for path: String in ["res://story/objectives.gd", "res://story/goals.gd", "res://story/chapters.gd",
			"res://story/launch_jobs.gd"]:
		if not FileAccess.file_exists(path):
			continue
		var src: String = FileAccess.get_file_as_string(path)
		for word: String in ["pet_friends", "trail_cat", "cat_friend", "fauna_cat", "robots_rescued"]:
			assert_false(word in src, "%s gates on %s" % [path, word])


# --- 2. The stuck-cleaner rescue (A Helping Hand) ---------------------------------------------

func _crew() -> Dictionary:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	# A dirty cell 30..50 m from Lumi with a water neighbour: shore mud or sand.
	var shore: int = -1
	for c: int in _g5.cell_count():
		var d: float = crew._focus_dist(_g5.centers[c])
		if d > 32.0 and d < 48.0:
			shore = c
			break
	var water: int = _g5.neighbors(shore)[0]
	cells.set_state(water, 5)
	var a: Dictionary = crew.spawn("scoopie", 0, shore, 100, "", "", _g5.centers[shore])
	var b: Dictionary = crew.spawn("scoopie", 0, shore, 100)
	var stuck: Dictionary = a
	stuck["mode"] = "work"
	stuck["job"] = crew.unit_cell(stuck)
	return {"cells": cells, "surface": surface, "crew": crew, "lumi": lumi, "stuck": stuck, "other": b}


func _start(w: Dictionary) -> SphereCrew:
	var crew: SphereCrew = w["crew"]
	crew.rescue_due = 0.0
	crew._check_rescue()
	return crew


func test_rescue_starts_only_on_a_dirty_shore_cell() -> void:
	var w := _crew()
	var u: Dictionary = w["stuck"]
	var cells: SphereCells = w["cells"]
	assert_true(cells.is_dirty(int(u["job"])), "control: the job cell starts dirty")
	cells.set_junk(int(u["job"]), 0.0)  # restored before Lumi gets there
	var crew := _start(w)
	assert_true(crew.rescue.is_empty(), "no robot is stuck in a clean cell")
	assert_eq(_count("is stuck in"), 0)


func test_rescue_pays_once_after_the_cell_is_restored_while_waiting() -> void:
	var w := _crew()
	var u: Dictionary = w["stuck"]
	var cells: SphereCells = w["cells"]
	var job: int = int(u["job"])
	var crew := _start(w)
	assert_true(is_same(crew.rescue, u), "the shore cleaner is stuck")
	assert_eq(_count("is stuck in"), 1)
	assert_eq(int(u["job"]), -1, "its job was released for the others")
	# Others restore the spot while Lumi walks over.
	cells.set_junk(job, 0.0)
	assert_false(cells.is_dirty(job))
	crew._check_rescue()
	assert_false(crew.rescue.is_empty(), "the rescue waits for Lumi (cell clean, still 30+ m away)")
	(w["lumi"] as Node3D).global_position = (w["surface"] as SphereSurface).ground(crew.unit_dir(u))
	crew._check_rescue()
	assert_true(crew.rescue.is_empty())
	assert_eq(int(GameState.stats.get("robots_rescued", 0)), 1, "A Helping Hand is still paid")
	for i: int in 5:
		crew._check_rescue()
	assert_eq(int(GameState.stats.get("robots_rescued", 0)), 1, "and only once")
	assert_eq(_count("is free"), 1)


func test_reload_mid_rescue_pays_nothing_and_frees_the_robot() -> void:
	var w := _crew()
	var crew := _start(w)
	assert_false(crew.rescue.is_empty())
	var back: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(back)
	assert_true(crew.rescue.is_empty() or not crew.units.any(func(x: Dictionary) -> bool: return is_same(x, crew.rescue)),
		"the rescue is a moment, not a saved job")
	crew._check_rescue()
	assert_eq(int(GameState.stats.get("robots_rescued", 0)), 0, "no reward without walking up")
	assert_true(crew.rescue.is_empty())


# --- 3. Stray-cat adoption: restored ground brings cats; adoption is once per save -------------

class StubWorld extends Node3D:
	var hub_index: int = 0
	var field: HexField
	var interactables: Interactables


func _fauna() -> Fauna:
	var world := StubWorld.new()
	add_child_autofree(world)
	var fa := Fauna.new()
	fa.world = world
	world.add_child(fa)
	return fa


func _stray(fa: Fauna, key: String, coat: int) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = "cat"
	a.kind = "cat"
	a.key = key
	a.coat = coat
	fa.animals.append(a)
	return a


func test_adoption_happens_once_even_with_two_cats() -> void:
	var fa := _fauna()
	var one := _stray(fa, "cat|5|0", 2)
	var two := _stray(fa, "cat|6|0", 3)
	for i: int in 3:
		fa.pet(one)
	assert_true(one.named)
	var home: Dictionary = fa.adopted_cat().duplicate()
	for i: int in 4:
		fa.pet(two)
	assert_false(two.named, "a second cat never re-adopts")
	assert_eq(fa.adopted_cat(), home)
	assert_eq(_count("decided you're hers"), 1)
	assert_eq(int(GameState.stats.get("cats_petted", 0)), 7)


## The adopted cat comes back on any visit, with no clean-ground check, so restoring (or not)
## the base she was adopted at can't make her unavailable.
func test_adopted_cat_is_desired_without_clean_ground() -> void:
	var fa := _fauna()
	GameState.flags["fauna_cat"] = {"name": "Pixel", "coat": 1, "hub": 0}
	fa._rp_apply_rest()
	assert_true(fa._desired.has("named_cat"))
	assert_eq(int((fa._desired["named_cat"] as Dictionary)["hex"]), -2, "no hex: not tied to pollution")


## Finding (low): on the globe the world's hub_index never changes (scenes/slice_orbit.gd sets it
## to 0 once), so adopt() records hub 0 wherever the cat lived, and _rp_apply_rest() brings her to
## every base on every planet. Never unavailable, never two at once (one HubFrame), but the
## "She lives at this base now" promise is not kept. This pins the current behaviour.
func test_finding_adopted_cat_hub_is_always_zero_on_the_globe() -> void:
	var fa := _fauna()
	var one := _stray(fa, "cat|9|0", 0)
	for i: int in 3:
		fa.pet(one)
	assert_eq(int(fa.adopted_cat()["hub"]), 0)
	var src: String = FileAccess.get_file_as_string("res://scenes/slice_orbit.gd")
	assert_eq(src.count("w.set(\"hub_index\""), 1, "slice_orbit sets world.hub_index once")
	assert_false("fa.hub_index" in src, "the Fauna host does not pass the frame's hub")


# --- 4. Rewards under the trash: "clean" eggs and treasures ------------------------------------

## A clean-trigger egg whose hex was restored before the hub loaded is shown at once, with no
## "under the trash" toast and no payout until Lumi uses it; found() pays once.
func test_clean_egg_on_an_already_restored_hex() -> void:
	var src: String = FileAccess.get_file_as_string("res://story/eggs.gd")
	assert_true("_refresh_visibility()\n\tif DevHooks.has(\"spawn-egg\")" in src, "flat setup refreshes at load")
	var globe: int = src.find("func _setup_globe")
	assert_gt(src.find("\t_refresh_visibility()\n", globe), globe, "globe setup refreshes at load, not only on hex_cleaned")
	GameState.flags["egg_time_capsule"] = false
	assert_false(EasterEggs.is_found("time_capsule"))


func test_treasure_keep_pays_once() -> void:
	var ids: Array = Treasures.list("verdance")
	assert_gt(ids.size(), 0)
	var id: String = str((ids[0] as Dictionary)["id"])
	assert_true(Treasures.keep(id))
	assert_false(Treasures.keep(id))
	assert_eq(int(GameState.stats.get("treasures_found", 0)), 1)
	assert_eq(Treasures.found_ids(), [id])


func _field(n: int, clean: Array) -> HexField:
	var f := HexField.new()
	f.hex_clean = PackedByteArray()
	f.hex_clean.resize(n)
	for h: int in clean:
		f.hex_clean[h] = 1
	return f


## Behaviour, not text: the load-time refresh shows a clean-trigger egg whose hex is already
## restored, without the "under the trash" toast; a dirty one stays hidden until hex_cleaned.
func test_clean_egg_visibility_at_load_and_after_restore() -> void:
	var world := StubWorld.new()
	add_child_autofree(world)
	world.field = _field(8, [3])
	var eggs := EasterEggs.new()
	eggs.world = world
	world.add_child(eggs)
	var d: Dictionary = {"trigger": "clean", "reward": {"cubes": 300}}
	var restored := Node3D.new()
	var buried := Node3D.new()
	eggs.add_child(restored)
	eggs.add_child(buried)
	eggs.placed = [{"id": "time_capsule", "part": 0, "final": false, "hex": 3, "node": restored, "def": d, "kind": "time_capsule"},
		{"id": "bottle_message", "part": 0, "final": false, "hex": 5, "node": buried, "def": d, "kind": "bottle"}]
	eggs._refresh_visibility()
	assert_true(restored.visible, "already restored: shown at load")
	assert_false(buried.visible, "still dirty: hidden")
	assert_eq(_count("under the trash"), 0, "no reveal toast for a spot restored while away")
	world.field.hex_clean[5] = 1  # robots restore it while Lumi is here
	eggs._refresh_visibility()
	assert_true(buried.visible)
	assert_eq(_count("under the trash"), 1, "one reveal toast")
	eggs._refresh_visibility()
	assert_eq(_count("under the trash"), 1, "and only one")


func test_treasure_under_restored_trash_is_shown_and_kept_once() -> void:
	var world := StubWorld.new()
	add_child_autofree(world)
	world.field = _field(8, [2])
	var tr_ := Treasures.new()
	tr_.world = world
	world.add_child(tr_)
	var d: Dictionary = {}
	for x: Dictionary in Treasures.list("verdance"):
		if str(x.get("reveal", "open")) == "clean":
			d = x
			break
	assert_false(d.is_empty(), "Verdance has a find under the trash")
	var id: String = str(d["id"])
	tr_._spawn({"id": id, "hex": 2, "pos": Vector3.ZERO, "yaw": 0.0}, d)
	var e: Dictionary = tr_.placed[0]
	(e["node"] as Node3D).visible = false
	tr_._refresh()
	assert_true((e["node"] as Node3D).visible, "hex restored before Lumi came: the find is out")
	tr_._kept(e)
	tr_._kept(e)
	assert_eq(int(GameState.stats.get("treasures_found", 0)), 1, "kept once")
	assert_eq(_count("New for your Collection"), 1)
	# A second copy (reload before the plan dropped it) is cleared, not paid.
	tr_._spawn({"id": id, "hex": 2, "pos": Vector3.ZERO, "yaw": 0.0}, d)
	tr_._refresh()
	assert_eq(tr_.placed.size(), 0)
	assert_eq(int(GameState.stats.get("treasures_found", 0)), 1)
