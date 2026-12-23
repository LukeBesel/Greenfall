class_name TapGuard
extends RefCounted
## On a controller A opens a machine's screen and A presses the row it has picked. A thumb still tapping
## from the walk there bought a robot or took off with the rocket before the list could be read. A screen
## opened by a press ignores A until it has rested for REST_MS; after that every press counts as usual.
## A keyboard is not affected: E opens, Enter confirms.

const REST_MS: int = 350

var _last_ms: int = -REST_MS


## Call as the screen opens.
func opened() -> void:
	_last_ms = Time.get_ticks_msec() if Input.is_action_pressed("interact") else -REST_MS


## True for a tap that still belongs to the opening: the screen drops it.
func takes(event: InputEvent) -> bool:
	if not event.is_pressed() or not event.is_action("interact") or not event.is_action("ui_accept"):
		return false
	var now: int = Time.get_ticks_msec()
	if now - _last_ms >= REST_MS:
		return false
	_last_ms = now
	return true
