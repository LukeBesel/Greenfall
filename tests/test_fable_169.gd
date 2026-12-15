extends GutTest


# Mount virtual homes under the runner's isolated user dir. Use real Zstd writes and moves.
func test_profile_migration_on_long_and_decomposed_roots() -> void:
	var homes := ["C:/Users/" + "LumiCyan/".repeat(34) + "Greenfall", "/Users/Cafe\u0301/Saves", "/Users/Café/Saves"]
	var collisions := 0
	for home: String in homes:
		for interrupted in [false, true]:
			var root := ProjectSettings.globalize_path("user://probe_%d/" % Time.get_ticks_usec() + home.replace("C:", "C_drive").trim_prefix("/"))
			var destination := root.path_join("p1")
			assert_eq(DirAccess.make_dir_recursive_absolute(destination), OK)
			var src := root.path_join("slot.save")
			var dst := destination.path_join("slot.save")
			var data := GameState.to_dict()
			data.flags = {"origin": "legacy"}
			assert_true(SaveManager.write_dict(src, data))
			if interrupted:
				assert_eq(DirAccess.rename_absolute(src, src + ".tmp"), OK)
				data.flags = {"origin": "in progress"}
				assert_true(SaveManager.write_dict(dst + ".tmp", data))
				assert_eq(preload("res://systems/fable/f169/safe_move.gd").migrate(root), 0)
				assert_eq(SaveManager.read_save(dst).flags.origin, "in progress")
				assert_eq(SaveManager.read_save(src).flags.origin, "legacy")
			var moved := SaveManager.migrate_to_profiles(root)
			var restored := SaveManager.read_save(dst)
			assert_false(restored.is_empty())
			var actual: String = restored.get("flags", {}).get("origin", "")
			if interrupted and actual == "legacy":
				collisions += 1
			if not interrupted:
				assert_eq(moved, 1)
				assert_eq(actual, "legacy")
			assert_eq(SaveManager.migrate_to_profiles(root), 0)
			print("F169 length=", root.length(), " interrupted=", interrupted, " restored=", actual)
	print("F169 overwritten pending destinations=", collisions)
