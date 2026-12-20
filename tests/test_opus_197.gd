extends GutTest
## O197 (docs/opus/O197.md): resume after every compulsory tutorial action with a changed input
## device. Production calls only: Settings._input (InputDevice), Settings.binding / glyph,
## Tutorial (+ glyphs), Objectives.texts / glyphs, PlanetSteps.objectives, GameState.to_dict /
## from_dict, SaveManager.write_dict / read_dict / migrate, FirstSeed. Fixture evidence; the real
## Continue path is tools/opus/o197 (probe).

const PLANETS: Array[String] = ["verdance", "tidewell", "rime", "ochre", "anvil"]
const SAVE := "user://o197_roundtrip.save"
## What each checklist step needs besides the keys its text names (walk, the bench, its menu).
const IMPLIED: Dictionary = {
	"repair": ["move_forward", "move_back", "move_left", "move_right", "interact"],
	"scoop": ["move_forward", "move_back", "move_left", "move_right", "scoop"],
	"dump": ["move_forward", "move_back", "move_left", "move_right"],
	"upgrade": ["move_forward", "move_back", "move_left", "move_right", "interact", "ui_accept", "ui_cancel",
		"ui_up", "ui_down", "ui_left", "ui_right"],
}

var _saved: Dictionary = {}
var _state: Dictionary = {}
var _texts: Array[String] = []


func before_each() -> void:
	for k: String in ["glyph_style", "last_input_pad", "last_pad_device", "hold_to_scoop"]:
		_saved[k] = Settings.get(k)
	Settings.glyph_style = PadGlyphs.Style.XBOX
	Settings.last_input_pad = false
	Settings.hold_to_scoop = true
	_state = GameState.to_dict()
	_texts.clear()
	if not EventBus.tutorial_changed.is_connected(_on_text):
		EventBus.tutorial_changed.connect(_on_text)


func after_each() -> void:
	if EventBus.tutorial_changed.is_connected(_on_text):
		EventBus.tutorial_changed.disconnect(_on_text)
	GameState.from_dict(_state)
	for k: String in _saved:
		Settings.set(k, _saved[k])
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)


func _on_text(t: String) -> void:
	_texts.append(t)


## A real input through the autoload's own handler (InputDevice hysteresis and all).
func _use(pad: bool) -> void:
	if pad:
		var j := InputEventJoypadButton.new()
		j.button_index = JOY_BUTTON_GUIDE
		j.pressed = true
		Settings._input(j)
	else:
		var k := InputEventKey.new()
		k.physical_keycode = KEY_F13
		k.pressed = true
		Settings._input(k)


static func _actions(raw: String) -> Array[String]:
	var out: Array[String] = []
	var i := raw.find("{")
	while i >= 0:
		var j := raw.find("}", i)
		if j < 0:
			break
		var a := raw.substr(i + 1, j - i - 1)
		if InputMap.has_action(a) and not (a in out):
			out.append(a)
		i = raw.find("{", j)
	return out


func _chain(p: String) -> Array:
	return PlanetSteps.objectives((Economy.read_json(Objectives.PATH) as Dictionary).get("objectives", []), p)


func _raw(d: Dictionary) -> String:
	var parts: Array[String] = [str(d.get("text", "")), str(d.get("short", "")), Objectives.step_why(d), str(d.get("hint", ""))]
	for l: Variant in d.get("lines", []):
		parts.append(str(l))
	return " ".join(parts)


## Native binding on the device, and the glyph the prompts draw for it, for one action.
func _native(a: String, pad: bool) -> Array:
	Settings.last_input_pad = pad
	var ev := Settings.binding(a, pad)
	var ok := ev != null and Settings.is_pad_event(ev) == pad
	return [ok, Settings.bale_prompt() if a == "cube" else Settings.glyph(a)]


## 1. Every key the compulsory steps name or need is bound on keyboard/mouse AND on a pad, and
## the glyph text follows the device (no "—", no other-device fallback).
func test_every_compulsory_action_has_a_native_binding_on_both_devices() -> void:
	var need := {}  # action -> [where...]
	for s: Dictionary in Tutorial.STEPS:
		for a: String in _actions(str(s.text)) + Array(IMPLIED.get(str(s.id), []), TYPE_STRING, "", null):
			need[a] = need.get(a, []) + ["checklist/" + str(s.id)]
	need["move_forward"] = need.get("move_forward", []) + ["checklist/repair approach"]
	var steps := 0
	for p: String in PLANETS:
		for d: Variant in _chain(p):
			if not (d is Dictionary):
				continue
			steps += 1
			for a: String in _actions(_raw(d)):
				need[a] = need.get(a, []) + ["%s/%s" % [p, str((d as Dictionary).get("id", ""))]]
	var missing: Array[String] = []
	var checks := 0
	for a: String in need:
		for pad: bool in [false, true]:
			checks += 1
			var r := _native(a, pad)
			if not r[0] or str(r[1]) in ["", "—", "?"]:
				missing.append("%s on %s (glyph '%s') needed by %s" % [a, "pad" if pad else "keys", r[1], str(need[a]).left(80)])
	gut.p("[o197] compulsory actions %d over %d card steps on 5 worlds + 4 checklist steps: %s" % [need.size(), steps, str(need.keys())])
	gut.p("[o197] device x action checks %d, missing %d: %s" % [checks, missing.size(), str(missing)])
	assert_gt(steps, 80)
	assert_eq(missing, [] as Array[String], "every compulsory action is performable and named on both devices")


## 2. Every card text that names a key shows the device in use after a switch, on all five worlds.
func test_card_texts_follow_a_device_switch_on_every_step() -> void:
	var wrong: Array[String] = []
	var named := 0
	for p: String in PLANETS:
		for d: Variant in _chain(p):
			if not (d is Dictionary):
				continue
			var acts := _actions(_raw(d))
			if acts.is_empty():
				continue
			named += 1
			for pad: bool in [true, false]:
				_use(pad)
				assert_eq(Settings.last_input_pad, pad)
				var shown := " ".join(Objectives.texts(d)) + " " + Objectives.task_title(d, false)
				for a: String in acts:
					var g := Settings.bale_prompt() if a == "cube" else Settings.glyph(a)
					if not shown.contains(g) and _raw(d).contains("{%s}" % a) and (str(d.get("text", "")) + Objectives.step_why(d) + str(d.get("hint", ""))).contains("{%s}" % a):
						wrong.append("%s/%s %s: '%s' lacks %s" % [p, str(d.get("id")), "pad" if pad else "keys", shown.left(80), g])
					if shown.contains("{%s}" % a):
						wrong.append("%s/%s raw token {%s} left" % [p, str(d.get("id")), a])
	gut.p("[o197] card steps naming a key: %d, wrong %d %s" % [named, wrong.size(), str(wrong)])
	assert_gt(named, 0)
	assert_eq(wrong, [] as Array[String])


## 3. Device detection: pad and key presses switch; touch and emulated mouse never do.
func test_real_inputs_switch_the_device_and_touch_does_not() -> void:
	var got: Array = []
	var cb := func(p: bool) -> void: got.append(p)
	Settings.input_device_changed.connect(cb)
	_use(true)
	assert_true(Settings.last_input_pad)
	var t := InputEventScreenTouch.new()
	t.pressed = true
	Settings._input(t)
	assert_true(Settings.last_input_pad, "a touch never switches the prompts (InputDevice.classify)")
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.device = InputEvent.DEVICE_ID_EMULATION
	Settings._input(m)
	assert_true(Settings.last_input_pad, "nor a mouse click emulated from touch")
	_use(false)
	assert_false(Settings.last_input_pad)
	Settings.input_device_changed.disconnect(cb)
	assert_eq(got, [true, false])


## 4. Save after each checklist step (and mid-count), switch device, Continue (the save file round
## trip and a new Tutorial node, as slice.tscn builds it): the same step and count, keys of the
## new device on the card, no step repeated or skipped. Both switch directions.
func test_checklist_resumes_each_step_with_the_other_device() -> void:
	var rows: Array[String] = []
	var bad: Array[String] = []
	var cases: Array = []
	for s: int in Tutorial.STEPS.size() + 1:
		cases.append([s, 0])
	cases.append([1, 3])  # mid "scoop" (3 / 8)
	for c: Array in cases:
		for from_pad: bool in [false, true]:
			_use(from_pad)
			GameState.flags["tutorial_step"] = c[0]
			GameState.flags["tutorial_count"] = c[1]
			GameState.stats["junk_scooped"] = c[1]
			assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()))
			_use(not from_pad)  # the other device, before Continue
			GameState.new_game()
			GameState.from_dict(SaveManager.migrate(SaveManager.read_dict(SAVE)))
			var t := Tutorial.new()
			add_child(t)  # world == null: the state-driven advances in _process stay off
			var sid := t.step_id()
			var want_id := "" if c[0] >= Tutorial.STEPS.size() else str(Tutorial.STEPS[c[0]].id)
			var txt := t.current_text()
			var row := "step %d count %d %s->%s: resumed %s (%d) count %d text '%s'" % [c[0], c[1], "pad" if from_pad else "keys",
				"keys" if from_pad else "pad", sid, t.step, t._count, ChecklistCard._strip_bb(txt)]
			rows.append(row)
			if t.step != c[0] or sid != want_id or t._count != c[1]:
				bad.append("MOVED " + row)
			if not t.done():
				for a: String in _actions(str(Tutorial.STEPS[t.step].text)):
					var g := Settings.glyph(a)
					var native := Settings.binding(a, Settings.last_input_pad)
					if not txt.contains("[color=#ffb347]%s[/color]" % g) or native == null or Settings.is_pad_event(native) != Settings.last_input_pad:
						bad.append("KEY " + row)
				# A further switch while on this step re-keys the card at once (Tutorial's own listener).
				_texts.clear()
				_use(from_pad)
				var again: String = str(_texts.back()) if not _texts.is_empty() else ""
				for a: String in _actions(str(Tutorial.STEPS[t.step].text)):
					if not str(again).contains(Settings.glyph(a)):
						bad.append("LIVE " + row + " -> '%s'" % again)
			remove_child(t)
			t.free()
	for r: String in rows:
		gut.p("[o197] " + r)
	gut.p("[o197] checklist resumes %d, bad %d %s" % [rows.size(), bad.size(), str(bad)])
	assert_eq(rows.size(), 12)
	assert_eq(bad, [] as Array[String])


## 5. The story card index survives the same round trip with a device change (no repeat or skip).
func test_card_step_index_survives_a_device_switch_round_trip() -> void:
	var chain := _chain("verdance")
	var bad: Array[String] = []
	for i: int in chain.size():
		_use(i % 2 == 0)
		GameState.flags["objective_step"] = i
		GameState.flags["objectives_v2"] = true
		assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()))
		_use(i % 2 != 0)
		GameState.new_game()
		GameState.from_dict(SaveManager.migrate(SaveManager.read_dict(SAVE)))
		if int(GameState.flags.get("objective_step", -1)) != i:
			bad.append("%d -> %s" % [i, str(GameState.flags.get("objective_step"))])
	gut.p("[o197] verdance card indices round-tripped: %d, moved %d" % [chain.size(), bad.size()])
	assert_eq(bad, [] as Array[String])


## 6. FINDING F1: the first-seed card (plant, then water) is built once with the keys of the
## device in use and never re-keyed: after a switch it keeps naming the old device's keys until a
## reload. (The checklist re-announces on Settings.input_device_changed; FirstSeed does not.)
func test_first_seed_card_rekeys_after_a_device_switch() -> void:
	var fs := FirstSeed.new()
	add_child_autofree(fs)
	_use(false)
	fs._show_card(fs.plant_card_text())
	var key_plant := Settings.glyph("tool_plant")
	var key_scoop := Settings.glyph("scoop")
	assert_string_contains(str(_texts.back()), "[color=#ffb347]%s[/color]" % key_plant)
	_texts.clear()
	_use(true)
	var pad_plant := Settings.glyph("tool_plant")
	assert_ne(pad_plant, key_plant)
	var shown := str(_texts.back()) if not _texts.is_empty() else str(fs._card)
	gut.p("[o197] first-seed card after keys->pad: '%s' (pad wants %s / %s)" % [ChecklistCard._strip_bb(shown), pad_plant, Settings.glyph("scoop")])
	assert_string_contains(shown, "[color=#ffb347]%s[/color]" % pad_plant, "F1: the plant card names the pad's seed button")
	assert_false(shown.contains("[color=#ffb347]%s[/color]" % key_scoop), "F1: and no longer the mouse button")
