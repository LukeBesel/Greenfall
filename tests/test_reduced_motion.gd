extends GutTest
## [a11y] Reduced motion is honoured everywhere (ui/calm.gd): nothing bobs, loops, sweeps, zooms,
## pops, shakes or flashes; fades stay. Two halves: screens driven with Reduced motion on hold
## still, and a static audit that holds every UI scale/position tween, every time-driven sine loop
## in ui/ and every full-screen flash in ui/, story/ and automation/ to a guard (Calm.* or
## Settings.reduced_motion in the same function), with a short allowlist of world motion that is
## content, not interface. Also: no letter-spaced titles typed with spaces ("G O A L S").

## file -> {function: why it may move without a guard}.
const ALLOW: Dictionary = {
	"ui/remote_district.gd": {"_arrive": "a 3D cube shrinking into a remote district's depot (world content)"},
	"ui/telescope_view.gd": {"_on_care": "a pod settling in the telescope's 3D scene (world content)"},
	"ui/compartment_meter.gd": {"_draw": "its shake amount is zeroed where it is set (_on_full: reduced_motion)"},
	# PR 53 (bench redesign) owns this file: its unfold/fold should become a fade under Reduced motion there.
	"ui/holo_frame.gd": {"unfold": "PR 53", "fold": "PR 53"},
}
const TWEEN_MOVE := "tween_property\\(\\s*[^,]+,\\s*\"(scale|position|rotation|offset_\\w+|pivot_offset)"
const TICK_SINE := "sin\\(\\s*(Time\\.get_ticks|_t\\b|_time\\b|_clock\\b|_glow_t\\b|_anim_t\\b|_pulse_t\\b)"
## A full-screen flash: a ColorRect named *flash* / *white* set bright at once.
const FLASH := "(flash|white)\\w*\\.color(\\.a)?\\s*=\\s*(Color\\([^)]*,\\s*(0\\.[2-9]\\d*|1(\\.0)?)\\s*\\)|0\\.[2-9]\\d*|1\\.0)\\b"
## Letters typed apart with spaces ("G O A L S", "M E M O R Y"): untranslatable and read as words.
## Checked in short strings (titles, headers, signs); prose may spell a word out on purpose
## ("the letters W R E N" in the stars).
const SPACED := "\\b[A-Z] [A-Z] [A-Z] [A-Z]\\b"
const STRING := "\"(?:[^\"\\\\]|\\\\.)*\""
const TITLE_MAX: int = 64

var _was_rm: bool
var _was_shake: float


func before_each() -> void:
	_was_rm = Settings.reduced_motion
	_was_shake = Settings.shake_intensity


func after_each() -> void:
	Settings.reduced_motion = _was_rm
	Settings.shake_intensity = _was_shake


# --- The gate ----------------------------------------------------------------------------------

func test_calm_gate_follows_the_setting() -> void:
	Settings.shake_intensity = 0.6
	Settings.reduced_motion = false
	assert_false(Calm.still())
	assert_almost_eq(Calm.t(12.5), 12.5, 0.0001, "a loop's clock runs")
	assert_almost_eq(Calm.shake(), 0.6, 0.0001, "camera shake follows the Camera shake setting")
	assert_almost_eq(Calm.flash(0.85), 0.85, 0.0001)
	Settings.reduced_motion = true
	assert_true(Calm.still())
	assert_eq(Calm.t(12.5), 0.0, "a loop holds its first pose")
	assert_eq(Calm.shake(), 0.0, "no camera shake")
	assert_eq(Calm.flash(0.85), 0.0, "no screen flash")


# --- Screens hold still ------------------------------------------------------------------------

func test_research_card_pop_and_shake_hold_still() -> void:
	Settings.reduced_motion = true
	var card := ResearchNodeCard.new("scoop_beam", UITheme.GOLD)
	add_child_autofree(card)
	await wait_process_frames(1)
	card.position = Vector2(40, 30)
	var tweens0: int = get_tree().get_processed_tweens().size()
	card.pop()
	card.celebrate()
	card.shake()
	assert_eq(card.scale, Vector2.ONE, "no zoom or pop")
	assert_eq(card.position, Vector2(40, 30), "no head-shake")
	assert_eq(get_tree().get_processed_tweens().size(), tweens0, "nothing animates scale or position")
	await wait_process_frames(3)
	assert_eq(card.scale, Vector2.ONE)
	assert_eq(card.position, Vector2(40, 30))
	# With motion on, the same calls do move it (so the test above means something).
	Settings.reduced_motion = false
	card.pop()
	assert_ne(card.scale, Vector2.ONE, "the pop starts small with Reduced motion off")


func test_loading_screen_lumi_waits_in_place() -> void:
	var ls: Node = get_tree().root.get_node_or_null("Loader")
	assert_not_null(ls, "the Loader autoload")
	if ls == null:
		return
	var a0: float = float(ls.get("_orbit_a"))
	Settings.reduced_motion = true
	for i: int in 5:
		ls.call("_update_lumi", 0.2)
	assert_almost_eq(float(ls.get("_orbit_a")), LoadingScreen.STILL_ORBIT_A, 0.0001, "parked, not orbiting")
	assert_eq(float(ls.get("_blink")), 0.0, "eyes open, no blink")
	Settings.reduced_motion = false
	ls.call("_update_lumi", 0.2)
	assert_ne(float(ls.get("_orbit_a")), LoadingScreen.STILL_ORBIT_A, "orbits with motion on")
	ls.set("_orbit_a", a0)


func test_title_camera_holds_its_opening_frame() -> void:
	var tc := TitleCinematic.new()
	Settings.reduced_motion = true
	var still: Array = tc._drift(Calm.t(41.0))
	var first: Array = tc._drift(0.0)
	assert_eq(still[0], first[0], "camera position does not drift")
	assert_eq(still[1], first[1], "camera aim does not drift")
	Settings.reduced_motion = false
	assert_ne(tc._drift(Calm.t(41.0))[0], first[0], "it drifts with motion on")
	tc.free()


func test_hotbar_level_up_neither_slides_nor_flashes() -> void:
	var hb := Hotbar.new()
	add_child_autofree(hb)
	await wait_process_frames(1)
	Settings.reduced_motion = true
	hb.set_hopper(1.0, 1.0)
	hb.set_hopper(1.2, 1.0)  # a full chest takes more: the bar would brighten
	assert_eq(float(hb.get("_hopper_flash")), 0.0, "no brighten under Reduced motion")
	Settings.reduced_motion = false
	hb.set_hopper(1.3, 1.0)
	assert_gt(float(hb.get("_hopper_flash")), 0.0, "it brightens with motion on")


func test_space_stage_shake_is_gated() -> void:
	# SpaceStage.shake_offset is pure; the stage scales it by Calm.shake() (asserted statically
	# below with the other camera paths), so a still player gets a zero offset.
	Settings.reduced_motion = true
	assert_eq(SpaceStage.shake_offset(1.3, 0.8) * Calm.shake(), Vector3.ZERO)


# --- Static audit ------------------------------------------------------------------------------

func test_ui_motion_and_screen_flashes_have_a_reduced_motion_guard() -> void:
	var tween_re := RegEx.create_from_string(TWEEN_MOVE)
	var sine_re := RegEx.create_from_string(TICK_SINE)
	var flash_re := RegEx.create_from_string(FLASH)
	var bad: Array[String] = []
	for dir: String in ["ui", "story", "automation"]:
		for path: String in _gd_files("res://" + dir):
			var rel: String = path.trim_prefix("res://")
			var allow: Dictionary = ALLOW.get(rel, {})
			for fn: Array in _functions(path):
				var name: String = fn[0]
				var body: String = "\n".join(fn[2])
				if body.contains("Calm.") or body.contains("reduced_motion") or allow.has(name):
					continue
				for j: int in (fn[2] as Array).size():
					var line: String = fn[2][j]
					var why: String = ""
					if dir == "ui" and tween_re.search(line):
						why = "scale/position tween"
					elif dir == "ui" and sine_re.search(line):
						why = "looping sine"
					elif flash_re.search(line):
						why = "screen flash"
					if why != "":
						bad.append("%s:%d %s() %s: %s" % [rel, int(fn[1]) + j + 1, name, why, line.strip_edges().left(90)])
	assert_eq(bad, [] as Array[String], "motion with no Reduced motion guard (use Calm.still() / Calm.t() / Calm.flash(); ui/calm.gd):\n" + "\n".join(bad))


func test_camera_shake_paths_honour_the_settings() -> void:
	# Every place that shakes a camera itself (not through EventBus.shake_requested, which the
	# globe camera gates) scales it by Calm.shake() or checks Reduced motion.
	var want: Dictionary = {
		"res://story/space_stage.gd": "Calm.shake()",
		"res://story/intro.gd": "Calm.shake()",
		"res://automation/rocket.gd": "Settings.reduced_motion",
		"res://planet/sphere/sphere_cam.gd": "reduced_motion",
	}
	for p: String in want:
		var src: String = FileAccess.get_file_as_string(p)
		assert_true(src.contains(str(want[p])), "%s gates its camera shake (%s)" % [p, want[p]])


func test_intro_crash_flash_is_soft_under_reduced_motion() -> void:
	var src: String = FileAccess.get_file_as_string("res://story/intro.gd")
	assert_true(src.contains("fc *= STILL_FADE_K"), "the re-entry white-out dims to a dusk")
	assert_lt(Intro.STILL_FADE_K, 0.5, "the white-out is no longer bright")
	var fx: String = _function_body("res://story/intro.gd", "_impact_fx")
	assert_true(fx.contains("if not still:"), "the impact ball does not swell under Reduced motion")
	var bl: String = _function_body("res://story/space_stage.gd", "blast")
	assert_true(bl.contains("Calm.still()") and bl.contains("if not still:"), "the film's blasts glow and fade in place (no swelling fireball or racing ring)")
	assert_true(_function_body("res://story/intro.gd", "_run_omen").contains("Calm.still()"), "the omen's light sweep is soft under Reduced motion")


func test_no_letter_spaced_titles() -> void:
	var re := RegEx.create_from_string(SPACED)
	var str_re := RegEx.create_from_string(STRING)
	var bad: Array[String] = []
	var files: PackedStringArray = []
	for dir: String in ["ui", "story", "automation", "systems", "planet", "robots", "player"]:
		files.append_array(_gd_files("res://" + dir))
	for f: String in DirAccess.get_files_at("res://data"):
		if f.ends_with(".json"):
			files.append("res://data/" + f)
	for path: String in files:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var code: String = lines[i]
			if path.ends_with(".gd"):  # comments may quote the old spelling
				code = "" if code.strip_edges().begins_with("#") else code.split("  # ")[0]
			for m: RegExMatch in str_re.search_all(code):
				var lit: String = m.get_string()
				if lit.length() <= TITLE_MAX and re.search(lit):
					bad.append("%s:%d  %s" % [path, i + 1, lit])
	assert_eq(bad, [] as Array[String], "write the words and set them in the caps title style (DrawnText.caps / caps_font), through tr():\n" + "\n".join(bad))


func test_caps_title_style() -> void:
	assert_eq(DrawnText.caps("Außenposten 3"), "AUSSENPOSTEN 3", "German capitals write ß as SS")
	assert_eq(DrawnText.caps("メモリーの破片"), "メモリーの破片", "scripts without case are left alone")
	var f: FontVariation = DrawnText.caps_font(HudReadable.font())
	assert_eq(f.spacing_glyph, HudReadable.font().spacing_glyph + DrawnText.CAPS_SPACING, "real letter spacing")
	assert_almost_eq(f.variation_embolden, HudReadable.font().variation_embolden, 0.0001, "keeps the base weight")
	var dv := DocumentView.new()
	add_child_autofree(dv)
	await wait_process_frames(1)
	dv.show_doc({"kind": "memo", "header": "Mine office  ·  Internal", "title": "t", "body": "b"})
	var kind: Label = dv.get("_kind")
	assert_eq(kind.text, "MINE OFFICE  ·  INTERNAL")
	assert_eq(kind.get_theme_font("font"), DrawnText.caps_font(), "set in the caps title style")
	dv.close_doc()


# --- Helpers -----------------------------------------------------------------------------------

func _gd_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub: String in d.get_directories():
		out.append_array(_gd_files(dir.path_join(sub)))
	return out


## [[name, first line index, [lines...]], ...] for every func (inner classes too).
func _functions(path: String) -> Array:
	var re := RegEx.create_from_string("^\\s*(static\\s+)?func\\s+(\\w+)")
	var out: Array = []
	var cur: Array = []
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
	for i: int in lines.size():
		var m: RegExMatch = re.search(lines[i])
		if m:
			cur = [m.get_string(2), i, []]
			out.append(cur)
		if not cur.is_empty():
			(cur[2] as Array).append(lines[i])
	return out


func _function_body(path: String, fn_name: String) -> String:
	for fn: Array in _functions(path):
		if fn[0] == fn_name:
			return "\n".join(fn[2])
	return ""
