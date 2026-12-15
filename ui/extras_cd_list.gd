class_name ExtrasCdList
extends RefCounted
## [tunes] The Keepsakes "CD Player" tab (ui/extras_panel.gd): your CDs with the artist, locked
## ones with a lock and where they are found, a Shuffle row on top, and what is playing now.

## [machines] The radio's walnut (MachineKit.PAINT "radio"); was a cyan.
const CD_COLOR := Color("#c78f55")


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


static func _col(body: Control, width: float, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 12, MachineKit.SEAM))
	pc.custom_minimum_size = Vector2(width, 0)
	if width <= 0.0:
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	style_scroll(sc)
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	sc.add_child(vb)
	if title != "":
		vb.add_child(MachineKit.eyebrow(title))
	return vb


## [treasures] Where a missing CD is: hidden at a base (story/treasures.gd), else its planet's rubble.
static func access_hint() -> String:
	return _t("Use the CD player at base or fit Juno’s Music upgrade.")


static func _where(id: String) -> String:
	var hint := Tunes.secret_hint(id)
	if not hint.is_empty():
		return hint
	var pid: String = Tunes.where_found(id)  # [one planet] the first CD lies where the opening puts it
	var site: int = Treasures.cd_site(pid, id)
	if site >= 0:
		return _t("Hidden under the trash in %s") % TreasureShelf.base_label(pid, site, "cd:" + id)
	return _t("Found on %s") % Tunes.planet_name(pid)


static func _wrap(text: String, size: int, col: Color) -> Label:
	var l: Label = MachineKit.text(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## [machines] A thin steel scrollbar (the default one had a grey track and a round knob).
static func style_scroll(sc: ScrollContainer) -> void:
	var vs: VScrollBar = sc.get_v_scroll_bar()
	var track := MachineKit.fill(Color(MachineKit.CREAM, 0.05), 2, 0)
	track.content_margin_left = 4.0
	track.content_margin_right = 4.0
	vs.add_theme_stylebox_override("scroll", track)
	vs.add_theme_stylebox_override("scroll_focus", track)
	vs.add_theme_stylebox_override("grabber", MachineKit.fill(Color(MachineKit.CREAM, 0.22), 2, 0))
	vs.add_theme_stylebox_override("grabber_highlight", MachineKit.fill(Color(MachineKit.CREAM, 0.36), 2, 0))
	vs.add_theme_stylebox_override("grabber_pressed", MachineKit.fill(Color(MachineKit.CREAM, 0.5), 2, 0))
	for k: String in ["increment", "decrement", "increment_highlight", "decrement_highlight", "increment_pressed", "decrement_pressed"]:
		vs.add_theme_icon_override(k, ImageTexture.new())


## [machines] A list row: plain, a shade lighter on hover; `on` (playing, chosen) is the cream
## label with dark ink. `dim` greys the text (locked).
static func style_row(b: Button, on: bool, dim: bool = false) -> void:
	var st: Array[StyleBoxFlat] = MachineKit.row_styles()
	b.add_theme_stylebox_override("normal", st[2] if on else st[0])
	b.add_theme_stylebox_override("hover", st[2] if on else st[1])
	b.add_theme_stylebox_override("pressed", st[2])
	b.add_theme_stylebox_override("disabled", st[0])
	b.add_theme_stylebox_override("focus", MachineKit.fill(Color(0, 0, 0, 0), 3, 8, Color(MachineKit.CREAM, 0.7)))
	b.add_theme_font_override("font", MachineKit.head_font() if on else MachineKit.body_font())
	var fc: Color = MachineKit.INK if on else (MachineKit.FAINT if dim else MachineKit.CREAM)
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, fc)
	b.add_theme_color_override("font_disabled_color", MachineKit.FAINT)


static func _row(parent: Control, text: String, icon: String, icon_col: Color, cb: Callable, h: float = 52.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 15)
	style_row(b, false)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		cb.call())
	parent.add_child(b)
	if icon != "":
		var iv := ResearchIcons.IconView.new(icon, 22, icon_col, false)
		iv.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		iv.position.x -= 18
		b.add_child(iv)
	return b


## `on_btn` gets every row (the panel focuses the first); `rebuild` redraws the tab.
static func build(_panel: Node, body: Control, on_btn: Callable, rebuild: Callable) -> void:
	var avail: Array[String] = Tunes.listed()  # [one planet] without the CDs of closed planets
	var mode: String = Radio.playing()
	var now: String = Tunes.now_playing()
	var left: VBoxContainer = _col(body, 440, _t("CDS  ·  %d / %d") % [Tunes.found_count(), avail.size()])
	var shuf: Button = _row(left, "%s%s\n%s" % ["▶  " if mode == Tunes.SHUFFLE else "", _t("Shuffle"), _t("All your CDs, at random")],
		"recycle", MachineKit.MUTED, func() -> void:
			if not Tunes.can_play(Tunes.SHUFFLE):
				EventBus.toast.emit(access_hint(), "hint")
				return
			if Radio.play(Tunes.SHUFFLE):
				EventBus.toast.emit(_t("CD player: shuffle"), "low")
			rebuild.call())
	style_row(shuf, mode == Tunes.SHUFFLE)
	on_btn.call(shuf)
	var focus: Button = shuf if mode == Tunes.SHUFFLE else null
	for id: String in avail:
		var ok: bool = Tunes.is_found(id)
		var cur: bool = id == mode
		var playable := ok and Tunes.can_play(id)
		var txt: String
		if ok:
			txt = "%s%s\n%s" % ["▶  " if cur else "", _t(Tunes.title(id)), Tunes.credit(id)]
		else:
			txt = "? ? ?\n%s" % _where(id)
		var b: Button = _row(left, txt, "" if playable else "lock", Color(MachineKit.FAINT, 0.9), func() -> void:
			if not ok:
				EventBus.toast.emit(_t("Not found yet: %s.") % _where(id), "hint")
				return
			if not Tunes.can_play(id):
				EventBus.toast.emit(access_hint(), "hint")
				return
			if Radio.play(id):
				EventBus.toast.emit(_t("Now playing: %s by %s") % [_t(Tunes.title(id)), _t(Tunes.artist_name(id))], "low")
			rebuild.call())
		style_row(b, cur, not playable)
		on_btn.call(b)
		if cur:
			focus = b
	if not Tunes.held().is_empty():
		left.add_child(MachineKit.eyebrow(_t("CD CASE  ·  SCRATCHED, ONE PLAY EACH  ·  %d / %d") % [Tunes.held().size(), Tunes.case_size()]))
		for id: String in Tunes.held():
			var sb: Button = _row(left, "%s\n%s" % [_t("Play once: %s") % _t(Tunes.title(id)), _t("by %s") % _t(Tunes.artist_name(id))], "", Color.WHITE, func() -> void:
				Tunes.play_scratched(id)
				rebuild.call())
			on_btn.call(sb)
	if focus:
		focus.call_deferred("grab_focus")
	var right: VBoxContainer = _col(body, 0, _t("NOW PLAYING"))
	if mode != "" and (mode == Tunes.SHUFFLE or Tunes.is_found(mode)):
		var id: String = now if now != "" else (mode if mode != Tunes.SHUFFLE else "")
		if mode == Tunes.SHUFFLE:
			right.add_child(MachineKit.eyebrow(_t("Shuffle")))
		if id != "":
			right.add_child(MachineKit.heading(_t(Tunes.title(id)), 28))
			var a: Dictionary = Tunes.artist(str(Tunes.song(id).get("artist", "")))
			right.add_child(MachineKit.text(Tunes.credit(id), 16, MachineKit.CREAM))
			if str(Tunes.song(id).get("desc", "")) != "":
				right.add_child(_wrap(_t(str(Tunes.song(id).get("desc", ""))), 15, MachineKit.MUTED))
			right.add_child(_wrap("%s  ·  %s" % [_t(str(a.get("genre", ""))), _t(str(a.get("bio", "")))], 14, MachineKit.MUTED))
		var off: Button = _row(right, _t("Turn off (back to the day's music)"), "", Color.WHITE, func() -> void:
			Radio.play("")
			EventBus.toast.emit(_t("The CD player goes quiet. The day's music comes back."), "info")
			rebuild.call(), 44)
		UITheme.orange_button(off)
		on_btn.call(off)
	else:
		right.add_child(MachineKit.heading(_t("The day's music"), 28))
		right.add_child(_wrap(_t("Your CDs come on now and then while you work, with quiet in between. Pick one here, or Shuffle, to play them back to back."), 15, MachineKit.MUTED))
	if not Tunes.can_play(Tunes.SHUFFLE):
		right.add_child(_wrap(access_hint(), 14, MachineKit.AMBER))
	elif Tunes.glim_music():
		right.add_child(_wrap(_t("Press %s anywhere for the radio.") % Settings.glyph(TunesPicker.ACTION), 14, MachineKit.MUTED))  # [v10snd]
	else:
		right.add_child(_wrap(_t("The music comes from the CD player, so it's softer far away from it."), 14, MachineKit.MUTED))
	right.add_child(_wrap(_t("You find new CDs under the trash as you clean.") if OnePlanet.on() else _t("You find new CDs under the trash as you clean. Each planet hides its own."), 14, MachineKit.MUTED))
