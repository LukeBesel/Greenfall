extends GutTest
## The page of numbers after a planet's ending at 1280x720 and 150% interface scale (853 px wide):
## four tiles of 236 px did not fit and the last column ran off the right edge.

var _scale0: float
var _size0: Vector2i
var _locale: String


func before_each() -> void:
	_size0 = get_tree().root.size
	_scale0 = Settings.ui_scale
	_locale = TranslationServer.get_locale()


func after_each() -> void:
	TranslationServer.set_locale(_locale)
	Settings.ui_scale = _scale0
	Settings.apply_ui_scale()
	get_tree().root.size = _size0


func test_the_numbers_stay_on_a_small_screen() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	for locale: String in ["en", "fr", "de", "es", "pt", "ja"]:
		TranslationServer.set_locale(locale)
		Settings.ui_scale = 1.5
		Settings.apply_ui_scale()
		await wait_process_frames(2)
		var page := EndingStats.open(self)
		await wait_process_frames(3)
		for sc: float in [1.5, 1.25, 1.0, 1.5]:  # and when the scale changes under it
			Settings.ui_scale = sc
			Settings.apply_ui_scale()
			await wait_process_frames(3)
			var view: Rect2 = page.get_viewport().get_visible_rect().grow(1.0)
			var out: Array[String] = []
			for c: Node in page.find_children("*", "Control", true, false):
				if (c is Label or c is Button or c is PanelContainer) and not view.encloses((c as Control).get_global_rect()):
					out.append("%s %s" % [c.get("text") if not c is PanelContainer else "panel", (c as Control).get_global_rect()])
			assert_eq(out, [] as Array[String], "%s at %.2f: all inside %s" % [locale, sc, view.size])
			if sc == 1.0:
				assert_eq((page.get("_tiles")[0]["label"] as Control).get_parent().get_parent().get("size").x, 236.0, "full tiles where there is room")
		page.free()
