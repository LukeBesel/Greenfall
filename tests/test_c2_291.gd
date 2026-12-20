extends GutTest
## C291-C295 (Claude 2, Optional companion rewards). Harness: tools/claude2/c291/companion_lab.gd.
## Real SaveManager.save_game/load_game into a private dev save dir, real CradleMode travel order,
## real LockerItems archive/restore, real trail_cat/pet_friends/Designs calls.

const Lab := preload("res://tools/claude2/c291/companion_lab.gd")
const Pets := preload("res://fauna/trail_cat.gd")
const SEED := 291

var _saved := {}


func before_all() -> void:
	_saved = {"dev": SaveManager.dev_dir, "slot": SaveManager.slot, "profile": CradleMode.profile,
		"persist": CradleMode.persist, "flags": GameState.flags, "stats": GameState.stats}
	SaveManager.dev_dir = "c2_291_lab"
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	CradleMode.persist = false


func after_all() -> void:
	for s in 8:
		SaveManager.delete_save(s)
	SaveManager.dev_dir = _saved["dev"]
	SaveManager.slot = _saved["slot"]
	CradleMode.profile = _saved["profile"]
	CradleMode.persist = _saved["persist"]
	GameState.flags = _saved["flags"]
	GameState.stats = _saved["stats"]


func _check(lab: Lab, where: String) -> bool:
	var d := lab.diff()
	if not d.is_empty() or not lab.errors.is_empty():
		fail_test("%s: %s %s" % [where, str(d), str(lab.errors)])
		return false
	return true


## C291 smoke: untamed -> fed -> selected -> reload -> travel -> back.
func test_c291_basic_lifecycle_across_reload_and_travel() -> void:
	var lab := Lab.new()
	lab.start(3, false)
	assert_true(_check(lab, "start"))
	assert_eq(Lab.encounter_ids().size(), 11)
	lab.befriend(3)
	lab.choose(3)
	lab.dress(Lab.HAT)
	lab.save()
	lab.reload()
	assert_true(_check(lab, "reload"))
	lab.travel(1)
	assert_true(_check(lab, "travel 1"))
	lab.travel(0)
	assert_true(_check(lab, "travel back"))
	assert_eq(Lab.encounter_ids().size(), 10)


## C291 model walk: 400 random production operations per run over 3 worlds, checked against the
## independent ledger after every step. Runs 0-11 new saves, 12-15 legacy (cat_friend only) saves.
func test_c291_random_walk_against_ledger() -> void:
	var total_steps := 0
	var totals := {}
	var t0 := Time.get_ticks_msec()
	for run in 16:
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED * 1000 + run
		var lab := Lab.new()
		lab.start(3, run >= 12)
		var fauna := Lab.make_fauna(run)
		add_child_autofree(fauna)
		var stray := Lab.make_cat(run % 4, "stray_%d" % run)
		var ok := _check(lab, "run %d start" % run)
		for step in 400:
			if not ok:
				break
			var r := rng.randi_range(0, 99)
			var what := ""
			if r < 22:
				var id := rng.randi_range(0, 10)
				lab.befriend(id)
				what = "befriend %d" % id
			elif r < 42:
				var id := rng.randi_range(-1, 10)
				lab.choose(id)
				what = "choose %d" % id
			elif r < 50:
				var h := Lab.HAT if rng.randf() < 0.6 else ""
				lab.dress(h)
				what = "dress '%s'" % h
			elif r < 60:
				lab.save()
				what = "save"
			elif r < 68:
				lab.save()
				lab.reload()
				what = "save+continue"
			elif r < 74:
				lab.crash()
				what = "crash+continue"
			elif r < 86:
				var w := (CradleMode.current_index() + rng.randi_range(1, 2)) % 3
				lab.travel(w)
				fauna.world = fauna.world  # same bare node; the stray is a fresh encounter per world
				stray = Lab.make_cat(run % 4, "stray_%d_%d" % [run, step])
				what = "travel %d" % w
			elif r < 94:
				var w := rng.randi_range(0, 2)
				lab.title_switch(w)
				stray = Lab.make_cat(run % 4, "stray_%d_%d" % [run, step])
				what = "title %d" % w
			elif r < 96:
				var on := rng.randf() < 0.5
				lab.looks_only(on)
				what = "looks_only %s" % on
			elif r < 98:
				lab.bank_crash()
				what = "bank+crash"
			else:
				var n := rng.randi_range(1, 3)
				lab.pet_wild(fauna, stray, n)
				what = "pet wild x%d (pets=%d)" % [n, stray.pets]
			total_steps += 1
			ok = _check(lab, "run %d step %d %s" % [run, step, what])
		for k: String in lab.ops:
			totals[k] = int(totals.get(k, 0)) + int(lab.ops[k])
	gut.p("C291 walk steps=%d ms=%d ops=%s" % [total_steps, Time.get_ticks_msec() - t0, str(totals)])
	assert_eq(total_steps, 16 * 400)
