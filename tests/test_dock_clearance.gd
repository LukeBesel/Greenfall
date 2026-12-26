extends GutTest
## Exercise the fonts and actual containers used by the gameplay HUD at 720p
## with the interface enlarged to 150 percent.

func test_translated_readouts_fit_beside_the_tool() -> void:
	for s: String in ["NÚCLEO 100%", "CŒUR 100%", "KERN 100%", "コア 100%", "核心 100%", "NIVEAU 99", "SCHAUFEL"]:
		var px := 15 if "99" in s else 14
		var font := Hotbar.readout_face(s, px)
		assert_lte(font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, Hotbar.READOUT_W, s)
	assert_gt(83.0 - Hotbar.READOUT_W * 0.5, Hotbar.SLOT * 0.5)


func test_expanded_chest_always_has_room_beside_the_gauge() -> void:
	for count: String in ["3 / 12", "112 / 100", "1050 / 1000"]:
		var w := UITheme.face("semibold", 1).get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, HudReadable.PX_BODY).x
		assert_lte(w + Hotbar.gauge_width(w) + 10.0, Hotbar.LEVEL_W - 36.0, count)


func test_xp_uses_the_level_slot_and_gives_it_back_even_during_a_continuous_sweep() -> void:
	var dock := Hotbar.new()
	add_child_autofree(dock)
	dock.set_process(false)
	dock._on_xp(5, "pickup")
	dock._process(1.0)
	dock._on_xp(12, "pickup")
	assert_eq(dock._level_readout(), tr("+%d XP") % 17)
	dock._process(0.5)
	dock._on_xp(4, "pickup")
	assert_eq(dock._level_readout(), "%s %d" % [tr("Level").to_upper(), dock._shown_level])
	dock._process(1.2)
	dock._on_xp(8, "pickup")
	assert_eq(dock._level_readout(), tr("+%d XP") % 8)
	dock._on_leveled(10, "Scoop")
	dock._on_xp(3, "pickup")
	assert_eq(dock._level_readout(), "%s 10" % tr("Level").to_upper())
	assert_eq(dock._lvl_text, "Scoop")


func test_long_streak_caption_leaves_room_for_key_hints() -> void:
	var ev := EventHUD.new()
	add_child_autofree(ev)
	ev._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ev._root.size = Vector2(853, 480)
	ev._s_tier.text = "5/5"
	ev._s_bonus.text = "+20%"
	var caption := ev._s_tier.get_parent().get_child(0) as Label
	caption.text = "SEQUÊNCIA"
	for label: Label in [caption, ev._s_tier, ev._s_bonus]:
		label.add_theme_font_size_override("font_size", 21)
	for i: int in 4:
		await get_tree().process_frame
	var rect := ev._streak.get_global_rect()
	assert_gte(rect.position.x, 426.5 + Hotbar.LEVEL_W * 0.5 + 8.0)
	assert_lte(rect.end.x, 427.0 + Hotbar.BAND_HALF_W)
	assert_false(caption.get_global_rect().intersects(ev._s_tier.get_global_rect()))
	assert_false(ev._s_tier.get_global_rect().intersects(ev._s_bonus.get_global_rect()))
	ev._s_tier.visible = false
	ev._s_bonus.text = "+15%"
	for key: String in ["BALLEN", "DANACH", "SUIVANT", "BALLOT"]:
		caption.text = key
		await wait_process_frames(3)
		var required := caption.get_theme_font("font").get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		assert_gte(caption.size.x, required, key)
		assert_false(caption.get_global_rect().intersects(ev._s_bonus.get_global_rect()))
		assert_lte(ev._streak.get_global_rect().end.x, 427.0 + Hotbar.BAND_HALF_W)


func test_radio_defers_the_level_reward() -> void:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	var dock := Hotbar.new()
	add_child_autofree(dock)
	dock.set_process(false)
	dock._lvl_t = 2.0
	bar.show_now("Landing complete.", "wren")
	assert_true(Hotbar.radio_active())
	dock._process(0.2)
	assert_eq(dock._lvl_t, 2.0)
	assert_eq(dock.modulate.a, 0.0)
	bar.clear()
	assert_false(Hotbar.radio_active())
	dock._process(0.2)
	assert_lt(dock._lvl_t, 2.0)
	assert_eq(dock.modulate.a, 1.0)

func test_a_song_and_a_message_share_one_baseline_when_the_dock_is_hidden() -> void:
	for view in [Vector2(1280,720), Vector2(1920,1080), Vector2(1024,576), Vector2(854,480)]:
		var deck := preload("res://ui/now_playing.gd").placement(view)
		var panel := Vector2(Subtitles.radio_width(view.x),80.0)
		var start := Subtitles.radio_origin(view,panel)
		var move := Subtitles.message_with_music(view,start,panel,deck)
		assert_false(Rect2(move,panel).intersects(deck.grow(10)))
		assert_true(Rect2(Vector2.ZERO,view).encloses(Rect2(move,panel)))
		if view.x >= 1024:
			assert_almost_eq(move.y+panel.y,deck.end.y,0.5)


func test_streak_leaves_the_screen_with_the_hopper_but_keeps_its_bonus() -> void:
	var previous := Subtitles.current
	var mode := Settings.hud_mode
	var enabled := Settings.subtitles_enabled
	var upgrades := GameState.upgrades
	GameState.upgrades = {"baler": 1}
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Settings.subtitles_enabled = true
	var ev := EventHUD.new()
	var work: WorldEvents = autofree(WorldEvents.new())
	work.streak = Streak.new({"bonus_per_tier": 0.03})
	ev.events = work
	add_child_autofree(ev)
	ev.set_process(false)
	ev._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ev._root.size = Vector2(1280, 720)
	var bar := Subtitles.new()
	add_child_autofree(bar)
	Subtitles.current = bar
	work.streak.add_scoop(2)
	ev._process(0.4)
	assert_eq(ev._s_tier.text, "")
	assert_eq(ev._streak.modulate.a, 0.0)
	work.streak.add_scoop(61)
	ev._process(0.4)
	assert_true(ev._streak.is_visible_in_tree())
	assert_eq(ev._s_tier.text, "2/5")
	assert_eq(ev._s_bonus.text, "+6%")
	assert_eq(ev._s_caption.text, tr("STREAK"))
	bar.show_now("Look up.", "wren")
	ev._process(0.1)
	assert_false(ev._streak.is_visible_in_tree())
	work.streak.tick(work.streak.grace_seconds() + 0.4)
	bar.clear()
	ev._process(0.2)
	assert_true(ev._streak.is_visible_in_tree())
	assert_eq(ev._s_tier.text, "1/5")
	assert_eq(ev._s_bonus.text, "+6%")
	assert_eq(ev._s_caption.text, tr("BALE"), "the live tier fell, the load did not")
	assert_almost_eq(work.streak.take_bale_peak(), 0.06, 0.0001)
	Subtitles.current = previous
	Settings.hud_mode = mode
	Settings.subtitles_enabled = enabled
	GameState.upgrades = upgrades


class NearWorld extends Node:
	var patch: Node3D
	var hud: Node


class DockYard extends Node:
	var hud: HUD


func test_streak_distinguishes_a_saved_bale_from_a_bonus_for_the_next_scoop() -> void:
	var upgrades := GameState.upgrades
	var mode := Settings.hud_mode
	Settings.hud_mode = Settings.HudMode.MINIMAL
	GameState.upgrades = {}
	var yard := DockYard.new()
	add_child_autofree(yard)
	yard.hud = HUD.new()
	yard.hud.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(yard.hud)
	var work: WorldEvents = autofree(WorldEvents.new())
	work.world = yard
	work.streak = Streak.new(WorldEvents.cfg()["streak"])
	var ev := EventHUD.new()
	ev.events = work
	ev.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(ev)
	ev._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ev._root.size = Vector2(853, 480)
	work.streak.add_scoop(150)
	ev._process(0.5)
	assert_eq(ev._s_bonus.text, "", "no bonus advertised for the bin")
	GameState.upgrades = {"baler": 1}
	ev._process(0.5)
	assert_eq(ev._s_tier.text, "5/5")
	assert_eq(ev._s_bonus.text, "+15%")
	var price := {"value": BigNum.from_float(100.0)}
	var pressed := work.apply_bale_bonus(price)
	assert_almost_eq(pressed.value.to_float(), 115.0, 0.0001)
	ev._process(0.1)
	assert_eq(ev._s_caption.text, tr("NEXT"))
	assert_true(ev._s_bar.visible and ev._s_chain.visible)
	assert_eq(ev._s_bonus.text, "+15%")
	assert_false(ev._s_tier.visible, "keep the short row free of a second number")
	assert_eq(work.streak.bale_peak, 0, "the next load has not earned anything yet")
	work.streak.tick(work.streak.grace_seconds() + 1.0)
	ev._process(0.1)
	assert_eq(ev._s_bonus.text, "+12%", "the next scoop can still carry tier four forward")
	work.on_patch_take(0, 1.0)
	ev._process(0.1)
	assert_eq(ev._s_caption.text, tr("STREAK"))

	await wait_process_frames(4)
	var live_row := ev._streak.get_global_rect()
	# Continue restores just the paid peak on the unpressed load.
	var saved := work.streak.bale_peak
	work.streak = Streak.new(WorldEvents.cfg()["streak"])
	work.streak.bale_peak = saved
	ev._process(4.0)
	assert_eq(ev._s_caption.text, tr("BALE"))
	assert_eq(ev._s_bonus.text, "+12%")
	assert_true(ev._streak.is_visible_in_tree())
	assert_eq(ev._streak.modulate.a, 1.0, "the earned bonus survives a cooled streak")
	assert_false(ev._s_bar.visible or ev._s_chain.visible, "no empty gauge below a banked bonus")
	await wait_process_frames(4)
	var banked := ev._streak.get_global_rect()
	assert_lt(banked.size.y, live_row.size.y)
	assert_almost_eq(banked.end.y, live_row.end.y, 0.1)
	yard.hud.hotbar._lvl_t = 1.0
	ev._process(0.1)
	assert_false(ev._streak.visible, "the level reward takes precedence")
	yard.hud.hotbar._lvl_t = 0.0
	for width: float in [853.0, 1280.0, 1920.0]:
		ev._root.size.x = width
		ev._process(0.1)
		assert_true(ev._streak.visible)
		assert_eq(ev._s_bonus.text, "+12%")
	pressed = work.apply_bale_bonus(price)
	assert_almost_eq(pressed.value.to_float(), 112.0, 0.0001)
	ev._process(2.0)
	assert_eq(ev._s_bonus.text, "")
	assert_eq(ev._streak.modulate.a, 0.0)
	assert_false(work.apply_bale_bonus(price).has("streak_bonus"))
	GameState.upgrades = upgrades
	Settings.hud_mode = mode


func test_growth_shower_is_one_timed_line_with_a_clear_view_afterward() -> void:
	var saved: int = Settings.hud_mode
	var previous := AutoGrow.force
	Settings.hud_mode = Settings.HudMode.MINIMAL
	AutoGrow.force = 1
	var ev := EventHUD.new()
	add_child_autofree(ev)
	ev.set_process(false)
	ev.events = autofree(WorldEvents.new())
	ev.events.active = {"id": "rain_shower", "name": "Rain Shower", "hint": "More rain", "left": 106.0}
	ev._banner_box.visible = false
	ev._update_banner(11.0)
	assert_eq(ev._shower_elapsed, 0.0, "the radio has the screen")
	ev._banner_box.visible = true
	ev._update_banner(0.5)
	assert_eq(ev._shown_id, "rain_shower")
	assert_eq(ev._b_time.text, "1:46")
	assert_true("2" in ev._b_title.text)
	assert_false(ev._b_hint.visible)
	assert_false(ev._b_prog.visible)
	ev._update_banner(EventHUD.SHOWER_NOTICE_S)
	assert_eq(ev._shown_id, "", "the bonus continues without a permanent banner")
	Settings.hud_mode = Settings.HudMode.FULL
	ev._update_banner(0.1)
	assert_eq(ev._shown_id, "rain_shower")
	Settings.hud_mode = Settings.HudMode.MINIMAL
	ev.events.active = {"id": "robot_hiccup", "name": "Robot Hiccup", "hint": "Help", "progress": "10 m", "left": 70.0}
	ev._update_banner(12.0)
	assert_eq(ev._shown_id, "robot_hiccup")
	assert_true(ev._b_hint.visible)
	assert_true(ev._b_prog.visible)
	assert_eq(ev._shower_elapsed, 0.0)
	Settings.hud_mode = saved
	AutoGrow.force = previous


func test_a_waiting_robot_leaves_one_line_until_lumi_is_near() -> void:
	var saved: int = Settings.hud_mode
	Settings.hud_mode = Settings.HudMode.MINIMAL
	var world := NearWorld.new()
	add_child_autofree(world)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	var ev := EventHUD.new()
	add_child_autofree(ev)
	ev.set_process(false)
	ev.events = autofree(WorldEvents.new())
	ev.events.world = world
	ev.events.active = {"id": "robot_hiccup", "name": "Robot Hiccup", "hint": "Help", "progress": "60 m", "left": 290.0, "pos": Vector3(60, 0, 0)}
	ev._update_banner(0.5)
	ev._update_banner(EventHUD.TASK_NOTICE_S - 1.0)
	assert_true(ev._b_hint.visible, "first it says what to do")
	ev._update_banner(1.5)
	assert_false(ev._b_hint.visible or ev._b_prog.visible, "then one line")
	assert_eq(ev._shown_id, "robot_hiccup", "the name and the time stay")
	world.patch.position = Vector3(55, 0, 0)
	ev._update_banner(0.1)
	assert_true(ev._b_hint.visible and ev._b_prog.visible, "near the robot")
	world.patch.position = Vector3.ZERO
	ev._update_banner(0.1)
	assert_false(ev._b_hint.visible)
	ev.events.active["left"] = EventHUD.TASK_LAST_S
	ev._update_banner(0.1)
	assert_true(ev._b_hint.visible, "little time left")
	Settings.hud_mode = saved


func test_long_level_gifts_clear_the_player_at_large_interface_scales() -> void:
	var face := UITheme.face("semibold", 1)
	for view: Vector2 in [Vector2(853, 480), Vector2(1024, 576), Vector2(1280, 720)]:
		var music := preload("res://ui/now_playing.gd").placement(view)
		for height: float in [88.0, 120.0]:
			var top := view.y - Hotbar.BOTTOM_PAD - 6.0 - height
			for text: String in ["+50 cubes  Le premier cache d'objectif de Lumi  +15 pièces",
					"+50 cubes  Lumi's First Lens Cap  +15 parts", "+45.23K Würfel  Taschensternkarte  +15 Teile"]:
				var width := ceilf(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 26.0
				var plate := Rect2(roundf(view.x * 0.5) - width * 0.5, top - 28.0, width, 24.0)
				var clear := Hotbar.beside_player(plate, music, view.x - HudReadable.SAFE)
				assert_false(clear.intersects(music.grow(7.0)))
				assert_lte(clear.end.x, view.x - HudReadable.SAFE)
				assert_eq(clear.size, plate.size)
				assert_eq(clear.position.y, plate.position.y)
				assert_eq(Hotbar.beside_player(plate, Rect2(), view.x), plate)
				if view.x >= 1280.0:
					assert_eq(clear, plate, "a roomy HUD retains its centre")
			var tab := Rect2(roundf(view.x * 0.5) - 142.0, top - 26.0, 284.0, 26.0)
			assert_false(Hotbar.beside_player(tab, music, view.x - HudReadable.SAFE).intersects(music))


func test_level_award_keeps_each_wallet_token_once_while_the_radio_is_up() -> void:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	var dock := Hotbar.new()
	dock.lumi = autofree(LumiLevel.new())
	add_child_autofree(dock)
	dock.set_process(false)
	bar.show_now("Landing complete.", "wren")
	dock.lumi.last_reward = {"cubes": 15480.0, "parts": 25.0, "extra": "Lumi's First Lens Cap"}
	dock.lumi.leveled.emit(10, "Localized summary")
	dock.lumi.last_reward.clear()
	dock._process(0.5)
	assert_eq(dock._lvl_t, Hotbar.LVL_S)
	assert_eq(dock._reward.size(), 3)
	assert_eq(dock._reward[0], {"id": "cubes", "text": "+" + Currencies.exact_text(15480)})
	assert_eq(dock._reward[1], {"id": "parts", "text": "+25"})
	assert_eq(dock._reward[2], {"id": "", "text": "Lumi's First Lens Cap"})
	assert_lte(dock._reward_width(dock._font), dock.custom_minimum_size.x)
	bar.clear()
	dock.lumi.last_reward = {"cubes": 450.0, "parts": 0.0, "extra": ""}
	dock.lumi.leveled.emit(11, "New reward")
	assert_eq(dock._reward.size(), 1)
	assert_eq(dock._reward[0].text, "+450")


func test_capacity_is_the_end_of_the_gauge_even_when_overfill_is_possible() -> void:
	var bar := Hotbar.new()
	add_child_autofree(bar)
	for cap: float in [12.0, 17.0, 22.0, 105.0]:
		for fill: float in [0.0, cap - 1.0, cap, cap * 1.15]:
			bar.set_hopper(fill, cap)
			assert_almost_eq(Hotbar.gauge_fraction(bar._hopper) * cap, minf(fill, cap), 0.0001)
