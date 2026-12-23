extends RefCounted
## Dev: a player who presses everything at random (--full-run-random=SECONDS on a --full-run). Real keys,
## real clicks on whatever button is on screen, no plan. Each spell of it ends with every key released
## and Esc until the menus are gone; then the normal player of tools/full_run.gd has to be able to go on.
## Left alone: Quit, Settings, the opening film and Skip tutorial. They leave the game or change what the
## walk itself reads (keys, language), and are checked on their own in tests and walk_pad_title.

const TAG := "[random]"
const KEYS: Array[Key] = [KEY_A, KEY_B, KEY_C, KEY_D, KEY_E, KEY_F, KEY_G, KEY_H, KEY_I, KEY_J, KEY_K, KEY_L, KEY_M,
	KEY_N, KEY_O, KEY_P, KEY_Q, KEY_R, KEY_S, KEY_T, KEY_U, KEY_V, KEY_W, KEY_X, KEY_Y, KEY_Z, KEY_0, KEY_1, KEY_2,
	KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_SPACE,
	KEY_ENTER, KEY_ESCAPE, KEY_COMMA, KEY_PERIOD, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH]
const LEAVE: Array[String] = ["Quit", "Quit without saving", "Settings", "Watch the opening again", "Skip tutorial"]
const MOVES: Array[String] = ["move_forward", "move_back", "move_left", "move_right"]

static var _rng := RandomNumberGenerator.new()
static var _spell: int = 0
static var settings_too: bool = false  ## tools/random_soak.gd: the Settings pages, less keys, language and reset
static var speed: float = 1.0


static func run(seconds: float, label: String, settle: bool = true) -> void:
	_spell += 1
	_rng.seed = int(DevHooks.get_f("full-run-random-seed", 1.0)) * 1000 + _spell
	var cubes: float = GameState.get_currency("cubes").to_float()
	var parts: float = GameState.get_currency("parts").to_float()
	var from: Vector3 = WalkOpening._p.global_position
	var did: Dictionary = {}
	var clicked: Dictionary = {}
	# At real speed: a menu or a press lasts as long as it does for a person.
	var fast: float = WalkOpening._ts
	Engine.time_scale = speed
	WalkOpening._ts = speed
	var t0: float = WalkOpening._gt()
	var far: float = 0.0
	while WalkOpening._gt() - t0 < seconds:
		far = maxf(far, from.distance_to(WalkOpening._p.global_position) if is_instance_valid(WalkOpening._p) else 0.0)
		if not is_instance_valid(WalkOpening._w) or not WalkOpening._w.is_inside_tree():
			WalkOpening._check(false, "random keys left the game after %.0f s (%s)" % [WalkOpening._gt() - t0, label])
			return
		var roll: float = _rng.randf()
		var what: String = "walk"
		if roll < 0.4:
			await _wander()
		elif roll < 0.65:
			what = "key"
			await _key(KEYS[_rng.randi() % KEYS.size()])
		elif roll < 0.72:
			what = "use"
			for i: int in _rng.randi_range(1, 5):
				await _key(KEY_E)
		else:
			what = "click"
			var b: BaseButton = _any_button()
			if b != null:
				var n: String = _name(b)
				clicked[n] = int(clicked.get(n, 0)) + 1
				await _press(b)
			else:
				await _click_at(Vector2(_rng.randf(), _rng.randf()) * WalkOpening._tree.root.get_visible_rect().size)
		did[what] = int(did.get(what, 0)) + 1
	if settle:
		await _settle(label)
	Engine.time_scale = fast
	WalkOpening._ts = fast
	if not WalkOpening._fails.is_empty():
		return
	var p: Vector3 = WalkOpening._p.global_position
	print("%s %s: %.0f s, %s | %.0f m away (%.0f at most), cubes %.0f -> %.0f, Parts %.0f -> %.0f | clicked %s" % [TAG, label, seconds, str(did), from.distance_to(p), far,
		cubes, GameState.get_currency("cubes").to_float(), parts, GameState.get_currency("parts").to_float(), str(clicked)])
	WalkOpening._check(GameState.get_currency("cubes").to_float() >= 0.0 and GameState.get_currency("parts").to_float() >= 0.0, "random keys leave no debt (%s)" % label)
	WalkOpening._check(p.is_finite() and p.length() > 1000.0, "random keys leave Lumi on the ground (%s)" % label)


static func _wander() -> void:
	WalkOpening._release_all()
	WalkOpening._hold_action(MOVES[_rng.randi() % 4], true)
	if _rng.randf() < 0.4:
		WalkOpening._hold_action(MOVES[_rng.randi() % 4], true)
	if _rng.randf() < 0.5:
		WalkOpening._hold_action("scoop", true)
	for i: int in _rng.randi_range(1, 5):
		if _rng.randf() < 0.25:
			await WalkOpening._tap("jump")
		await WalkOpening._secs(_rng.randf_range(0.2, 1.0))
	if _rng.randf() < 0.8:  # sometimes a finger stays on the key while a menu opens
		WalkOpening._release_all()


static func _key(code: Key) -> void:
	if code in [KEY_ENTER, KEY_SPACE, KEY_E]:
		var f: Control = WalkOpening._tree.root.gui_get_focus_owner()
		if f is BaseButton and _left_alone(f as BaseButton):
			return
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		for i: int in _rng.randi_range(1, 8):
			await WalkOpening._tree.process_frame


static func _name(b: BaseButton) -> String:
	var t: String = (b as Button).text if b is Button else ""
	return (t if t != "" else str(b.name)).replace("\n", " ").left(40)


static func _left_alone(b: BaseButton) -> bool:
	var t: String = (b as Button).text if b is Button else ""
	for s: String in LEAVE:
		if t == TranslationServer.translate(s) and not (settings_too and s == "Settings"):
			return true
	if not settings_too:
		return false
	var n: Node = b
	while n != null and not n is SettingsPanel:
		n = n.get_parent()
	if n == null:
		return false
	return b == n.get("_reset") or b is OptionButton or (n.get("_pages") as Array)[SettingsPanel.TABS.find("Controls")].is_ancestor_of(b)


static func _any_button() -> BaseButton:
	var out: Array[BaseButton] = []
	for n: Node in WalkOpening._tree.root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and not b.disabled and not _left_alone(b):
			out.append(b)
	return null if out.is_empty() else out[_rng.randi() % out.size()]


static func _press(b: BaseButton) -> void:
	await _click_at(b.get_global_transform_with_canvas() * (b.size * 0.5), b)


## A click wherever the pointer is, on `only` or on whatever else is there (never on what is left alone).
static func _click_at(at: Vector2, only: BaseButton = null) -> void:
	var vp: Viewport = only.get_viewport() if only else WalkOpening._tree.root
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	vp.push_input(mm, true)
	for i: int in 2:
		await WalkOpening._tree.process_frame
	var over: Control = vp.gui_get_hovered_control()
	if over is BaseButton and _left_alone(over as BaseButton):
		return
	var right: bool = only == null and _rng.randf() < 0.3
	for down: bool in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		mb.position = at
		mb.global_position = at
		mb.pressed = down
		mb.button_mask = (MOUSE_BUTTON_MASK_RIGHT if right else MOUSE_BUTTON_MASK_LEFT) if down else 0
		Input.parse_input_event(mb)
		Input.flush_buffered_events()
		if is_instance_valid(vp):
			vp.push_input(mb.duplicate(), true)
		for i: int in 3:
			await WalkOpening._tree.process_frame


## Hands off, then Esc until Lumi walks again. A film or a flight gets its time.
static func _settle(label: String) -> void:
	WalkOpening._release_all()
	for a: StringName in InputMap.get_actions():
		if not str(a).begins_with("ui_") and Input.is_action_pressed(a):
			Input.action_release(a)
	var free := func() -> bool:
		return WalkOpening._input_on() and not bool(WalkOpening._w.call("any_modal_open")) and not WalkOpening._so.sites.hop.flying \
			and not WalkOpening._so.sites.picker.is_open and not StoryScene.busy(WalkOpening._w) and not WalkOpening._tree.paused
	var escs: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000:
		if free.call():
			await WalkOpening._tree.create_timer(1.0, true, false, true).timeout
			if free.call():
				break
			continue
		var wait_only: bool = WalkOpening._so.sites.hop.flying or StoryScene.busy(WalkOpening._w)
		if not wait_only:
			escs += 1
			await _key(KEY_ESCAPE)
		await WalkOpening._tree.create_timer(0.7, true, false, true).timeout
	WalkOpening._check(free.call(), "after random keys %d x Esc gives the controls back in %.1f real s (%s)" % [escs, (Time.get_ticks_msec() - t0) / 1000.0, label])
