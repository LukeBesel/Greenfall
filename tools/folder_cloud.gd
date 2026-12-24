extends Object
## Dev: a plain folder that stands in for Steam Cloud (the ISteamRemoteStorage calls SteamCloud uses), so
## two save folders can be played as two computers without Steam: `--cloud-dir=/abs/folder` on any run.

var dir: String


func _init(p_dir: String) -> void:
	dir = p_dir
	DirAccess.make_dir_recursive_absolute(dir)


func isCloudEnabledForAccount() -> bool: return true
func isCloudEnabledForApp() -> bool: return true
func fileExists(n: String) -> bool: return FileAccess.file_exists(dir.path_join(n))
func getFileSize(n: String) -> int: return FileAccess.get_file_as_bytes(dir.path_join(n)).size()
func fileDelete(n: String) -> bool: return DirAccess.remove_absolute(dir.path_join(n)) == OK
func getFileCount() -> int: return DirAccess.get_files_at(dir).size()
func getFileNameAndSize(i: int) -> Dictionary: return {"name": DirAccess.get_files_at(dir)[i], "size": 0}
func setAchievement(_n: String) -> bool: return true
func getAchievement(_n: String) -> Dictionary: return {"ret": true, "achieved": true}
func setStatInt(_n: String, _v: int) -> bool: return true
func setStatFloat(_n: String, _v: float) -> bool: return true
func storeStats() -> bool: return true


func fileRead(n: String, _size: int) -> Dictionary:
	return {"ret": fileExists(n), "buf": FileAccess.get_file_as_bytes(dir.path_join(n))}


func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
	var f := FileAccess.open(dir.path_join(n), FileAccess.WRITE)
	return f != null and f.store_buffer(data)
