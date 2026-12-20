extends "res://tests/test_opus_124.gd"
## O124 probe (prints the ledger matrix used in docs/opus/O124.md). Run with
## -gtest=res://tools/opus/o124/probe.gd -gunit_test_name=probe

func test_probe_rollbacks() -> void:
	var rows: Array = []
	for how: String in ["replace", "backup"]:
		for gen: String in ["old", "d5", "d5_far", "d6", "final"]:
			after_each()
			before_each()
			_build()
			var ref := _ledger()
			var paid_parts := 0.0
			for r: Dictionary in _paid:
				paid_parts += float(r.parts)
			_rollback(gen, how)
			var ok := _continue()
			var first := _ledger()
			var other := 1 if SaveManager.slot == 0 else 0
			var flew := Homeward.travel_to_planet(FAR if Homeward.current_planet() == 0 else 0, null)
			var there := _ledger()
			# Can the same tier be paid a second time?
			var again := false
			if flew and Homeward.drive() < 6:
				var k := Homeward.current_planet()
				Homeward.hud_override = Homeward.leave_pct(k)
				var nd := Homeward.next_drive()
				GameState.add_currency("cubes", BigNum.from_float(float(nd.cost.cubes)))
				GameState.add_currency("parts", BigNum.from_float(float(nd.cost.parts)))
				again = Homeward.drive_blocker() == "" and Homeward.buy_drive()
				Homeward.hud_override = -1.0
			var row := {"how": how, "gen": gen, "ok": ok, "ref_drive": ref.drive, "ref_parts": ref.parts,
				"drive": first.drive, "parts": first.parts, "cubes": first.cubes, "slot": first.slot, "worlds": first.worlds,
				"flew": flew, "drive_there": there.drive, "parts_there": there.parts, "cubes_there": there.cubes,
				"rebought": again, "paid_parts": paid_parts}
			print("[o124] row ", JSON.stringify(row))
			rows.append(row)
	assert_eq(rows.size(), 10)


## The game's own backups: after every step of the build, lose one file and Continue.
func test_probe_backups() -> void:
	for damage: String in ["missing", "garbage"]:
		for lose: String in ["profile", "slot_0", "slot_1"]:
			for stop: int in range(1, 8):
				after_each()
				before_each()
				var drive_then := _build(stop)
				var ref := _ledger()
				SaveManager.finish_write()
				var path := CradleMode.profile_path() if lose == "profile" else SaveManager.slot_path(int(lose.right(1)))
				if not FileAccess.file_exists(path + SaveManager.BACKUP_EXT):
					continue
				if damage == "missing":
					DirAccess.remove_absolute(path)
				else:
					FileAccess.open(path, FileAccess.WRITE).store_string("not a save")
				var ok := _continue()
				var row := {"damage": damage, "lose": lose, "stop": stop, "ok": ok, "drive_then": drive_then, "ref": ref, "after": _ledger()}
				print("[o124] nat ", JSON.stringify(row))


