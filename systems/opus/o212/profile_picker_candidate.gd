extends ProfilePicker
## O212 candidate fix (not live; tests only). The proposed production diff is in docs/opus/O212.md.
## Once a profile/world is chosen (`go`), the picker takes no more focus or clicks: a second confirm
## from the other hand (Enter and pad A in the same frame or the next) ran Continue twice, and during
## the title's 0.45 s fade the pad could still switch the profile, delete or start over in another.


func _ready() -> void:
	super()
	go.connect(_lock)


func _lock() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED


func open_picker() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	super()
