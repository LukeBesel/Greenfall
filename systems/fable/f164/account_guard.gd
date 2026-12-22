extends RefCounted
## F164 prototype. Remembers which Steam account a local save tree belongs to.
##
## user:// is one folder per computer, not per Steam account. When a second account signs in on
## the same computer, SteamService.attach syncs the same folders: the first account's saves are
## uploaded into the second account's cloud, and the second account's cloud saves replace local
## ones by time stamp (tests/test_fable_164.gd). The guard writes the owner's Steam id next to
## the saves on first sync; a different account then gets no sync and no upload for that tree.
## The local files stay playable (they are this computer's saves); only the clouds are kept apart.
##
## Not wired in. docs/fable/F164.md has the integration diff.

const OWNER_FILE := "cloud_owner.id"


static func owner(root: String) -> String:
	var p: String = root.path_join(OWNER_FILE)
	if not FileAccess.file_exists(p):
		return ""
	return FileAccess.get_file_as_string(p).strip_edges()


## True when `steam_id` may sync `root` with its cloud. Claims an unowned tree.
static func may_sync(root: String, steam_id: String) -> bool:
	var who: String = owner(root)
	if who == "":
		DirAccess.make_dir_recursive_absolute(root)
		var f := FileAccess.open(root.path_join(OWNER_FILE), FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(steam_id)
		f.close()
		return true
	return who == steam_id
