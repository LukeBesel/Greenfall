extends RefCounted


static func migrate(root: String) -> int:
	var p1 := root.path_join("p1")
	if DirAccess.dir_exists_absolute(p1):
		for file in DirAccess.get_files_at(p1):
			if file.ends_with(".save.tmp") or file.ends_with(".save" + SaveManager.BACKUP_EXT):
				return 0
	return SaveManager.migrate_to_profiles(root)
