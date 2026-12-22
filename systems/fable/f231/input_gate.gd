extends RefCounted
## [F231] CANDIDATE, not wired into the game. Who has taken Lumi's keys.
##
## Today about fifteen screens, films and views each write `input.enabled = false` when they open
## and `= true` when they close (rocket, telescope, garden placer, first seed, star peek, TV, camp,
## films, the Command view, the ending...). The flag has no owner: when two overlap, the first one
## to close hands the keys back while the other is still up, and one that is cut short never hands
## them back at all. This keeps a set of owners instead: Lumi has the keys only while nobody holds
## them. A screen calls take(self_name) and give(self_name); order does not matter and a repeated
## call changes nothing.

var input: PlayerInput
var cam: Object
var _owners := {}
var _cam_owners := {}


func attach(p_input: PlayerInput, p_cam: Object = null) -> RefCounted:
	input = p_input
	cam = p_cam
	return self


## `with_camera`: the owner also stops the camera (films do; plain screens do not).
func take(owner: String, with_camera: bool = false) -> void:
	_owners[owner] = true
	if with_camera or owner == "FILM":
		_cam_owners[owner] = true
	_apply()


func give(owner: String) -> void:
	_owners.erase(owner)
	_cam_owners.erase(owner)
	_apply()


func held_by() -> Array:
	return _owners.keys()


func clear() -> void:
	_owners.clear()
	_cam_owners.clear()
	_apply()


func _apply() -> void:
	if input != null:
		var want: bool = _owners.is_empty()
		if input.enabled != want:
			input.enabled = want
	if cam != null and cam.get("input_enabled") != null:
		cam.set("input_enabled", _cam_owners.is_empty())
