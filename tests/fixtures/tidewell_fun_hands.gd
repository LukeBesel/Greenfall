extends "res://tools/tw_fun_preview.gd"
## Use the real preview and its prompts in both Tidewell play-throughs.
## Its checks are the test's checks, even after saving and continuing.

var test: GutTest
var second: bool = false  # after the Continue
var saved: bool = false


func _ready() -> void:
	pass


func resuming() -> bool:
	return second


func saving() -> bool:
	return not second


func say(what: String, ok: bool) -> void:
	test.assert_true(ok, what)


func fly(site: int) -> bool:
	var speed := Engine.time_scale
	Engine.time_scale = 1.0
	var ok := true
	if purpose.site != site:
		ok = await purpose.sites.hop_to(site)
	# A landing can set purpose.site before the frame is built. Even on
	# Continue at this same site the parts need their first came() poll.
	var end_ms := Time.get_ticks_msec() + 120000
	while ok and not _arrived(site) and Time.get_ticks_msec() < end_ms:
		await get_tree().process_frame
	Engine.time_scale = speed
	var ready_here := ok and _arrived(site)
	say("flown to site %d" % site, ready_here)
	return ready_here


func _arrived(site: int) -> bool:
	var hop: HubHop = purpose.sites.hop
	var frame: HubFrame = purpose.so.hub_frame
	var yard: SitePrefab = purpose.sm.prefab(site)
	return purpose.site == site and not hop.flying and hop._veil == null \
		and frame != null and frame.hub == site and not frame._switching \
		and yard != null and yard.is_built and fun.get("_site") == site


func save_and_quit() -> void:
	saved = SaveManager.save_game()
	SaveManager.finish_write()


func end() -> void:
	pass
