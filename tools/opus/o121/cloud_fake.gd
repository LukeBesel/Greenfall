extends Object
## O121: stand-in for the GodotSteam singleton's remote storage (same surface as
## tests/test_steam.gd's FakeSteam), shared by two "computers" in one test.

var files: Dictionary = {}
var achievements: Dictionary = {}


func isSteamRunning() -> bool: return true
func steamInitEx(_app_id: int, _embed: bool) -> Dictionary: return {"status": 0, "verbal": "ok"}
func run_callbacks() -> void: pass
func setAchievement(n: String) -> bool:
	achievements[n] = true
	return true
func getAchievement(n: String) -> Dictionary: return {"ret": true, "achieved": achievements.has(n)}
func setStatInt(_n: String, _v: int) -> bool: return true
func setStatFloat(_n: String, _v: float) -> bool: return true
func storeStats() -> bool: return true
func isCloudEnabledForAccount() -> bool: return true
func isCloudEnabledForApp() -> bool: return true
func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
	files[n] = data
	return true
func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
func fileExists(n: String) -> bool: return files.has(n)
func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
func fileDelete(n: String) -> bool: return files.erase(n)
func getFileCount() -> int: return files.size()
func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}
