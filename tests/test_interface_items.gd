extends GutTest
## [todo-hud] Lucas's Dec 11 interface items (docs/LUCAS_PLAN.md GF-145, GF-160, GF-161, GF-162,
## GF-166) held in place, so a later screen pass can't quietly bring a Save or Credits button, a
## "Basics" header, a fast-pulsing target or a HUD with no place line back.

func _src(p: String) -> String:
	return FileAccess.get_file_as_string(p)


## GF-160: no Save button in pause (saving is automatic); Quit saves and goes to the title;
## Photo mode, Codex and Keepsakes stay.
func test_pause_has_no_save_button_and_quit_saves() -> void:
	var s: String = _src("res://ui/pause_menu.gd")
	assert_false(s.contains("_button(vb, tr(\"Save\")"), "no Save button")
	for keep: String in ["tr(\"Codex\")", "tr(\"Photo mode  [%s]\")", "tr(\"Keepsakes\")", "tr(\"Quit\")"]:
		assert_true(s.contains("_button(vb, " + keep), keep + " stays")
	var q: int = s.find("func _quit_to_title")
	assert_gt(q, 0)
	assert_true(s.substr(q, 200).contains("SaveManager.save_game()"), "Quit saves first")


## GF-161: no Credits button on the title (the panel stays for --menu=credits).
func test_title_has_no_credits_button() -> void:
	var s: String = _src("res://ui/main_menu.gd")
	assert_false(s.contains("_menu_button(tr(\"Credits\")"))


## GF-162: Settings opens simple (no "Basics" caption), High quality on a first run.
func test_settings_simple_and_high_by_default() -> void:
	var s: String = _src("res://ui/settings_panel.gd")
	var a: int = s.find("func _build_basics")
	var b: int = s.find("\nfunc ", a + 10)
	assert_false(s.substr(a, b - a).contains("_section("), "no header on the simple page")
	assert_true(_src("res://autoload/Settings.gd").contains("var quality: int = Quality.HIGH"))


## GF-145: the target hex's outline breathes slowly (well under 1 Hz) and holds still under
## Reduced motion.
func test_target_outline_pulses_softly() -> void:
	assert_lt(ObjectiveHex.PULSE_HZ, 1.0)
	assert_gt(ObjectiveHex.PULSE_HZ, 0.0)
	assert_true(_src("res://story/objective_hex.gd").contains("steady under reduced motion"))


## GF-166: the HUD keeps a place line (hex % or base name): when nothing else shows one, the base
## card stays up (ui/hud.gd), and tools/clarity_log.gd faults ten seconds without one.
func test_hud_keeps_a_place_line() -> void:
	var h: String = _src("res://ui/hud.gd")
	assert_true(h.contains("where_shown(false) == \"\""), "the base card stays when nothing names the place")
	assert_true(_src("res://tools/clarity_log.gd").contains("WHERE_S"), "the autoplay log checks it")


## GF-086: the character builder has colours, eyes, a head piece, a held item, a companion, a glow
## colour and a laser colour, each with options in data/style_parts.json.
func test_character_builder_has_every_slot_lucas_named() -> void:
	for s: String in ["paint", "trim", "accent", "eyes", "glow", "laser"]:
		assert_has(LumiStyle.COLOR_SLOTS, s)
	for s: String in ["eye_shape", "head", "held", "companion"]:
		assert_has(LumiStyle.PART_SLOTS, s)
		assert_gt(LumiStyle.options(s).size(), 1, "%s has choices" % s)
