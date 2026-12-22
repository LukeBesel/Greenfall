extends GutTest
## F164. Round, legacy, demo and full saves across prefix adoption and repeated sign-in, with
## two fake accounts. Run:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_164.gd -gexit
## Simulated: Steam accounts and clouds (one fake cloud per account and app), the computers.
## Real: SaveManager.migrate_to_profiles / import_flat_tree / import_demo_tree and SteamCloud.

const Machine := preload("res://tools/fable/f164/machine.gd")
const Device := preload("res://tools/fable/f161/device.gd")
const ROOT := "user://fable_f164"


func before_each() -> void:
	Device.wipe(ROOT)


func after_all() -> void:
	Device.wipe(ROOT)


## Everything an old player can have, for one account on one computer.
func _seed(m: Machine, acct: String) -> void:
	m.other_pc("full", acct, "slot_0.save", "legacy", 1)        # cloud, before profiles
	m.other_pc("full", acct, "profile.save", "legacy", 1)
	m.other_pc("full", acct, "p2_slot_0.save", "flat", 2)        # cloud, flat game with profiles
	m.other_pc("full", acct, "r_p3_slot_0.save", "round", 3)     # cloud, the game as it is now
	m.other_pc("demo", acct, "r_p1_slot_0.save", "round", 1)     # the demo's own cloud
	m.old_local("full", acct, 0, "slot_1.save")                  # disk, before profiles
	m.old_local("full", acct, 2, "slot_4.save")                  # disk, flat profile 2
	m.old_local("demo", acct, 0, "slot_0.save")                  # disk, old flat demo


func _report(tag: String, l: Dictionary) -> void:
	print("[f164] %s: account %d, app %d, profile %d, tree %d" % [tag, (l.account as Array).size(), (l.app as Array).size(), (l.profile as Array).size(), (l.tree as Array).size()])
	for k: String in l:
		for line: String in (l[k] as Array).slice(0, 3):
			print("[f164]    %s leak: %s" % [k, line])


func test_one_account_every_kind_of_save_stays_in_its_place() -> void:
	var m := Machine.new(ROOT.path_join("pc"))
	_seed(m, "anna")
	for app: String in ["demo", "full"]:
		m.launch(app, "anna")
	m.play("full", "anna", 1, 0)
	m.play("full", "anna", 2, 1)
	m.play("demo", "anna", 1, 0)
	for i: int in 3:
		m.launch("full", "anna")
		m.launch("demo", "anna")
	var l: Dictionary = m.leaks()
	_report("one account", l)
	assert_eq(Machine.count(l), 0, "no save is anywhere it must not be")
	# The documented moves did happen (so the rules above were really exercised).
	var cloud: Dictionary = m.cloud_of("anna", "full").files
	assert_true(cloud.has("p1_slot_0.save") and cloud.has("p1_profile.save"), "legacy cloud saves were adopted into profile 1")
	assert_true(cloud.has("slot_0.save"), "and the legacy originals are still there")
	assert_true(FileAccess.file_exists(m.round_root("full").path_join("p3/slot_0.save")), "the round cloud save came down into the round tree")
	assert_true(FileAccess.file_exists(m.flat_root("full").path_join("p2/slot_0.save")), "the flat cloud save came down into the flat tree")
	assert_false(FileAccess.file_exists(m.flat_root("full").path_join("p3/slot_0.save")), "a round save never lands in the flat tree")
	assert_false(m.cloud_of("anna", "demo").files.has("r_p3_slot_0.save"), "a full-game save never reaches the demo's cloud")


func test_repeated_sign_in_changes_nothing_after_the_first() -> void:
	var m := Machine.new(ROOT.path_join("pc"))
	_seed(m, "anna")
	m.launch("demo", "anna")
	m.launch("full", "anna")
	m.launch("full", "anna")  # the second start picks up what the first sync brought down
	var before: Dictionary = m.snapshot()
	var writes: int = m.cloud_of("anna", "full").writes.size() + m.cloud_of("anna", "demo").writes.size()
	for i: int in 5:
		assert_eq(int(m.launch("full", "anna").get("adopted", -1)), 0, "sign-in %d adopts nothing again" % (i + 2))
		m.launch("demo", "anna")
	var after: Dictionary = m.snapshot()
	assert_eq(after.keys().size(), before.keys().size(), "no file appears or disappears")
	var changed: Array = []
	for k: String in after:
		if after[k] != before.get(k, PackedByteArray()):
			changed.append(k)
	assert_eq(changed, [], "no file's bytes change over five more sign-ins")
	var rewrites: int = m.cloud_of("anna", "full").writes.size() + m.cloud_of("anna", "demo").writes.size() - writes
	print("[f164] five more sign-ins: %d files, 0 changed, %d cloud uploads of unchanged files" % [after.size(), rewrites])


func test_two_accounts_on_two_computers_never_meet() -> void:
	var a := Machine.new(ROOT.path_join("pc_a"))
	var b := Machine.new(ROOT.path_join("pc_b"))
	for pair: Array in [[a, "anna"], [b, "ben"]]:
		_seed(pair[0], pair[1])
		for i: int in 3:
			pair[0].launch("demo", pair[1])
			pair[0].launch("full", pair[1])
			pair[0].play("full", pair[1], 1 + i % 3, i)
		assert_eq(Machine.count(pair[0].leaks()), 0, "%s's computer is clean" % pair[1])


func _shared(guard: bool) -> Machine:
	var m := Machine.new(ROOT.path_join("shared_guard" if guard else "shared"))
	m.guard = guard
	_seed(m, "anna")
	m.other_pc("full", "ben", "r_p1_slot_0.save", "round", 1)  # Ben's own game, from his other computer
	m.other_pc("full", "ben", "slot_0.save", "legacy", 1)
	m.launch("demo", "anna")
	m.launch("full", "anna")
	m.play("full", "anna", 1, 0)
	m.play("full", "anna", 2, 0)
	# Ben signs in to Steam on the same computer and starts the game twice.
	m.launch("full", "ben")
	m.play("full", "ben", 1, 0)
	m.launch("full", "ben")
	# Anna comes back.
	m.launch("full", "anna")
	return m


func test_two_accounts_on_one_computer_leak_into_each_others_cloud_today() -> void:
	var m: Machine = _shared(false)
	var l: Dictionary = m.leaks()
	_report("two accounts, one computer, today", l)
	assert_gt((l.account as Array).size(), 0, "saves cross between the accounts' clouds")
	var in_ben: int = 0
	var in_anna: int = 0
	for line: String in l.account:
		in_ben += 1 if line.begins_with("cloud ben/") else 0
		in_anna += 1 if line.begins_with("cloud anna/") else 0
	assert_gt(in_ben, 0, "Anna's saves were uploaded into Ben's cloud (%d files)" % in_ben)
	assert_gt(in_anna, 0, "and Ben's save went into Anna's cloud (%d files)" % in_anna)
	assert_eq((l.app as Array).size() + (l.profile as Array).size() + (l.tree as Array).size(), 0, "the app, profile and tree walls still hold")
	# Anna's own profile 1 game is no longer what her cloud holds.
	var hers: Dictionary = m._origin_of_bytes(m.cloud_of("anna", "full").files["r_p1_slot_0.save"])
	assert_eq(str(hers.get("acct")), "ben", "Anna's cloud slot now holds Ben's game")


func test_an_owner_mark_keeps_the_two_clouds_apart() -> void:
	var m: Machine = _shared(true)
	var l: Dictionary = m.leaks()
	_report("two accounts, one computer, with the owner mark", l)
	assert_eq(Machine.count(l), 0, "nothing crosses")
	assert_eq(str(m._origin_of_bytes(m.cloud_of("anna", "full").files["r_p1_slot_0.save"]).get("acct")), "anna", "Anna's cloud slot still holds her game")
	assert_true(m.cloud_of("ben", "full").files.has("r_p1_slot_0.save"), "Ben's cloud still holds his own save")
	assert_eq(str(m._origin_of_bytes(m.cloud_of("ben", "full").files["r_p1_slot_0.save"]).get("acct")), "ben")
	assert_eq(str(m.launch("full", "ben").get("skipped", "")), "another account owns these saves", "Ben's start reports why it did not sync")


func test_random_histories_one_account_per_computer_never_leak() -> void:
	var total_ops: int = 0
	for sd: int in 60:
		Device.wipe(ROOT)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + sd
		var m := Machine.new(ROOT.path_join("fuzz"))
		if rng.randf() < 0.7:
			_seed(m, "anna")
		for i: int in rng.randi_range(8, 20):
			var app: String = "full" if rng.randf() < 0.7 else "demo"
			match rng.randi_range(0, 4):
				0, 1: m.launch(app, "anna")
				2: m.play(app, "anna", rng.randi_range(1, 3) if app == "full" else 1, rng.randi_range(0, 2))
				3: m.other_pc(app, "anna", "r_p%d_slot_%d.save" % [rng.randi_range(1, 3), rng.randi_range(0, 2)], "round", 0)
				4: m.old_local(app, "anna", rng.randi_range(0, 3), "slot_%d.save" % rng.randi_range(0, 2))
			total_ops += 1
		# other_pc above writes profile 0 as a placeholder: fix the tag from the name it used.
		var l: Dictionary = m.leaks()
		var real: int = (l.account as Array).size() + (l.app as Array).size() + (l.tree as Array).size()
		for line: String in l.profile:
			real += 0 if line.contains("/round/p0") else 1
		if real > 0:
			_report("seed %d" % sd, l)
		assert_eq(real, 0, "seed %d: no leak" % sd)
	print("[f164] 60 random histories, %d operations, no leak" % total_ops)
