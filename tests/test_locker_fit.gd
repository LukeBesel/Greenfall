extends GutTest
## Nothing in the Locker is cut off with a large interface, and the words with two meanings and the
## names put into longer lines follow the player's language.

var _flags: Dictionary
var _world: Dictionary
var _reduced: bool
var _size: Vector2i
var _factor: float
var _locale: String


func before_each() -> void:
	_flags = GameState.flags
	_world = GameState.world
	_reduced = Settings.reduced_motion
	_size = get_tree().root.size
	_factor = get_tree().root.content_scale_factor
	_locale = TranslationServer.get_locale()
	GameState.flags = {}
	GameState.world = {}
	Settings.reduced_motion = true
	YardBuilds.mark_built("locker")


func after_each() -> void:
	get_tree().root.size = _size
	get_tree().root.content_scale_factor = _factor
	get_tree().paused = false
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags
	GameState.world = _world
	Settings.reduced_motion = _reduced


func test_nothing_is_cut_off_at_150_percent() -> void:
	var cl := LockerPanel.open_overlay(null)
	var lp := cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel
	await wait_process_frames(3)
	var b := lp._editor as LumiBuilder
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		# Large, then larger: the header once kept the width of the size before.
		for factor: float in [1.0, 1.5]:
			get_tree().root.size = size
			get_tree().root.content_scale_factor = factor
			for slot: String in ["presets", "head", "bonus", "looks"]:
				b._select(slot)
				await wait_process_frames(4)
				var bad: Array[String] = []
				for d: Dictionary in UIAudit.layout([cl], get_viewport().get_visible_rect()):
					if d["kind"] in ["offscreen", "clipped"]:
						bad.append(UIAudit.line("locker", slot, d))
				assert_eq(bad, [] as Array[String], "%s at %s x%.1f" % [slot, size, factor])
	cl.free()


func test_larger_text_keeps_the_footer_on_the_page() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.content_scale_factor = 1.25
	ReadableUI.set_scale(1.2, get_tree())
	var cl := LockerPanel.open_overlay(null)
	var b := (cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel)._editor as LumiBuilder
	await wait_process_frames(6)
	var page := UIAudit.clip_rect(b._done_btn, UIAudit.rect_of(b._done_btn))
	assert_almost_eq(page.size.x, UIAudit.rect_of(b._done_btn).size.x, 1.0)
	cl.free()
	ReadableUI.set_scale(1.0, get_tree())


func test_a_long_reward_line_wraps_inside_its_row() -> void:
	var cl := LockerPanel.open_overlay(null)
	await wait_process_frames(3)
	var b := (cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel)._editor as LumiBuilder
	var short_row := b._row_btn("Name", "Short", Color.WHITE, false, true)
	var long_row := b._row_btn("Name", "A reward line that is much too long for one row of the list and has to go on below it", Color.WHITE, false, true)
	await wait_process_frames(3)
	assert_gt(long_row.size.y, short_row.size.y)
	assert_almost_eq(long_row.size.x, short_row.size.x, 1.0)
	assert_eq(UIAudit.button_clipped(long_row), "")
	cl.free()


func test_two_meanings_and_names_in_lines_are_translated() -> void:
	var t := Translation.new()
	t.locale = "eo"
	t.add_message("Clean", "PURA")
	t.add_message("Clean", "PURIGI", "robot job")
	t.add_message("Water", "AKVO")
	t.add_message("Water", "AKVUMI", "robot job")
	t.add_message("Rustlands", "RUSTEJO")
	t.add_message("Lake", "LAGO")
	t.add_message("Nettle", "URTIKO")
	t.add_message("Unlocks %s seeds", "SEMOJ: %s")
	TranslationServer.add_translation(t)
	TranslationServer.set_locale("eo")
	assert_eq(BuilderPanel.crew_name("clean"), "PURIGI")
	assert_eq(BuilderPanel.crew_name("water"), "AKVUMI")
	assert_eq(tr("Clean"), "PURA")
	assert_eq(PlanetData.biome_name(PlanetData.BIOMES.find("rustlands")), "RUSTEJO")
	assert_eq(PlanetData.biome_name(PlanetData.BIOMES.find("lake")), "LAGO")
	assert_has(Research.effect_lines("hardy_weeds"), "SEMOJ: URTIKO")
	TranslationServer.remove_translation(t)
