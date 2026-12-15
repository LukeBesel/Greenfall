extends GutTest

func test_partial_stage_rotation_faults() -> void:
	var path := "user://f165.save"
	var src := "user://f165_incoming.save"
	assert_true(SaveManager.write_dict(src,{"saved_unix":200,"flags":{"payload":"new"}}))
	var bytes := FileAccess.get_file_as_bytes(src)
	for cut in [1,bytes.size()/2,bytes.size()-1]:
		for rotated in [false,true]:
			assert_true(SaveManager.write_dict(path,{"saved_unix":100,"flags":{"payload":"prior"}}))
			var valid := FileAccess.get_file_as_bytes(path)
			assert_false(SteamCloud.complete_save(bytes.slice(0,cut)))
			if rotated:
				DirAccess.remove_absolute(path+".bak")
				assert_eq(DirAccess.rename_absolute(path,path+".bak"),OK)
			# Short write followed by failed verification removes the stage.
			assert_true(SteamCloud._stage(path+".tmp",bytes.slice(0,cut)))
			assert_eq(DirAccess.remove_absolute(path+".tmp"),OK)
			assert_eq(SaveManager.read_save(path).is_empty(),rotated)
			if rotated:
				# Only while holding proof of this interrupted transaction.
				assert_eq(DirAccess.rename_absolute(path+".bak",path),OK)
			assert_eq(FileAccess.get_file_as_bytes(path),valid)
			assert_eq(SaveManager.read_save(path).flags.payload,"prior")
