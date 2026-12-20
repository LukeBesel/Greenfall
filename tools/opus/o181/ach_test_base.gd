extends GutTest
## O181-O185 · Shared harness (adapted from O099's tests/test_opus_099.gd at 83f69b05).
## Real GameState / SaveManager / Achievements / SteamService. Saves live under
## SaveManager.dev_dir = DEV inside the isolated XDG_DATA_HOME; Steam is tools/opus/o181/fake_platform.gd.

const FakePlatform := preload("res://tools/opus/o181/fake_platform.gd")

var DEV: String = "o181_test"
var _keep: Array
var _before: Dictionary
var _profile: Dictionary
var _persist: bool
var _objs: Array[Object] = []
var toasts: Array[String] = []


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled]
	SaveManager.dev_dir = DEV
	_wipe(SaveManager.old_flat_root())
	_wipe(SaveManager.root_dir())
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SteamService.detach()
	SteamService.store_now()  # clear a pending store left by an earlier suite
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	toasts.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	DevHooks.args.erase("close-planets")
	DevHooks.args.erase("open-planets")
	SteamService.detach()
	SteamService.store_now()
	_wipe(SaveManager.old_flat_root())
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	GameState.from_dict(_before)
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	for o: Object in _objs:
		if is_instance_valid(o):
			o.free()
	_objs.clear()


func _on_toast(t: String, _k: String) -> void:
	toasts.append(t)


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func fake() -> Object:
	var f: Object = FakePlatform.new()
	_objs.append(f)
	return f


## Save through the real writer, forget everything, Continue through the real loader.
func relaunch() -> bool:
	if not SaveManager.save_game(false):
		return false
	GameState.new_game()
	return SaveManager.load_game()


## Write the current state as a historical save of `version` with `edit` applied to the raw dict,
## then Continue through the real loader (migrate, from_dict, game_loaded).
func load_legacy(version: int, edit: Callable = Callable()) -> bool:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	d["version"] = version
	if edit.is_valid():
		edit.call(d)
	if not SaveManager.write_dict(SaveManager.slot_path(), d):
		return false
	GameState.new_game()
	return SaveManager.load_game()


## Ids whose toast line was shown ("Achievement: <name>. ...").
func toasted(id: String) -> int:
	var a: Dictionary = Achievements.def(id)
	var line: String = tr("Achievement: %s. %s") % [tr(str(a.get("name", id))), tr(str(a.get("desc", "")))]
	return toasts.count(line)


## A live tracker node as the slice adds it (world null: no codex lesson / objectives).
func tracker() -> Achievements:
	var n := Achievements.new()
	add_child_autofree(n)
	return n
