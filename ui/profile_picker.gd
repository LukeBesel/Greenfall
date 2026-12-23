class_name ProfilePicker
extends Control
## [worlds2] Title screen save profiles (ui/main_menu.gd > Profiles): three slots, each with its
## name, play time, worlds, current world and district, and Bloom %. Per slot: Continue (then the
## world list, ui/world_picker.gd, when the profile has more than one world) or, when empty, New profile;
## Start over (confirm; [v10ui] the title has no New Game button any more), Rename and Delete (confirm). Pad friendly: a focus grid over the slot buttons;
## cancel backs out of a dialog, then the picker. All text through tr().

signal go          ## a profile/world is chosen: the title screen loads the game
signal closed(changed: bool)

var _list: VBoxContainer
var _subtitle: Label
var _grid: Array = []          # rows of Buttons (one row per slot), then [back]
var _back: Button
var _dialog: Control           # confirm / rename overlay (one at a time)
var _worlds: WorldPicker
var _changed: bool = false
var _focus_after: Vector2i = Vector2i(-1, 0)
var _asked: int = 0  # the latest planet asked for that has to wait


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(700, 0)
	pc.add_theme_stylebox_override("panel", SettingsPanel.glass())
	center.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	vb.add_child(UITheme.label(tr("SAVE PROFILES"), 28, BenchKit.HOLO))
	_subtitle = UITheme.label("", 14, UITheme.MUTED)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_subtitle)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	vb.add_child(_list)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot)
	_back = Button.new()
	_back.text = tr("Back")
	_back.custom_minimum_size = Vector2(150, 42)
	_back.pressed.connect(close_picker)
	UITheme.juice(_back)
	foot.add_child(_back)
	_rebuild()
	go.connect(_lock_after_go)


## [o212] A profile/world is chosen and the title is leaving: nothing here takes another confirm.
## Enter and pad A together ran Continue twice, and in the 0.45 s fade the pad could still switch
## to another profile (the game then loaded that one) or start over / delete in it.
func _lock_after_go() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED


func _unlock() -> void:
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED


func open_picker() -> void:
	_unlock()
	_subtitle.text = tr("Each profile has its own progress. Settings are shared.")
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	_focus(Vector2i(SaveManager.profile_slot - 1, 0))


func close_picker() -> void:
	visible = false
	_asked += 1  # whoever waits in _game_is_in() was given up
	closed.emit(_changed)


# --- Cards ---------------------------------------------------------------------------------

func _rebuild() -> void:
	for c: Node in _list.get_children():
		c.queue_free()
	_grid = []
	for n: int in range(1, SaveManager.PROFILES + 1):
		_list.add_child(_card(n))
	_grid.append([_back])
	_chain()


func _card(n: int) -> Control:
	var s: Dictionary = ProfileSlots.summary(n)
	if not s["empty"] and ProfileSlots.is_free(n):  # only a name so far: still a slot for a new profile
		s = s.duplicate()
		s["empty"] = true
	var active: bool = n == SaveManager.profile_slot
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.055, 0.06, 0.85), UITheme.GOLD if active else Color(1, 1, 1, 0.08), 1, 4, 12))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	pc.add_child(hb)
	var badge := UITheme.label("%d" % n, 30, UITheme.GOLD if active else UITheme.MUTED)
	badge.custom_minimum_size = Vector2(34, 0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hb.add_child(badge)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)
	head.add_child(UITheme.label(str(s["name"]).to_upper(), 18, Color.WHITE))
	if active:
		var tag := UITheme.label(tr("ACTIVE"), 13, UITheme.GOLD)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tag)
	var line := summary_text(s)
	var l1 := UITheme.label(line[0], 14, UITheme.CREAM if not s["empty"] else UITheme.MUTED)
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(l1)
	if line[1] != "":
		vb.add_child(UITheme.label(line[1], 13, UITheme.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	vb.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var btns: Array = []
	if not s["empty"]:
		btns.append(_btn(row, tr("Continue"), _continue.bind(n), true))
	else:
		btns.append(_btn(row, tr("New profile"), _new.bind(n, true), true))
	if not s["empty"]:
		btns.append(_btn(row, tr("Start over"), _new.bind(n, false)))
	# [g7] On a controller Rename opened a text box nobody could type in (only B left it). There is
	# no Rename on a controller; with a keyboard it is here as before.
	if not Settings.last_input_pad:
		btns.append(_btn(row, tr("Rename"), _rename.bind(n)))
	if not s["empty"]:
		btns.append(_btn(row, tr("Delete"), _delete.bind(n)))
	# [O122] Only for the active profile (the scan needs its live world list), and only when a
	# planet is offered or tied. Nothing is restored without the dialog's confirmation.
	if active and not _recoverable().is_empty():
		btns.append(_btn(row, tr("Recover a planet"), _recover.bind(n)))
	_grid.append(btns)
	return pc


## Two summary lines for a slot (pure): play time, worlds, current world; district and Bloom %.
static func summary_text(s: Dictionary) -> Array[String]:
	if s.get("unreadable", false):
		return [TranslationServer.translate("Couldn’t read this save. Your files are unchanged."), ""]
	if bool(s.get("empty", true)):
		return [TranslationServer.translate("Empty slot"), ""]
	var w: int = int(s["worlds"])
	# TRANSLATORS: Save profile summary: play time, number of planets, the current planet's name.
	var a: String = TranslationServer.translate("%s  ·  %s  ·  on %s") % [ProfileSlots.hours(float(s["time_s"])),
		TranslationServer.translate_plural("%d planet", "%d planets", w) % w, str(s["world"])]
	if w <= 1:  # [one planet] a count of one planet only hints at others
		# TRANSLATORS: Save profile summary: play time and the planet's name.
		a = TranslationServer.translate("%s  ·  on %s") % [ProfileSlots.hours(float(s["time_s"])), str(s["world"])]
	var parts: Array[String] = []
	if str(s.get("district", "")) != "":
		parts.append(str(s["district"]))
	# TRANSLATORS: Save profile summary: how far the Bloom (restoration milestones) has come.
	parts.append(TranslationServer.translate("Bloom %d%%") % int(s["bloom_pct"]))
	# Only the game's two currencies: Cubes and Parts.
	parts.append(L10nFmt.amount("cubes", float(s.get("cubes", 0.0)), false, str(s.get("planet", Currencies.VERDANCE))))  # [planets-money] that world's money
	# "%s Part" / "%s Parts" is the counted pattern every catalogue has (the "%d part" msgid is in none).
	parts.append(L10nFmt.amount("parts", float(s.get("parts", 0.0))))
	return [a, "  ·  ".join(parts)]


func _btn(row: HBoxContainer, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(118, 38)
	if primary:
		UITheme.orange_button(b)
		b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), Color.WHITE, 2, 5, 8))
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		cb.call())
	b.focus_entered.connect(func() -> void: Audio.play("focus", 1.6, -18.0, 0.0))
	UITheme.juice(b, 1.03)
	row.add_child(b)
	return b


## Focus grid: left/right along a slot's buttons, up/down between slots (same column, clamped).
func _chain() -> void:
	for r: int in _grid.size():
		var row: Array = _grid[r]
		for c: int in row.size():
			var b: Button = row[c]
			var up: Array = _grid[wrapi(r - 1, 0, _grid.size())]
			var dn: Array = _grid[wrapi(r + 1, 0, _grid.size())]
			b.focus_neighbor_left = b.get_path_to(row[maxi(c - 1, 0)])
			b.focus_neighbor_right = b.get_path_to(row[mini(c + 1, row.size() - 1)])
			b.focus_neighbor_top = b.get_path_to(up[mini(c, up.size() - 1)])
			b.focus_neighbor_bottom = b.get_path_to(dn[mini(c, dn.size() - 1)])


func _focus(at: Vector2i) -> void:
	var r: int = clampi(at.x, 0, _grid.size() - 1)
	var row: Array = _grid[r]
	_grab.call_deferred(row[clampi(at.y, 0, row.size() - 1)])


## Deferred: a question may have come up over the page meanwhile (PLAY opens the page and the name
## box at once), and its cards take no focus then.
func _grab(b: Variant) -> void:
	if _dialog == null and is_instance_valid(b) and (b as Button).is_inside_tree() \
			and focus_behavior_recursive != Control.FOCUS_BEHAVIOR_DISABLED:
		(b as Button).grab_focus()


# --- Actions -------------------------------------------------------------------------------

func _use(n: int) -> void:
	if n == SaveManager.profile_slot:
		return  # already loaded (CradleBoot)
	_changed = true
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()


func _continue(n: int) -> void:
	_use(n)
	if CradleMode.worlds().size() > 1:
		# Profile, then world (ui/world_picker.gd).
		if _worlds:
			_worlds.queue_free()
		_worlds = WorldPicker.new()
		add_child(_worlds)
		_worlds.picked.connect(_continue_world)
		_worlds.closed.connect(func() -> void: _focus(Vector2i(n - 1, 0)))
		_worlds.open_picker()
		return
	_continue_world(CradleMode.current_index())


func _continue_world(i: int) -> void:
	SaveManager.finish_write()
	CradleMode.set_aside_cut_landing(i)  # first: lands_anew() would take what is left of it for a save
	if CradleMode.lands_anew(i):
		var go_on: bool = await _game_is_in()
		if not go_on:
			return
	if CradleMode.select_world(i):
		go.emit()
		return
	if is_instance_valid(_worlds) and _worlds.visible:
		_worlds.close_picker()
	if not visible:
		open_picker()
	_subtitle.text = tr("Couldn’t read this save. Your files are unchanged.")


## The first landing on a planet is prepared with the game's own scripts, and those still compile in the
## title's first seconds. The page then says so and takes nothing but "back". False when the player went
## back, or the profile is another one, by the time they are in.
func _game_is_in() -> bool:
	Later.start_game()
	if Later.ready(Later.GAME):
		return true
	if is_instance_valid(_worlds) and _worlds.visible:
		_worlds.close_picker()
	if not visible:
		open_picker()
	_subtitle.text = tr("Loading")
	_lock_after_go()
	_asked += 1
	var mine: int = _asked
	var slot: int = SaveManager.profile_slot
	await Later.all_in()
	if mine != _asked:
		return false
	_unlock()
	_focus(Vector2i(slot - 1, 0))
	return slot == SaveManager.profile_slot


func _new(n: int, empty: bool) -> void:
	var start := _ask_name.bind(n)
	if empty:
		start.call()
		return
	_confirm(tr("START OVER IN %s?") % ProfileSlots.summary(n)["name"],
		tr("Everything in this profile will be erased. The other profiles stay as they are."),
		tr("Erase and start"), start, Vector2i(n - 1, 1))


## No slot changes until the player commits. Empty input keeps the existing
## name or the automatic profile label. Continue bypasses this dialog.
# LineEdit.max_length cuts a pasted character before we see its full sequence.
static func _limit_name(entry: LineEdit) -> void:
	entry.text_changed.connect(func(value: String) -> void:
		if value.length() > ProfileSlots.NAME_MAX:
			var caret := entry.caret_column
			entry.text = ProfileSlots.clean_name(value)
			entry.caret_column = mini(caret, entry.text.length()))


func _ask_name(n: int) -> void:
	_close_dialog()
	var box := _dialog_box(tr("Choose your name"))
	var entry := LineEdit.new()
	entry.name = "PilotName"
	entry.placeholder_text = ProfileSlots.summary(n)["name"]
	_limit_name(entry)
	entry.custom_minimum_size = Vector2(380, 48)
	box.add_child(entry)
	var error := UITheme.label(tr("The game could not be saved. Check for free disk space."), 15, UITheme.GOLD)
	error.hide()
	box.add_child(error)
	var prompt := _dialog
	var launch := func() -> void:
		if _dialog != prompt:
			return
		_use(n)
		if not start_new_game(entry.text):
			error.show()
			entry.grab_focus()
			return
		_close_dialog()
		go.emit()
	var buttons := _dialog_buttons(box, tr("Cancel"), tr("Play"), launch, Vector2i(n - 1, 0))
	entry.text_submitted.connect(func(_name: String) -> void: launch.call())
	entry.focus_neighbor_bottom = entry.get_path_to(buttons[1])
	for button: Button in buttons:
		button.focus_neighbor_top = button.get_path_to(entry)
	entry.call_deferred("grab_focus")


static func start_new_game(pilot_name: String = "") -> bool:
	if not CradleMode.reset_all(pilot_name):
		return false
	GameState.new_game()
	return true


func _delete(n: int) -> void:
	var del: Callable = func() -> void:
		SaveManager.delete_profile(n)
		if n == SaveManager.profile_slot:
			CradleMode.reload_for_profile()
		_changed = true
		_rebuild()
		_focus(Vector2i(n - 1, 0))
	_confirm(tr("DELETE %s?") % ProfileSlots.summary(n)["name"],
		tr("This profile's progress will be erased. This can't be undone."),
		tr("Delete"), del, Vector2i(n - 1, 0))


## [O122] Offered or tied orphans of the active profile (read-only scan).
func _recoverable() -> Array:
	if not CradleMode.persist:
		return []
	var r: Dictionary = CradleMode.RecoveryCandidates.scan(SaveManager.save_dir(), CradleMode.profile)
	return (r["candidates"] as Array).filter(func(c: Dictionary) -> bool: return c["status"] in ["offer", "tie"])


## [O122] One line per candidate with what a player recognises; a tie says so. Each choice
## opens a confirmation naming the slot before anything is written.
func _recover(n: int) -> void:
	_close_dialog()
	var box: VBoxContainer = _dialog_box(tr("RECOVER A PLANET"))
	var intro := UITheme.label(tr("These saves are on this computer but not in this profile's planets. Nothing is added until you choose one."), 14)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(440, 0)
	box.add_child(intro)
	for c: Dictionary in _recoverable():
		var k := Homeward.planet_index(str(c["planet"]))
		var f: Dictionary = c["facts"]
		var when := Time.get_datetime_string_from_unix_time(int(f.get("saved_unix", 0.0)), true)
		var text := tr("%s · saved %s · played %s") % [Homeward.planet_name(k), when, ProfileSlots.hours(float(f.get("time_played", 0.0)))]
		if c["status"] == "tie":
			text += "  " + tr("(another save claims this planet too)")
		var pick := c.duplicate()
		_btn_in(box, text, func() -> void:
			_confirm(tr("RECOVER %s?") % Homeward.planet_name(k).to_upper(),
				tr("This adds that save back to your planets as it was. No items, Parts or Heirlooms are added. Your current planet does not change."),
				tr("Recover"), func() -> void:
					if CradleMode.restore_orphan(int(pick["slot"]), pick["status"] == "tie"):
						_changed = true
					else:
						_subtitle.text = tr("Couldn’t recover this save. Your files are unchanged.")
					_rebuild()
					_focus(Vector2i(n - 1, 0)),
				Vector2i(n - 1, 0)))
	_dialog_buttons(box, tr("Cancel"), tr("Close"), _close_dialog, Vector2i(n - 1, 0))


func _btn_in(box: VBoxContainer, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	box.add_child(b)


func _rename(n: int) -> void:
	_close_dialog()
	var box: VBoxContainer = _dialog_box(tr("RENAME PROFILE"))
	var le := LineEdit.new()
	le.text = ProfileSlots.summary(n)["name"]
	_limit_name(le)
	le.custom_minimum_size = Vector2(380, 44)
	le.select_all_on_focus = true
	box.add_child(le)
	var ok: Callable = func() -> void:
		if ProfileSlots.rename(n, le.text):
			_changed = true
		_close_dialog()
		_rebuild()
		_focus(Vector2i(n - 1, 0))
	le.text_submitted.connect(func(_t: String) -> void: ok.call())
	var row: Array[Button] = _dialog_buttons(box, tr("Cancel"), tr("Save"), ok, Vector2i(n - 1, 0))
	le.focus_neighbor_bottom = le.get_path_to(row[1])
	row[0].focus_neighbor_top = row[0].get_path_to(le)
	row[1].focus_neighbor_top = row[1].get_path_to(le)
	le.call_deferred("grab_focus")


func _confirm(title: String, msg: String, yes_text: String, yes: Callable, back_to: Vector2i) -> void:
	_close_dialog()
	var box: VBoxContainer = _dialog_box(title)
	var m := UITheme.label(msg, 15)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.custom_minimum_size = Vector2(440, 0)
	box.add_child(m)
	var run: Callable = func() -> void:
		_close_dialog()
		yes.call()
	var row: Array[Button] = _dialog_buttons(box, tr("Cancel"), yes_text, run, back_to)
	row[0].call_deferred("grab_focus")


func _dialog_box(title: String) -> VBoxContainer:
	_dialog = Control.new()
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dialog)
	_hold_page(true)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", SettingsPanel.glass())
	center.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	pc.add_child(vb)
	vb.add_child(UITheme.label(title.to_upper(), 22, BenchKit.HOLO))
	return vb


func _dialog_buttons(box: VBoxContainer, no_text: String, yes_text: String, yes: Callable, back_to: Vector2i) -> Array[Button]:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 12)
	box.add_child(hb)
	var no := Button.new()
	no.text = no_text
	no.custom_minimum_size = Vector2(150, 44)
	no.pressed.connect(func() -> void:
		_close_dialog()
		_focus(back_to))
	UITheme.juice(no)
	hb.add_child(no)
	var y := Button.new()
	y.text = yes_text
	y.custom_minimum_size = Vector2(170, 44)
	UITheme.orange_button(y)
	y.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), Color.WHITE, 2, 5, 8))
	y.pressed.connect(yes)
	UITheme.juice(y)
	hb.add_child(y)
	no.focus_neighbor_right = no.get_path_to(y)
	y.focus_neighbor_left = y.get_path_to(no)
	_focus_after = back_to
	return [no, y]


func _close_dialog() -> void:
	if _dialog and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null
	_hold_page(false)


## While a question is up the page behind it takes no focus: the D-pad walked off the box onto
## its cards and Back, and A there acted under the dim.
func _hold_page(held: bool) -> void:
	for c: Node in get_children():
		if c is Control and c != _dialog:
			(c as Control).focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if held else Control.FOCUS_BEHAVIOR_INHERITED


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	if _worlds and is_instance_valid(_worlds) and _worlds.visible:
		return  # the world list handles its own cancel
	get_viewport().set_input_as_handled()
	if _dialog:
		_close_dialog()
		_focus(_focus_after)
	else:
		close_picker()
