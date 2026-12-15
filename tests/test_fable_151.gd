extends GutTest
## [F151] Legacy profiles (partly built bays, haulers over today's cap, unresolved orders) through
## two migration passes: the second pass must change nothing.
## F151_SEEDS=n widens the sample (default 40 per save version). F151_REPORT=1 prints the table.

const Legacy := preload("res://tools/fable/f151/legacy_profiles.gd")

var _keep: Dictionary


func before_each() -> void:
	_keep = GameState.to_dict()


func after_each() -> void:
	GameState.from_dict(_keep)


func _seeds() -> int:
	return int(OS.get_environment("F151_SEEDS")) if OS.get_environment("F151_SEEDS") != "" else 40


func test_a_second_migration_pass_changes_nothing() -> void:
	var n := 0
	for version: int in 7:
		for s: int in _seeds():
			var once: Dictionary = SaveManager.migrate(Legacy.from_disk(Legacy.make(s, version)))
			assert_true(SaveManager.well_formed(once))
			assert_eq(int(once["version"]), GameState.SAVE_VERSION)
			# Pass two on the same data in memory, and on the data as a save file returns it.
			var twice: Dictionary = SaveManager.migrate(once.duplicate(true))
			var from_file: Dictionary = SaveManager.migrate(Legacy.from_disk(once))
			var d := Legacy.difference(once, twice)
			if d == "":
				d = Legacy.difference(once, from_file)
			if d != "":
				fail_test("version %d seed %d: the second pass changed %s" % [version, s, d])
			n += 1
	assert_eq(n, 7 * _seeds())


func test_migration_keeps_every_order_and_retires_every_old_robot() -> void:
	for version: int in 7:
		for s: int in _seeds():
			var before: Dictionary = Legacy.make(s, version)
			var after: Dictionary = SaveManager.migrate(Legacy.from_disk(before))
			var tag := "version %d seed %d" % [version, s]
			assert_eq(Legacy.difference(before["flags"]["bay_orders_verdance"], after["flags"]["bay_orders_verdance"]), "", tag + ": Bot Bay orders are untouched (built bay or not)")
			assert_eq(Legacy.difference(before["flags"]["fabricator"], after["flags"]["fabricator"]), "", tag + ": the Fabricator's order waits for the game to price it")
			assert_eq(Legacy.difference(before["world"]["orders"], after["world"]["orders"]), "", tag)
			var text := JSON.stringify(after)
			assert_false(text.contains('"seedling"') or text.contains('"drip"'), tag + ": no planting robot is left anywhere")
			assert_false(text.contains('"role":"plant"') or text.contains('"role":"water"'), tag)
			# Haulers keep what they carried, however much that was.
			var was: Array = before["orbit"]["robots"]["robots"]
			var now: Array = after["orbit"]["robots"]["robots"]
			for i: int in was.size():
				assert_eq(Legacy.difference(was[i]["carry"], now[i]["carry"]), "", tag + ": robot %d's load" % i)


func test_the_wallet_is_converted_once() -> void:
	# What a save is worth after one pass must be what it is worth after two, and loading the
	# result into the game and saving it again must give the same wallet.
	var grew := 0
	for version: int in 7:
		for s: int in _seeds():
			var once: Dictionary = SaveManager.migrate(Legacy.from_disk(Legacy.make(s, version)))
			var w1 := Legacy.wallet(once)
			GameState.from_dict(once)
			var saved: Dictionary = Legacy.from_disk(GameState.to_dict())
			var w2 := Legacy.wallet(SaveManager.migrate(saved))
			for id: String in w1:
				# The game shows whole cubes and Parts and carries the fraction (GameState.WHOLE).
				if absf(float(w1[id]) - float(w2[id])) >= 1.0:
					grew += 1
					if grew <= 3:
						gut.p("version %d seed %d: %s %.2f then %.2f" % [version, s, id, w1[id], w2[id]])
			GameState.from_dict(saved)
			assert_eq(Legacy.difference(Legacy.from_disk(GameState.to_dict())["flags"]["bay_orders_verdance"], once["flags"]["bay_orders_verdance"]), "", "orders survive a load and a save")
	assert_eq(grew, 0, "wallets that changed by a whole unit or more on the second pass")


func test_an_old_fabricator_order_gets_one_receipt_and_one_refund() -> void:
	for s: int in _seeds():
		var once: Dictionary = SaveManager.migrate(Legacy.from_disk(Legacy.make(s, 6)))
		GameState.from_dict(once)
		var st: Dictionary = BotFabricator.state("verdance")
		var type := str(st["cur"])
		assert_true(st.has("paid"), "the game prices an order from before receipts when it first reads it")
		var receipt: Dictionary = (st["paid"] as Dictionary).duplicate()
		assert_gt(float(receipt["parts"]), 0.0)
		# Read again, and after a save and a load: the same receipt, not a second one at a new price.
		assert_eq(Legacy.difference(BotFabricator.state("verdance")["paid"], receipt), "")
		var again: Dictionary = SaveManager.migrate(Legacy.from_disk(GameState.to_dict()))
		GameState.from_dict(again)
		GameState.flags["fabricator"]["verdance"]["protected"] = true  # a setting the player changes later
		assert_eq(Legacy.difference(BotFabricator.state("verdance")["paid"], receipt), "", "seed %d %s: the receipt does not move when the reserve setting does" % [s, type])
		# The refund pays the receipt back once.
		var parts0 := GameState.get_currency("parts").to_float()
		var paid: Dictionary = BotFabricator.state("verdance")["paid"]
		var live: Dictionary = BotFabricator.state("verdance")
		live["cur"] = ""  # first, or the next read prices the order again
		live.erase("paid")
		GameState.settle_order(paid, true)
		assert_almost_eq(GameState.get_currency("parts").to_float() - parts0, float(receipt["parts"]), 0.51)
		assert_false(BotFabricator.state("verdance").has("paid"), "with no order in assembly there is nothing to price again")


func test_report_a_replay_with_the_version_stamp_lost() -> void:
	# Not a normal path: a save whose "version" key is gone is migrated from version 0 again.
	# Which steps would then apply a second time? Measured, so the risk is on file.
	var changed := {}
	var n := 0
	var wallets := 0
	for s: int in _seeds():
		var once: Dictionary = SaveManager.migrate(Legacy.from_disk(Legacy.make(s, 2)))
		var again: Dictionary = once.duplicate(true)
		again.erase("version")
		again = SaveManager.migrate(again)
		n += 1
		var d := Legacy.difference(once, again)
		if Legacy.difference(Legacy.wallet(once), Legacy.wallet(again)) != "":
			wallets += 1
		if d != "":
			var key := d.get_slice(" is ", 0)
			changed[key] = int(changed.get(key, 0)) + 1
	if OS.get_environment("F151_REPORT") != "":
		print("F151 | %d current saves migrated again with the version stamp removed | first field that changed: %s | wallets that changed: %d" % [n, changed, wallets])
	assert_true(SaveManager.well_formed({"currencies": {}, "flags": {}}), "a save with no version is accepted as an old save")
	if not changed.is_empty():
		pending("a save that has lost its version stamp is treated as version 0 and some steps apply again: %s (docs/fable/F151.md)" % [changed])
