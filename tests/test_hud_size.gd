extends GutTest
## HUD size (Settings.hud_scale) and Text size for text drawn in code. At 100 % every number is the one
## the HUD had before; larger, each part stays on a 1280x720 screen and clear of its neighbours.

const MiniPlayer := preload("res://ui/now_playing.gd")
const SCREEN := Vector2(1280, 720)
## [HUD size, interface scale, Text size]
const CASES: Array[Array] = [[1.0, 1.0, 1.0], [1.15, 1.0, 1.0], [1.5, 1.0, 1.0], [1.0, 1.0, 1.3],
	[1.5, 1.0, 1.3], [1.5, 1.5, 1.0], [1.5, 1.5, 1.3]]

var _hud0: float
var _ui0: float
var _text0: float
var _mode0: int
var _hints0: bool


func before_each() -> void:
	_hud0 = Settings.hud_scale
	_ui0 = Settings.ui_scale
	_text0 = Settings.text_scale
	_mode0 = Settings.hud_mode
	_hints0 = Settings.show_control_hints
	Settings.show_control_hints = true


func after_each() -> void:
	Settings.hud_mode = _mode0
	Settings.show_control_hints = _hints0
	_set_sizes(_hud0, _ui0, _text0)


## Not through Settings.changed: nothing is saved and the test window keeps its size.
func _set_sizes(hud: float, ui: float, text: float) -> void:
	Settings.hud_scale = hud
	Settings.ui_scale = ui
	Settings.text_scale = text
	ReadableUI.set_scale(Settings.text_factor(), get_tree())


func _make_hud(view: Vector2) -> HUD:
	var hud := HUD.new()
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(hud)
	hud._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud._root.size = view
	return hud


## The HUD's own frames, with the key hints up (they fade in by themselves in play).
func _settle(hud: HUD) -> void:
	for i: int in 5:
		hud._process(0.1)
		hud._hints.visible = true
		hud._hints.modulate.a = 1.0
		await wait_process_frames(2)


func _inside(view: Vector2, r: Rect2, what: String) -> void:
	assert_true(Rect2(Vector2.ZERO, view).grow(1.0).encloses(r), "%s %s is on the screen %s" % [what, r, view])


func _apart(a: Rect2, b: Rect2, what: String) -> void:
	assert_false(a.grow(-1.0).intersects(b.grow(-1.0)), "%s: %s and %s" % [what, a, b])


# --- 100 % ----------------------------------------------------------------------------------------

func test_at_100_percent_nothing_moves() -> void:
	_set_sizes(1.0, 1.0, 1.0)
	assert_eq(ReadableUI.px(15), 15)
	assert_eq(ReadableUI.drawn(), 1.0)
	assert_eq(Hotbar.level_w(), Hotbar.LEVEL_W)
	assert_eq(Hotbar.band_half_w(), Hotbar.BAND_HALF_W)
	assert_eq(MiniPlayer.placement(SCREEN), Rect2(24, 650, 264, 46))
	var none: Array[Rect2] = []
	assert_eq(Waypoint.Badge.home_slot(Rect2(Vector2.ZERO, SCREEN), none), Vector2(640, 36))
	assert_eq(Waypoint.Badge.Navigator.slot(Rect2(Vector2.ZERO, SCREEN), none), Rect2(330, 6, 620, 84))
	assert_eq(Waypoint.Badge.strip_box(Vector2(100, 50)), Rect2(32, 28, 136, 44))
	var hud := _make_hud(SCREEN)
	await _settle(hud)
	for c: Control in [hud._top_left, hud._top_right, hud._prompt_mc, hud._hints_mc, hud.hotbar]:
		assert_eq(c.scale, Vector2.ONE, str(c.name))
	assert_eq(hud._prompt_mc.get_theme_constant("margin_bottom"), 168)
	assert_eq((hud._notify.get_parent() as Control).get_theme_constant("margin_bottom"), 250)
	for side: String in ["margin_left", "margin_top"]:
		assert_eq(hud._top_left.get_theme_constant(side), HudReadable.SAFE)
	assert_eq(hud.hotbar.get_global_rect().end.y, SCREEN.y - Hotbar.BOTTOM_PAD)


# --- Larger ---------------------------------------------------------------------------------------

func test_the_parts_stay_on_screen_and_apart_at_every_size() -> void:
	for c: Array in CASES:
		_set_sizes(c[0], c[1], c[2])
		var at: String = "HUD %.2f, interface %.2f, text %.2f" % c
		var view: Vector2 = SCREEN / float(c[1])
		var hud := _make_hud(view)
		await _settle(hud)
		var s: float = Settings.hud_factor()
		var g: float = ReadableUI.drawn()
		assert_lte(g * float(c[1]), 1.51, at + ": never past 150 % in all")
		assert_almost_eq(hud._top_left.scale.x, s, 0.001, at)
		assert_almost_eq(hud.hotbar.scale.x, g, 0.001, at)
		var counter: Rect2 = hud._currency.get_global_rect()
		assert_almost_eq(counter.position.x, float(HudReadable.SAFE), 1.5, at + ": the counter keeps its margin")
		var dock: Rect2 = hud.hotbar.get_global_rect()
		assert_almost_eq(dock.get_center().x, view.x * 0.5, 1.0, at + ": the dock is centred")
		# The dock's own box is wider than what it draws: only its height has to fit.
		assert_gte(dock.position.y, 0.0, at)
		assert_lte(dock.end.y, view.y + 1.0, at)
		# The prompt starts over the dock.
		var prompt_floor: float = hud._prompt_mc.get_global_rect().end.y - hud._prompt_mc.get_theme_constant("margin_bottom") * s
		assert_lte(prompt_floor, dock.position.y + 1.5, at + ": the prompt is over the dock")
		# The key hints are beside the dock's readouts, or over them.
		var hints: Rect2 = hud._hints.get_global_rect()
		_inside(view, hints, at + ": key hints")
		assert_true(hints.position.x >= view.x * 0.5 + Hotbar.band_half_w() - 1.5 or hints.end.y <= dock.position.y + 8.0 * g,
			"%s: key hints %s clear the dock %s" % [at, hints, dock])
		_apart(hints, counter, at + ": key hints and the counter")
		# The music player is beside the level bar, or over it.
		var music: Rect2 = MiniPlayer.placement(view)
		_inside(view, music, at + ": music player")
		var level := Rect2(view.x * 0.5 - Hotbar.level_w() * 0.5, view.y - HudReadable.SAFE - 100.0 * g, Hotbar.level_w(), 100.0 * g)
		_apart(music, level, at + ": music player and level bar")
		hud.free()


func test_a_change_of_hud_size_shows_at_once_and_goes_back() -> void:
	_set_sizes(1.0, 1.0, 1.0)
	var hud := _make_hud(SCREEN)
	await _settle(hud)
	var small: Rect2 = hud._currency.get_global_rect()
	_set_sizes(1.5, 1.0, 1.0)
	hud._apply_mode()  # Settings.changed calls this
	await _settle(hud)
	assert_almost_eq(hud._currency.get_global_rect().size.x, small.size.x * 1.5, 2.0)
	_set_sizes(1.0, 1.0, 1.0)
	hud._apply_mode()
	await _settle(hud)
	assert_eq(hud._currency.get_global_rect(), small)
	assert_eq(hud._prompt_mc.get_theme_constant("margin_bottom"), 168)


func test_a_tall_goal_stack_stays_over_the_key_hints() -> void:
	_set_sizes(1.5, 1.0, 1.0)
	var hud := _make_hud(SCREEN)
	hud.goals.visible = true
	hud.goals.custom_minimum_size = Vector2(300, 480)
	await _settle(hud)
	var tall: Rect2 = hud.goals.get_global_rect()
	assert_lt(hud._top_right.scale.x, 1.5, "drawn only as large as fits")
	assert_gte(hud._top_right.scale.x, 1.0)
	_inside(SCREEN, tall, "goals")
	_apart(tall, hud._hints.get_global_rect(), "goals and key hints")
	hud.goals.custom_minimum_size = Vector2(300, 100)
	await _settle(hud)
	assert_almost_eq(hud._top_right.scale.x, 1.5, 0.001, "a short stack has the full size again")


func test_junos_tabs_still_push_the_goals_down() -> void:
	_set_sizes(1.5, 1.0, 1.0)
	var hud := _make_hud(SCREEN)
	hud.goals.visible = true
	hud.goals.custom_minimum_size = Vector2(300, 100)
	await _settle(hud)
	hud.lower_goals(90.0)
	await _settle(hud)
	var top: float = hud._top_right.get_theme_constant("margin_top") * hud._top_right.scale.y
	assert_almost_eq(top, 90.0, 1.0)


func test_the_event_banner_and_the_streak_have_room() -> void:
	for c: Array in CASES:
		_set_sizes(c[0], c[1], c[2])
		var at: String = "HUD %.2f, interface %.2f, text %.2f" % c
		var view: Vector2 = SCREEN / float(c[1])
		var ev := EventHUD.new()
		add_child_autofree(ev)
		ev._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		ev._root.size = view
		ev._streak.visible = true
		ev._fit_scale()
		await wait_process_frames(3)
		var streak: Rect2 = ev._streak.get_global_rect()
		_inside(view, streak, at + ": streak")
		assert_gte(streak.position.x, view.x * 0.5 + Hotbar.level_w() * 0.5, at + ": beside the dock")
		assert_lte(streak.end.x, view.x * 0.5 + Hotbar.band_half_w() + 1.0, at + ": inside the room kept for it")
		assert_almost_eq(streak.end.y, view.y - HudReadable.SAFE, 1.0, at + ": on the dock's lowest line")
		# The banner and the compass, between a counter and a goal card of this size.
		var s: float = Settings.hud_factor()
		var wallet := Rect2(HudReadable.SAFE, HudReadable.SAFE, 150.0 * s, 44.0 * s)
		var goal := Rect2(view.x - HudReadable.SAFE - 270.0 * s, HudReadable.SAFE, 270.0 * s, 120.0 * s)
		var width: float = EventHUD.BANNER_W * s
		var banner := Rect2(EventHUD.event_slot(view, wallet, goal, width, false), Vector2(width, 90.0 * s))
		_inside(view, banner, at + ": banner")
		_apart(banner, wallet, at + ": banner and counter")
		_apart(banner, goal, at + ": banner and goals")
		var panels: Array[Rect2] = [wallet, goal]
		var tape: Rect2 = Waypoint.Badge.Navigator.slot(Rect2(Vector2.ZERO, view), panels)
		if tape.has_area():
			_inside(view, tape, at + ": compass")
			for p: Rect2 in [wallet, goal, banner]:
				_apart(tape, p, at + ": compass")
		var home: Vector2 = Waypoint.Badge.home_slot(Rect2(Vector2.ZERO, view), panels)
		if home.is_finite():
			var strip: Rect2 = Waypoint.Badge.strip_box(home)
			_inside(view, strip, at + ": home badge")
			for p: Rect2 in panels:
				_apart(strip, p, at + ": home badge")
		ev.free()


# --- Drawn text and the layout audit ----------------------------------------------------------------

func test_drawn_text_follows_text_size_and_keeps_to_its_box() -> void:
	_set_sizes(1.0, 1.0, 1.3)
	assert_eq(ReadableUI.px(20), 26)
	var f: Font = UITheme.font()
	var room: float = f.get_string_size("Moss roller", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var px: int = ReadableUI.fit_px(f, "Moss roller", 20, room)
	assert_between(px, 20, 22)
	assert_lte(f.get_string_size("Moss roller", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, room)
	assert_eq(ReadableUI.fit_px(f, "Moss roller", 20, 1.0), 20, "never smaller than it was")
	_set_sizes(1.0, 1.5, 1.3)
	assert_eq(ReadableUI.px(20), 20, "the interface scale already makes it this large")


func test_the_audit_counts_hud_size_but_not_a_focus_swell() -> void:
	var c := Control.new()
	add_child_autofree(c)
	c.size = Vector2(100, 40)
	c.scale = Vector2.ONE * 1.5
	assert_almost_eq(UIAudit.rect_of(c).size.x, 100.0, 0.01)
	HUD.grow_from(c, Vector2.ZERO)
	assert_almost_eq(UIAudit.rect_of(c).size.x, 150.0, 0.01)
	c.size = Vector2(200, 40)
	assert_almost_eq(UIAudit.rect_of(c).size.x, 300.0, 0.01)


## At HUD size 150% the arrival card lay over the goal card and the compass.
func test_the_arrival_card_keeps_clear_of_a_large_goal_card() -> void:
	var was: float = Settings.hud_scale
	Settings.hud_scale = 1.0
	assert_eq(WorldBanner.place(1280.0), Vector2(330.0, 70.0), "as before at the normal size")
	Settings.hud_scale = 1.5
	for wide: float in [1280.0, 1920.0, 2560.0]:
		var at: Vector2 = WorldBanner.place(wide)
		assert_lte(wide * 0.5 + at.x, wide - HudReadable.SAFE - ObjectiveCard.W * Settings.hud_factor(), "%d: beside the goal card" % wide)
		assert_gte(at.y, 70.0 * Settings.hud_factor(), "%d: under the compass" % wide)
	Settings.hud_scale = was
