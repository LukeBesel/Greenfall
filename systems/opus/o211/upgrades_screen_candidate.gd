extends UpgradesScreen
## O211 candidate fix (not live; tests only). The proposed production diff is in docs/opus/O211.md.
## close_screen() starts a 0.1 s fold (HoloFrame.fold) and leaves the glass visible until it ends:
## the focused row and every button under the pointer still took a confirm. From the moment the
## screen is closed nothing on it takes focus or the mouse; opening it again gives both back.


func open_screen() -> void:
	_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	super()


func close_screen() -> void:
	if not is_open:
		return
	_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	super()
