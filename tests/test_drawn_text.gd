extends GutTest
## [a11y] Text drawn in code (draw_string) follows Text size and the font floor like every Label
## (ui/drawn_text.gd), and grows the room it needs so it stays inside its box.

var _f0: float


func before_each() -> void:
	_f0 = ReadableUI.scale


func after_each() -> void:
	ReadableUI.set_scale(_f0, get_tree())


func test_px_floor_and_text_size() -> void:
	ReadableUI.set_scale(1.0, get_tree())
	assert_eq(DrawnText.px(12), 12)
	assert_eq(DrawnText.px(9), Settings.MIN_FONT_PX, "the floor reaches drawn text too")
	ReadableUI.set_scale(1.3, get_tree())
	assert_eq(DrawnText.px(12), 16)
	assert_eq(DrawnText.px(16), 21)


func test_fit_px_steps_down_but_never_below_the_asked_size() -> void:
	ReadableUI.set_scale(1.3, get_tree())
	var f: Font = UITheme.font()
	assert_eq(DrawnText.fit_px(f, "12/40", 14, 400.0), DrawnText.px(14), "room enough: full Text size")
	var p: int = DrawnText.fit_px(f, "AUTOMATION AND LOGISTICS", 17, 120.0)
	assert_eq(p, 17, "no room: back to the size the screen asked for, not smaller")
	var w: float = f.get_string_size("AUTOMATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var q: int = DrawnText.fit_px(f, "AUTOMATION", 17, w)
	assert_true(q <= 20 and q >= 17, "fits the width given")


func test_hud_drawn_text_grows_with_text_size() -> void:
	var hb := Hotbar.new()
	add_child_autofree(hb)
	var wp := WorldPrompt.make(16)
	add_child_autofree(wp)
	await wait_process_frames(1)
	ReadableUI.set_scale(1.0, get_tree())
	var w1: float = hb._tw("LEVEL", HudReadable.PX_CAPTION)
	assert_eq(hb._grow(), 0.0, "no extra room at 1.0: the layout is as before")
	assert_eq(GoalsPanel._line_h(), GoalsPanel.LINE_H)
	assert_eq(wp.px, 16)
	ReadableUI.set_scale(1.3, get_tree())
	assert_gt(hb._tw("LEVEL", HudReadable.PX_CAPTION), w1 * 1.2, "the hotbar's captions grow")
	assert_gt(hb._grow(), 0.0, "the level bar steps up to keep the tool name clear of it")
	assert_gt(GoalsPanel._line_h(), GoalsPanel.LINE_H, "a goal's line grows with its numbers")
	assert_eq(wp.px, 21, "the interact prompt's words grow like a Label")
	var g := PromptGlyph.new("interact", 13)
	add_child_autofree(g)
	await wait_process_frames(1)
	assert_eq(g._px(), 17, "a key badge grows with the text it sits in")
	ReadableUI.set_scale(1.0, get_tree())
	g.refresh()
	assert_eq(g._px(), 13)
