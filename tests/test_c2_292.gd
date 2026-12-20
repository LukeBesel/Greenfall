extends GutTest
## C292-C294 (Claude 2, Optional companion rewards). Harness: tools/claude2/c291/companion_lab.gd.
## C292 duplicate treats, C293 inactive companion bonuses, C294 duplicate cosmetic IDs.

const Lab := preload("res://tools/claude2/c291/companion_lab.gd")
const Pets := preload("res://fauna/trail_cat.gd")
const Friends := preload("res://fauna/pet_friends.gd")
const STATS := ["move_speed", "scoop_width", "scoop_reach"]

var _saved := {}


func before_all() -> void:
	_saved = {"dev": SaveManager.dev_dir, "slot": SaveManager.slot, "profile": CradleMode.profile,
		"persist": CradleMode.persist, "flags": GameState.flags, "stats": GameState.stats}
	SaveManager.dev_dir = "c2_292_lab"
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	CradleMode.persist = false


func before_each() -> void:
	Waypoint.set_personal(Vector3.ZERO)


func after_all() -> void:
	for s in 8:
		SaveManager.delete_save(s)
	SaveManager.dev_dir = _saved["dev"]
	SaveManager.slot = _saved["slot"]
	CradleMode.profile = _saved["profile"]
	CradleMode.persist = _saved["persist"]
	GameState.flags = _saved["flags"]
	GameState.stats = _saved["stats"]


func _encounters() -> Friends:
	var pets: Friends = Friends.new()
	add_child_autofree(pets)
	pets.registry = Interactables.new()
	pets.add_child(pets.registry)
	return pets


func _count(name_: String) -> int:
	return (GameState.flags.get("pet_friends", []) as Array).count(name_)


# --- C292 duplicate treats ------------------------------------------------------------------------

## Every pet: E pressed five times through the real registry plus two stray direct _feed callbacks
## (a second input event or a re-entrant tween). Exactly one friendship, and nothing else in the
## save projection changes: the treat pouch is free and reusable, so no currency, stat, upgrade or
## other flag may move.
func test_c292_repeated_treats_change_only_one_friend_entry() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	var point := Vector3.UP * 1840
	var presses := 0
	var accepted := 0
	for id in Pets.NAMES.size():
		var pets := _encounters()
		pets._place(id, point)
		var before := Lab.state()
		for i in 5:
			presses += 1
			if pets.registry.try_use(point):
				accepted += 1
		pets._feed(id)
		pets._feed(id)
		var changed := Lab.diff_paths(before, Lab.state())
		assert_eq(changed, ["flags.pet_friends"], "pet %d: only the friend list changes" % id)
		assert_eq(_count(Pets.NAMES[id]), 1, "pet %d befriended once" % id)
		assert_eq(pets.registry.count(), 0, "pet %d: the treat prompt is gone" % id)
	assert_eq(accepted, Pets.NAMES.size(), "one accepted press per pet")
	gut.p("C292 treats: presses=%d accepted=%d direct_refeeds=%d" % [presses, accepted, 2 * Pets.NAMES.size()])
	assert_eq((GameState.flags["pet_friends"] as Array).size(), Pets.NAMES.size())


## Feed, then the app dies before any save: the friend is gone with the unsaved run (rollback) and
## the encounter is offered again; feeding again after Continue yields one entry. After a real
## save + Continue the encounter layer no longer offers that pet at all.
func test_c292_treat_across_crash_and_save_boundary() -> void:
	var lab := Lab.new()
	lab.start(2, false)
	var point := Vector3.UP * 1840
	var pets := _encounters()
	pets._place(6, point)
	assert_true(pets.registry.try_use(point))
	lab.owned[6] = true
	lab.crash()
	assert_eq(lab.diff(), [] as Array[String])
	assert_false(Pets.owned(6))
	assert_has(Lab.encounter_ids(), 6, "offered again after the crash")
	pets = _encounters()
	pets._place(6, point)
	assert_true(pets.registry.try_use(point))
	assert_false(pets.registry.try_use(point))
	lab.owned[6] = true
	lab.save()
	lab.reload()
	lab.travel(1)
	lab.travel(0)
	assert_eq(lab.diff(), [] as Array[String])
	assert_eq(_count("Bandit"), 1)
	assert_does_not_have(Lab.encounter_ids(), 6)
	assert_false(Pets.befriend(6))


## A damaged or hand-edited save holding the same friend twice: the Locker merge folds it on the
## next travel and nothing downstream counts it twice.
func test_c292_duplicate_friend_names_from_damaged_save_fold_on_travel() -> void:
	var lab := Lab.new()
	lab.start(2, false)
	GameState.flags["pet_friends"] = ["Bandit", "Bandit", "Pip", "Bandit"]
	lab.owned = {6: true, 9: true}
	lab.save()
	lab.reload()
	assert_eq(lab.diff().filter(func(s: String) -> bool: return not s.begins_with("pet_friends duplicate")), [] as Array[String])
	lab.travel(1)
	assert_eq(_count("Bandit"), 1, "folded on the destination world")
	lab.travel(0)
	assert_eq(_count("Bandit"), 1, "and on the way back")
	assert_eq(lab.diff(), [] as Array[String])


## Crumbs for the birds (free): a double press inside the 4 s cooldown is ignored; the Crumb Bag
## trinket is granted once however often the flock is fed.
func test_c292_crumbs_double_press_and_trinket_once() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	var fauna := Lab.make_fauna(292)
	add_child_autofree(fauna)
	var duck := Fauna.Animal.new()
	duck.sp = "duck"
	duck.kind = "swim"
	duck.key = "duck_1"
	duck.pos = Vector3(1, 0, 1)
	fauna.animals.append(duck)
	fauna._feed_target = duck
	var trinkets := int(GameState.stats.get("trinkets_found", 0))
	fauna.feed()
	fauna.feed()
	assert_eq(int(GameState.stats.get("wildlife_fed", 0)), 1, "second press inside cooldown ignored")
	for i in 6:
		fauna._feed_cool = 0.0
		fauna.feed()
	assert_eq(int(GameState.stats.get("wildlife_fed", 0)), 7)
	assert_eq((GameState.flags.get("trinkets", []) as Array).count("crumb_bag"), 1)
	assert_eq(int(GameState.stats.get("trinkets_found", 0)), trinkets + 1)


## Wild cats: petting spam adopts one cat; a second cat on the same world never replaces her.
func test_c292_wild_cat_petting_spam_adopts_once() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	var fauna := Lab.make_fauna(7)
	add_child_autofree(fauna)
	var a := Lab.make_cat(1, "a")
	var b := Lab.make_cat(2, "b")
	for i in 12:
		fauna.pet(a)
	var first: Dictionary = (GameState.flags["fauna_cat"] as Dictionary).duplicate()
	for i in 9:
		fauna.pet(b)
	assert_eq(GameState.flags["fauna_cat"], first)
	assert_false(b.named)
	assert_eq(int(GameState.stats.get("cats_petted", 0)), 21)


# --- C293 inactive companion bonus ----------------------------------------------------------------

func _stats() -> Dictionary:
	var out := {}
	for s: String in STATS:
		out[s] = Economy.stat(s)
	return out


## Every pet in every state through Economy.stat (the production consumer used by Patch):
## stranger, befriended-not-chosen, chosen, chosen+looks-only, Locker preview of another pet,
## unchosen again. Only "chosen and bonuses on" may differ from base, by exactly x1.03 on its stat.
func test_c293_only_the_chosen_pet_with_bonuses_on_changes_stats() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	var base := _stats()
	var follower: Node3D = Pets.new()
	add_child_autofree(follower)
	var checked := 0
	for id in Pets.NAMES.size():
		assert_eq(_stats(), base, "pet %d stranger" % id)
		Pets.befriend(id)
		assert_eq(_stats(), base, "pet %d befriended, not chosen" % id)
		assert_eq(Designs.breakdown(Designs.COMPANIONS[id][1]), [] as Array[Dictionary])
		# Locker preview: the follower shows the pet but trail_cat is not written.
		follower.preview = true
		follower.trial = id
		follower.refresh()
		assert_eq(_stats(), base, "pet %d previewed" % id)
		follower.preview = false
		Pets.select(id)
		for s: String in STATS:
			var want: float = base[s] * (1.03 if Designs.COMPANIONS[id][1] == s else 1.0)
			assert_almost_eq(Economy.stat(s), want, 1e-9, "pet %d chosen: %s" % [id, s])
		Designs.set_looks_only(true)
		assert_eq(_stats(), base, "pet %d chosen, looks only" % id)
		Designs.set_looks_only(false)
		Pets.select(-1)
		assert_eq(_stats(), base, "pet %d walking alone again (exact, no drift)" % id)
		checked += 6
	gut.p("C293 state checks=%d" % checked)


## Aids (Bandit's night lens, Waffles' spring paw), an adopted wild cat, a styled hat and Juno add
## nothing while the pet is not chosen.
func test_c293_aids_hats_and_wild_cat_are_cosmetic_when_inactive() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	var base := _stats()
	var pets := _encounters()
	var point := Vector3.UP * 1840
	for id in [6, 8]:
		pets._place(id, point)
		assert_true(pets.registry.try_use(point))
	Pets.select(6)
	Pets.dress(Lab.HAT)
	Pets.select(-1)
	var fauna := Lab.make_fauna(5)
	add_child_autofree(fauna)
	var cat := Lab.make_cat(0, "w")
	for i in 3:
		fauna.pet(cat)
	assert_true(GameState.flags.get("fauna_cat") is Dictionary)
	assert_eq(_stats(), base)
	var crew := {}
	for job: String in ["scoopie", "haulbug"]:
		crew[job] = Economy.robot_stat(job, "speed")
	Pets.select(8)
	for job: String in crew:
		assert_eq(Economy.robot_stat(job, "speed"), crew[job], "pets never touch crew stats")


## Juno before he is found (or after a profile carried his upgrade tiers into a world where he is
## not found yet): the director's per-frame perks (Auto-Scan, Tidy Tug) must not tick.
func test_c293_unfound_juno_runs_no_perks_even_with_max_tiers() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	GameState.flags["glim"] = {"found": false, "tiers": {"light": 3, "scan": 3, "auto": 3, "magnet": 2}}
	assert_gt(Glim.value("magnet", "radius", 0.0), 0.0, "tiers are held")
	var d: GlimDirector = autofree(GlimDirector.new())  # outside the tree: no _ready, frames driven by hand
	d.world = autofree(Node.new())
	for i in 50:
		d._process(0.2)
	assert_eq(d._auto_t, 0.0, "no Auto-Scan clock")
	assert_eq(d._mag_t, 0.0, "no Tidy Tug clock")
	assert_null(d.bot, "no bot spawned")


## Corrupt or stale trail_cat values (hand edits, older builds): the perk must agree with what the
## follower shows (chosen()). Out of range -> neither; a float or numeric string -> both.
func test_c293_perk_agrees_with_follower_for_odd_saved_values() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	var base := _stats()
	var cases: Array = [99, -5, 11, 3.0, 3.9, "3", "abc", true, null]
	var rows: Array[String] = []
	for v: Variant in cases:
		if v == null:
			GameState.flags.erase("trail_cat")
		else:
			GameState.flags["trail_cat"] = v
		var shown := Pets.chosen()
		var boosted := []
		for s: String in STATS:
			if Economy.stat(s) != base[s]:
				boosted.append(s)
		var want := [] if shown < 0 else [Designs.COMPANIONS[shown][1]]
		rows.append("%s->chosen %d boosted %s" % [str(v), shown, str(boosted)])
		assert_eq(boosted, want, "trail_cat=%s" % str(v))
	gut.p("C293 odd values: " + str(rows))


# --- C294 duplicate cosmetic IDs ----------------------------------------------------------------

## IDs that exist in several cosmetic namespaces (scan: tools/claude2/c291/scan_ids.py). Each is
## owned in its *other* namespaces, then offered to a pet as a hat: it must be refused unless it is a
## Glim hat the player owns. Ownership keys stay slot-prefixed, so no namespace grants another.
func test_c294_pet_hat_refuses_ids_owned_in_other_namespaces() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	Pets.befriend(2)
	Pets.select(2)
	GameState.flags["glim"] = {"owned": ["tops:antenna", "tops:halo", "tops:sprout", "shells:cherry",
		"shells:moss", "glows:cyan"], "found": true}
	GameState.flags["style_bought"] = ["head:halo", "head:antenna", "swatch:coral", "swatch:amber"]
	GameState.flags["ship_style"] = {"owned": ["paints:sunset", "paints:pearl", "glows:mint"]}
	GameState.flags["shop_owned"] = ["livery_halo"]
	GameState.flags["builder"] = {"inv": {"antenna": 1, "fine_sieve": 2, "propeller_cap": 1}}
	var refused := 0
	for id: String in ["antenna", "halo", "sprout", "cherry", "moss", "cyan", "coral", "amber", "sunset",
			"pearl", "mint", "livery_halo", "fine_sieve", "propeller_cap", "cap", "hats:cap_red", "Pip"]:
		Pets.dress(id)
		assert_eq(Pets.current_hat(), "", "'%s' is not a hat the player owns" % id)
		assert_false(GameState.flags.has("cat_hat_2"), "'%s' never written" % id)
		refused += 1
	gut.p("C294 refused foreign ids=%d" % refused)


## One owned Glim hat is worn by Juno and by every befriended pet at once, then travels through
## save, Continue, two planets and a title switch. Ownership stays one receipt; every wearer keeps
## its own choice; removing it from one wearer leaves the others.
func test_c294_one_hat_on_many_wearers_stays_one_receipt() -> void:
	var lab := Lab.new()
	lab.start(3, false)
	for id in Pets.NAMES.size():
		lab.befriend(id)
		lab.choose(id)
		lab.dress(Lab.HAT)
	Glim.st()["hats"] = Lab.HAT
	lab.choose(4)
	lab.save()
	lab.reload()
	lab.travel(1)
	lab.travel(2)
	lab.title_switch(0)
	assert_eq(lab.diff(), [] as Array[String])
	assert_eq(str(Glim.st().get("hats", "")), Lab.HAT, "Juno keeps wearing it")
	var owned: Array = Glim.st()["owned"]
	assert_eq(owned.count(Glim.key_of("hats", Lab.HAT)), 1, "one receipt")
	lab.choose(7)
	lab.dress("")
	lab.choose(4)
	assert_eq(Pets.current_hat(), Lab.HAT, "pet 4 still wears it")
	lab.travel(1)
	assert_eq(lab.diff(), [] as Array[String])
	for id in Pets.NAMES.size():
		var want := "" if id == 7 else Lab.HAT
		assert_eq(str(GameState.flags.get("cat_hat_%d" % id, "")), want, "pet %d" % id)


## Hats sharing a shape: owning one colour of the cap family lets a pet wear any cap colour
## (Glim.hat_owned), but never another family and never adds a receipt for the colour worn.
func test_c294_shape_family_hat_alias_adds_no_receipt() -> void:
	var lab := Lab.new()
	lab.start(1, false)
	Pets.befriend(1)
	Pets.select(1)
	var before: Array = (Glim.st()["owned"] as Array).duplicate()
	var families := Glim.hat_families()
	var allowed := 0
	var refused := 0
	for fam: String in families:
		for id: String in families[fam]:
			Pets.dress(id)
			var ok := Pets.current_hat() == id
			assert_eq(ok, fam == "cap", "%s (%s)" % [id, fam])
			if ok:
				allowed += 1
			else:
				refused += 1
			Pets.dress("")
	assert_eq(Glim.st()["owned"], before, "no receipt added by wearing")
	gut.p("C294 shape alias: allowed=%d refused=%d families=%d" % [allowed, refused, families.size()])
