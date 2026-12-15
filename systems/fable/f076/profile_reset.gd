extends RefCounted
## F076: what has to be dropped when the player leaves one save profile for another
## (or starts a profile over). Everything else the game keeps outside the scene was
## found to be either rebuilt by a load or harmless (docs/fable/F076.md).
##
## Proposed call sites (reserved files, so only proposed): SaveManager.set_profile and
## CradleMode.reset_all, right after their finish_write().


## Notices earned in the profile being left: "new look unlocked" cards still waiting in
## Designs.pending_toasts, and the card on screen. Without this they play in the next
## profile's game, naming looks that profile does not own.
static func leave_profile() -> void:
	Designs.pending_toasts.clear()
	if is_instance_valid(DesignToast._inst):
		DesignToast._inst.queue_free()
	DesignToast._inst = null
