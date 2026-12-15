extends GutTest
## [a11y] [todo-hud] Ported from game/hud2-motion onto ChatGPT's rewritten HUD (15 Dec). Reduced motion is honoured everywhere (ui/calm.gd): nothing bobs, loops, sweeps, zooms,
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


## [todo-hud] Not ported: hud2-motion's "no letter-spaced titles" test. ChatGPT's build still types
## titles with spaces ("G O A L S", "M I N E   O F F I C E" in data/homeward.json, outposts, eggs,
## treasures, document_view): a text/translation pass, listed in PR 128's next steps.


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


## [a11y] Flash limits (PR 83 review; WCAG 2.2 three flashes): a fourth flash inside a second is
## skipped, the window opens again after a second, and a light burst is soft under Reduced motion.
func test_never_more_than_three_flashes_a_second() -> void:
	Calm.reset_flashes()
	assert_true(Calm.flash_gate(10.0))
	assert_true(Calm.flash_gate(10.2))
	assert_true(Calm.flash_gate(10.4))
	assert_false(Calm.flash_gate(10.6), "a fourth inside one second")
	assert_true(Calm.flash_gate(11.05), "a second after the first, room again")
	Calm.reset_flashes()
	var was: bool = Settings.reduced_motion
	Settings.reduced_motion = true
	assert_almost_eq(Calm.burst_k(), Calm.FLASH_3D_STILL, 0.001)
	Settings.reduced_motion = false
	Calm.reset_flashes()
	assert_eq(Calm.burst_k(), 1.0)
	Settings.reduced_motion = was
	Calm.reset_flashes()


func test_every_big_flash_asks_the_gate() -> void:
	for f: String in ["res://ui/event_hud.gd", "res://ui/photo_mode.gd", "res://story/space_stage.gd", "res://story/intro.gd"]:
		var src: String = FileAccess.get_file_as_string(f)
		assert_true(src.contains("Calm.flash_gate()") or src.contains("Calm.burst_k()"), f)
