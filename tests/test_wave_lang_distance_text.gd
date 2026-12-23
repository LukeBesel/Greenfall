extends GutTest
## The metres under the goal's badge and under an event's mark are drawn in code: the Text size
## setting passed them by.

var _scale: float


func before_each() -> void:
	_scale = ReadableUI.scale


func after_each() -> void:
	ReadableUI.set_scale(_scale, get_tree())


func test_the_distance_under_the_goal_badge_follows_the_text_size() -> void:
	var badge: Control = autofree(Waypoint.Badge.new())
	autofree(badge.get("edge"))
	if not badge.has_method("distance_px"):
		fail_test("the badge does not ask for the Text size")
		return
	var font := ThemeDB.fallback_font
	for scale: float in Settings.TEXT_SCALES:
		ReadableUI.set_scale(scale, get_tree())
		assert_eq(int(badge.call("distance_px", font, "48 m")), roundi(16 * scale), "at %.1f" % scale)
		for caption: String in ["999 m", "1.2 km", "12,345,678 m"]:
			var px := int(badge.call("distance_px", font, caption))
			assert_gte(px, 16)
			assert_true(px == 16 or font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= 84.0, "%s at %.1f" % [caption, scale])


func test_the_distance_at_an_event_follows_the_text_size() -> void:
	var ev: Node = autofree(EventHUD.new())
	if not ev.has_method("dist_px"):
		fail_test("the mark does not ask for the Text size")
		return
	for scale: float in Settings.TEXT_SCALES:
		ReadableUI.set_scale(scale, get_tree())
		assert_eq(int(ev.call("dist_px")), roundi(HudReadable.PX_CAPTION * scale), "at %.1f" % scale)
