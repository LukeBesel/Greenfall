class_name ExtrasCdList
extends RefCounted
## [tunes] The Keepsakes "CD player" tab (ui/extras_panel.gd): your CDs with the artist, locked
## ones with a lock and where they are found, a Shuffle row on top, and what is playing now.

const UsbClues := preload("res://systems/usb_clues.gd")


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


static func _col(body: Control, share: float, title: String) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", TreasureShelf._glass(16))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_stretch_ratio = share
	body.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	if title != "":
		vb.add_child(UITheme.label(title, 14, UITheme.MUTED))
	return vb


## A starter track can already be listed while the first CD is still buried.
static func access_hint() -> String:
	if not Tunes.first_cd_found():
		return _t("Keep scooping trash in Landing Yard to find your first CD.")
	return _t("Use the CD player at base or fit Juno’s Music upgrade.")


## [treasures] Where a missing CD is: hidden at a base (story/treasures.gd), else its planet's rubble.
static func _where(id: String) -> String:
	var hint := Tunes.secret_hint(id)
	if not hint.is_empty():
		return hint
	var pid: String = Tunes.where_found(id)  # [one planet] the first CD lies where the opening puts it
	var site: int = Treasures.cd_site(pid, id)
	if site >= 0:
		return _t("Hidden under the trash in %s") % TreasureShelf.base_label(pid, site, "cd:" + id)
	return _t("Found on %s") % Tunes.planet_name(pid)


## Give each name its own line so the row can still fit beside the lock.
static func _locked_text(id: String) -> String:
	var site := UsbClues.clue_site(id)
	if site >= 0:
		return "%s\n%s" % [_t(Tunes.title(id)), TreasureShelf.base_label("verdance", site, "cd:" + id)]
	return "? ? ?\n%s" % _where(id)


static func _wrap(text: String, size: int, col: Color) -> Label:
	var l: Label = UITheme.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _row(parent: Control, text: String, icon: String, icon_col: Color, cb: Callable, h: float = 52.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		cb.call())
	parent.add_child(b)
	if icon != "":
		var iv := ResearchIcons.IconView.new(icon, 26, icon_col, false)
		iv.anchor_left = 1.0
		iv.anchor_right = 1.0
		iv.anchor_top = 0.5
		iv.anchor_bottom = 0.5
		iv.offset_left = -36.0
		iv.offset_right = -10.0
		iv.offset_top = -13.0
		iv.offset_bottom = 13.0
		b.add_child(iv)
	return b


## The panel schedules one focus after rebuilding. Give it the selected
## disc or Shuffle, so its deferred focus agrees with the marked row.
static func build(_panel: Node, body: Control, on_btn: Callable, rebuild: Callable) -> void:
	var avail: Array[String] = Tunes.listed()  # [one planet] without the CDs of closed planets
	var mode: String = Radio.playing()
	var now: String = Tunes.now_playing()
	var left: VBoxContainer = _col(body, 1.2, _t("CDS  ·  %d / %d") % [Tunes.found_count(), avail.size()])
	var shuf: Button = _row(left, "%s%s\n%s" % ["▶  " if mode == Tunes.SHUFFLE else "", _t("Shuffle"), _t("All your CDs, at random")],
		"recycle", UITheme.ICE, func() -> void:
			if not Tunes.can_play(Tunes.SHUFFLE):
				EventBus.toast.emit(access_hint(), "hint")
				return
			if Radio.play(Tunes.SHUFFLE):
				EventBus.toast.emit(_t("CD player: shuffle"), "low")
			rebuild.call())
	if mode == Tunes.SHUFFLE:
		ExtrasPanel._mark(shuf)
	var focus: Button = shuf
	for id: String in avail:
		var ok: bool = Tunes.is_found(id)
		var cur: bool = id == mode
		var playable := ok and Tunes.can_play(id)
		var txt: String
		if ok:
			txt = "%s%s\n%s" % ["▶  " if cur else "", _t(Tunes.title(id)), _t("by %s") % _t(Tunes.artist_name(id))]
		else:
			txt = _locked_text(id)
		var b: Button = _row(left, txt, "" if playable else "lock", Color(UITheme.MUTED, 0.7), func() -> void:
			if not ok:
				EventBus.toast.emit(_t("Not found yet: %s.") % _where(id), "hint")
				return
			if not Tunes.can_play(id):
				EventBus.toast.emit(access_hint(), "hint")
				return
			if Radio.play(id):
				EventBus.toast.emit(_t("Now playing: %s by %s") % [_t(Tunes.title(id)), _t(Tunes.artist_name(id))], "low")
			rebuild.call())
		b.add_theme_color_override("font_color", UITheme.CREAM if playable else UITheme.MUTED)
		if cur:
			ExtrasPanel._mark(b)
			focus = b
	if not Tunes.held().is_empty():
		left.add_child(UITheme.label(_t("CD CASE  ·  SCRATCHED, ONE PLAY EACH  ·  %d / %d") % [Tunes.held().size(), Tunes.case_size()], 14, UITheme.MUTED))
		for id: String in Tunes.held():
			var sb: Button = _row(left, "%s\n%s" % [_t("Play once: %s") % _t(Tunes.title(id)), _t("by %s") % _t(Tunes.artist_name(id))], "", Color.WHITE, func() -> void:
				Tunes.play_scratched(id)
				rebuild.call())
			sb.add_theme_color_override("font_color", UITheme.CREAM)
	on_btn.call(focus)
	var right: VBoxContainer = _col(body, 1.0, _t("NOW PLAYING"))
	var disc := CollectIcon.new("disc", mode != "", CodexScreen.COLLECT_COLOR, 64.0)
	disc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(disc)
	if mode != "" and (mode == Tunes.SHUFFLE or Tunes.is_found(mode)):
		var id: String = now if now != "" else (mode if mode != Tunes.SHUFFLE else "")
		if mode == Tunes.SHUFFLE:
			right.add_child(UITheme.label(_t("Shuffle"), 14, UITheme.ICE))
		if id != "":
			right.add_child(UITheme.label(_t(Tunes.title(id)), 22, UITheme.CREAM))
			var a: Dictionary = Tunes.artist(str(Tunes.song(id).get("artist", "")))
			right.add_child(UITheme.label(Tunes.credit(id), 16, UITheme.ICE))
			if str(Tunes.song(id).get("desc", "")) != "":
				right.add_child(_wrap(_t(str(Tunes.song(id).get("desc", ""))), 15, UITheme.MUTED))
			right.add_child(_wrap("%s  ·  %s" % [_t(str(a.get("genre", ""))), _t(str(a.get("bio", "")))], 14, UITheme.MUTED))
		_row(right, _t("Turn off (back to the day's music)"), "", Color.WHITE, func() -> void:
			Radio.play("")
			EventBus.toast.emit(_t("The CD player goes quiet. The day's music comes back."), "info")
			rebuild.call(), 44)
	else:
		right.add_child(UITheme.label(_t("The day's music"), 22, UITheme.CREAM))
		right.add_child(_wrap(_t("Your CDs come on now and then while you work, with quiet in between. Pick one here, or Shuffle, to play them back to back."), 15, UITheme.MUTED))
	if not Tunes.can_play(Tunes.SHUFFLE):
		right.add_child(_wrap(access_hint(), 14, UITheme.CREAM))
	elif Tunes.glim_music():
		right.add_child(PromptLabel.new(_t("Press %s anywhere for the radio.") % "{%s}" % JunoHub.ACTION, 14, UITheme.CREAM))  # [v10snd]
	else:
		right.add_child(_wrap(_t("The music comes from the CD player, so it's softer far away from it."), 14, UITheme.MUTED))
	right.add_child(_wrap(_t("You find new CDs under the trash as you clean.") if OnePlanet.on() else _t("You find new CDs under the trash as you clean. Each planet hides its own."), 14, UITheme.MUTED))
