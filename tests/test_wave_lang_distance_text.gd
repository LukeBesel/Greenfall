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


## In the command view the metres can stand above the badge: they are raised by what they grow, else
## the larger ones come down onto its tip.
func test_metres_above_the_badge_are_raised_by_what_they_grow() -> void:
	var badge: Control = autofree(Waypoint.Badge.new())
	autofree(badge.get("edge"))
	if not badge.has_method("distance_drop"):
		fail_test("nothing says how much lower larger metres are written")
		return
	var font := ThemeDB.fallback_font
	ReadableUI.set_scale(1.0, get_tree())
	assert_eq(float(badge.call("distance_drop", font, "48 m")), 0.0, "nothing moves at 100%")
	ReadableUI.set_scale(1.3, get_tree())
	assert_between(float(badge.call("distance_drop", font, "48 m")), 3.0, 5.0, "the height 21 px digits have more than 16 px ones")


## At the left or right edge of the screen the metres stand beside the arrow, not over or under it.
func test_metres_keep_off_the_back_of_a_sideways_arrow() -> void:
	var ev: Node = autofree(EventHUD.new())
	if not ev.has_method("dist_inset"):
		fail_test("the metres stay where they are, however wide they get")
		return
	var font: Font = HudReadable.font()
	for scale: float in Settings.TEXT_SCALES:
		ReadableUI.set_scale(scale, get_tree())
		var half: float = font.get_string_size("999 m", HORIZONTAL_ALIGNMENT_LEFT, -1, int(ev.call("dist_px"))).x * 0.5
		for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
			assert_gt(float(ev.call("dist_inset", dir)) - half, 3.0, "the arrow's back is 3 px behind its middle, at %.1f" % scale)
		assert_eq(float(ev.call("dist_inset", Vector2.UP)), 24.0, "over and under an arrow there is room")
	ReadableUI.set_scale(1.0, get_tree())
	assert_eq(float(ev.call("dist_inset", Vector2.LEFT)), 24.0, "nothing moves at 100%")


func test_the_distance_at_an_event_follows_the_text_size() -> void:
	var ev: Node = autofree(EventHUD.new())
	if not ev.has_method("dist_px"):
		fail_test("the mark does not ask for the Text size")
		return
	for scale: float in Settings.TEXT_SCALES:
		ReadableUI.set_scale(scale, get_tree())
		assert_eq(int(ev.call("dist_px")), roundi(HudReadable.PX_CAPTION * scale), "at %.1f" % scale)
