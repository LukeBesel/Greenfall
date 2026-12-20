extends GutTest
## O199: stale key names after a rebind (or a device switch) in the middle of a shown instruction,
## then through a save and a Continue. Real production calls (WorldEvents, EventHUD, Tutorial,
## ChecklistCard, Codex, GameState.to_dict/from_dict); fake world shell only (test_event_save.gd's).
## Sentinels: interact on F7, then rebound to F8 (headless key names are the physical key names).


class Yard extends Node:
	var patch: Patch
	var tutorial: Tutorial
	var field: HexField

	func near_bench() -> bool:
		return true


class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false
	var garden: Garden
	var interactables: Interactables


var _flags: Dictionary
var _stats: Dictionary
var _keys: Array[InputEvent]
var _pad: bool
var _path: String


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_keys = InputMap.action_get_events("interact")
	_pad = Settings.last_input_pad
	_path = Settings.settings_path
	Settings.settings_path = "user://o199_settings.cfg"
	Settings.last_input_pad = false
	GameState.flags = {"has_baler": true, "has_signal_finder": true}
	GameState.stats = {"hexes_cleaned": 10}
	_rebind(KEY_F7)


func after_each() -> void:
	Settings._set_events("interact", _keys)
	Settings.last_input_pad = _pad
	Settings.settings_path = _path
	GameState.flags = _flags
	GameState.stats = _stats


## The Controls screen's path (SettingsPanel.apply_binding minus the panel): bind, save, `changed`.
func _rebind(code: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	Settings.set_binding("interact", k)
	Settings.save_settings()


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(3, 10.0, 5)
	w.field.generate(types, Vector2i(40, 50))
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	add_child_autofree(w)
	return w


func _events(w: FakeWorld) -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	return ev


func _reload(w: FakeWorld, old: WorldEvents) -> WorldEvents:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	old.active = {}
	old.queue_free()
	GameState.from_dict(d)
	return _events(w)


## What the event banner shows this frame (EventHUD._process copies active.hint every frame).
func _banner(ev: WorldEvents) -> String:
	ev.hud._process(0.016)
	return ev.hud._b_hint.text


func _patched(ev: WorldEvents) -> bool:
	return ev.has_method("_refresh_hint")


func test_event_banner_keeps_the_old_key_after_a_rebind_mid_event() -> void:
	var w := _world()
	var ev := _events(w)
	ev._process(0.1)
	assert_true(ev.start("wildlife_visit", true), "a wildlife visit starts (its hud line names {interact})")
	assert_string_contains(_banner(ev), "F7", "the banner names the bound key at start")
	for i: int in 50:
		ev._process(0.1)  # 5 s into the instruction
	_rebind(KEY_F8)  # Pause > Settings > Controls > Interact = F8
	assert_eq(Settings.glyph("interact"), "F8")
	for i: int in 50:
		ev._process(0.1)
	var shown := _banner(ev)
	if _patched(ev):
		assert_string_contains(shown, "F8", "patched: the banner follows the rebind")
		assert_false(shown.contains("F7"))
	else:
		assert_string_contains(shown, "F7", "REPRODUCED: the banner still names the old key: " + shown)
		gut.p("O199 REPRODUCED banner after rebind: '%s' (bound: %s)" % [shown, Settings.glyph("interact")])
	# Save + Continue mid-event: the hint is not in the save; the resumed event names the new key.
	var json := JSON.stringify(GameState.to_dict())
	assert_false(json.contains("F7"), "no old key name in the save")
	var ev2 := _reload(w, ev)
	ev2._process(0.1)
	assert_eq(str(ev2.active.get("id", "")), "wildlife_visit", "the visit resumes")
	assert_string_contains(_banner(ev2), "F8", "after Continue the banner names the new key")
	ev2.cancel()


func test_event_banner_after_a_device_switch_mid_event() -> void:
	var w := _world()
	var ev := _events(w)
	ev._process(0.1)
	assert_true(ev.start("robot_hiccup", true) or ev.start("wildlife_visit", true))
	assert_string_contains(_banner(ev), "F7")
	Settings.last_input_pad = true  # what Settings._input does on a pad press
	Settings.input_device_changed.emit(true)
	var pad := Settings.glyph("interact")
	assert_ne(pad, "F7")
	var shown := _banner(ev)
	if _patched(ev):
		assert_string_contains(shown, pad, "patched: the banner follows the pad")
	else:
		assert_string_contains(shown, "F7", "REPRODUCED: the banner still names the keyboard key on a pad: " + shown)
		gut.p("O199 REPRODUCED banner after device switch: '%s' (pad glyph %s)" % [shown, pad])
	ev.cancel()


## Controls: the paths that already follow a rebind live (no defect expected).
func test_first_checklist_follows_a_rebind_mid_step() -> void:
	var tut: Tutorial = autofree(Tutorial.new())
	var card := ChecklistCard.new()
	card.tutorial = tut
	add_child_autofree(card)
	add_child_autofree(tut)
	EventBus.tutorial_changed.connect(card.set_text)
	var yard: Yard = autofree(Yard.new())
	yard.patch = autofree(Patch.new())
	yard.tutorial = tut
	tut.world = yard
	tut.step = 0  # "repair" at the bench: Fix the workbench {interact}
	var saved_world := GameState.world
	GameState.world = {}
	Camp.set_bench_ok(false)
	tut._announce()
	assert_string_contains(tut.current_text(), "F7")
	_rebind(KEY_F8)
	assert_string_contains(tut.current_text(), "F8")
	assert_eq(card._key.text, "F8", "the card's key chip follows at once")
	EventBus.tutorial_changed.disconnect(card.set_text)
	GameState.world = saved_world


func test_delayed_codex_lesson_is_rebuilt_from_the_saved_key() -> void:
	var item := Codex.entry("junk:glass")
	if item.is_empty():
		pending("no junk:glass codex entry")
		return
	var key_before := Settings.glyph("open_codex")
	GameState.flags["codex_lesson"] = "junk:glass"
	GameState.flags["codex_lesson_pending"] = true
	var json := JSON.stringify(GameState.to_dict())
	assert_false(json.contains("Open it with"), "the save holds the entry key, not the line")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_F9
	var old := InputMap.action_get_events("open_codex")
	Settings.set_binding("open_codex", k)
	assert_string_contains(Codex.lesson_text(Codex.entry("junk:glass")), "F9")
	assert_false(Codex.lesson_text(Codex.entry("junk:glass")).contains("[%s]" % key_before) and key_before != "F9")
	Settings._set_events("open_codex", old)


## Every {action} token the objective / goal / event data carries resolves to the live binding.
func test_data_tokens_resolve_to_the_live_binding() -> void:
	var tokens: Array[String] = ["Press {interact} at the Bot Bay. Robots clean for you.", "Walk to the stuck robot and press {interact}", "Find the visitor and press {interact} for a photo"]
	for t: String in tokens:
		assert_string_contains(Objectives.glyphs(t), "[F7]")
		assert_string_contains(Tutorial.glyphs(t), "F7")
	_rebind(KEY_F8)
	for t: String in tokens:
		assert_string_contains(Objectives.glyphs(t), "[F8]")
		assert_false(Tutorial.glyphs(t).contains("F7"))
