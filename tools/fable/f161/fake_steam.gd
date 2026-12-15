extends RefCounted
## F161-F165. A fake Steam Remote Storage with the method names steam/steam_cloud.gd calls on the
## GodotSteam singleton (fileWrite, fileRead, fileExists, getFileSize, fileDelete, getFileCount,
## getFileNameAndSize, isCloudEnabledForAccount/App). One instance is one account's cloud for one
## app; two devices share it by holding the same object. No real Steam, account or network.
##
## Faults (F162), each keyed by cloud file name or "*":
##   read_fault[name] = "timeout"   fileRead answers {ret=false} (what a timed-out read looks like)
##                    = "partial"   fileRead answers ret=true with only the first half of the bytes
##   size_fault[name] = N           getFileSize answers N (a stale size report) instead of the size
##   count_fault = N                getFileCount answers N (a stale, shorter listing); -1 = honest
##   name_fault[i] = true           getFileNameAndSize(i) answers an empty name (timed out)
## Every write and delete is logged with what it replaced, so a test can ask which write destroyed
## what (`writes`: [{name, by, old_size, new_size, old_bytes}]).

var files: Dictionary = {}          # name -> PackedByteArray
var cloud_on: bool = true
var read_fault: Dictionary = {}
var size_fault: Dictionary = {}
var count_fault: int = -1
var name_fault: Dictionary = {}
var writes: Array = []
var reads: Array = []
var who: String = ""                # set by the device that is talking, for the log
var quota_bytes: int = -1           # -1 = no limit


func isCloudEnabledForAccount() -> bool: return cloud_on
func isCloudEnabledForApp() -> bool: return cloud_on


func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
	if quota_bytes >= 0 and _used() - _size_of(n) + data.size() > quota_bytes:
		return false
	writes.append({"name": n, "by": who, "old_size": _size_of(n), "new_size": data.size(), "old_bytes": files.get(n, PackedByteArray())})
	files[n] = data
	return true


func fileRead(n: String, size: int) -> Dictionary:
	var fault: String = str(read_fault.get(n, read_fault.get("*", "")))
	reads.append({"name": n, "by": who, "fault": fault, "size": size})
	if not files.has(n) or fault == "timeout":
		return {"ret": false, "buf": PackedByteArray()}
	var data: PackedByteArray = files[n]
	if fault == "partial":
		return {"ret": true, "buf": data.slice(0, data.size() / 2)}
	return {"ret": true, "buf": data.slice(0, mini(size, data.size()))}


func fileExists(n: String) -> bool: return files.has(n)


func getFileSize(n: String) -> int:
	if size_fault.has(n):
		return int(size_fault[n])
	return _size_of(n)


func fileDelete(n: String) -> bool:
	if files.has(n):
		writes.append({"name": n, "by": who, "old_size": _size_of(n), "new_size": -1, "old_bytes": files[n]})
	return files.erase(n)


func getFileCount() -> int:
	return files.size() if count_fault < 0 else mini(count_fault, files.size())


func getFileNameAndSize(i: int) -> Dictionary:
	if name_fault.has(i):
		return {"name": "", "size": 0}
	return {"name": files.keys()[i], "size": _size_of(files.keys()[i])}


func _size_of(n: String) -> int:
	return (files.get(n, PackedByteArray()) as PackedByteArray).size()


func _used() -> int:
	var t: int = 0
	for n: String in files:
		t += _size_of(n)
	return t


func clear_faults() -> void:
	read_fault.clear()
	size_fault.clear()
	name_fault.clear()
	count_fault = -1
