extends GutTest
## [a11y] PR 83 review "Settings before the opening": on a first launch the title's Settings says
## what it holds and opens on Accessibility (text size, subtitles, sound captions, motion), one
## press from the first screen and before the film. Later launches open Settings as before.


func test_settings_can_open_on_the_accessibility_tab() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	var acc: int = SettingsPanel.TABS.find("Accessibility")
	assert_gt(acc, 0)
	sp.open_panel_at(acc)
	await get_tree().process_frame
	assert_eq(sp.get("_tab"), acc)
	assert_true(sp.get("_more"), "the tab row shows, so Basics is one press away")
	var page: Control = (sp.get("_pages") as Array)[acc]
	assert_true(page.visible)
	var words: PackedStringArray = []
	for l: Node in page.find_children("*", "Label", true, false):
		words.append((l as Label).text)
	var all: String = " | ".join(words)
	for want: String in ["Text size", "Subtitles", "Sound captions", "Reduced motion"]:
		assert_true(all.contains(tr(want)) or all.contains(tr(want).to_upper()), "%s on the page" % want)


func test_first_launch_title_sends_settings_to_accessibility() -> void:
	var src: String = FileAccess.get_file_as_string("res://ui/main_menu.gd")
	assert_true(src.contains("_open_settings.bind(SettingsPanel.TABS.find(\"Accessibility\"))"))
	assert_true(src.contains("tr(\"Text size, subtitles, motion\")"))
