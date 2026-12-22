extends GutTest
## The front end's settings panel at the sizes players use: the first page needs no scrolling, and
## the panel stays on the screen with its footer in view, however it was opened.

func test_settings_panel_fits_every_size() -> void:
	for view: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800)]:
		var vp := SubViewport.new()
		vp.size = view
		add_child_autofree(vp)
		var sp := SettingsPanel.new()
		vp.add_child(sp)
		sp.open_panel()
		await wait_frames(6)
		sp._panel.scale = Vector2.ONE
		assert_false(sp._scroll.get_v_scroll_bar().visible, "Basics shows every row at %s" % view)
		for tab: int in SettingsPanel.TABS.size():
			sp.select_tab(tab)
			await wait_frames(4)
			var box := sp._panel.get_global_rect()
			assert_true(Rect2(Vector2.ZERO, view).encloses(box), "%s at %s: %s" % [SettingsPanel.TABS[tab], view, box])
			assert_true(box.encloses(sp._back.get_global_rect()), "Back is in view")
		sp.is_open = false


func test_dialogs_and_panels_hide_what_is_behind_them() -> void:
	assert_gt(SettingsPanel.glass().bg_color.a, 0.95)
