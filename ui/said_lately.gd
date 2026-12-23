class_name SaidLately
extends RefCounted
## What was said lately: the last KEEP spoken lines in full (Subtitles.queue_line, story/banter.gd),
## newest first on a page of the Codex, for a player who missed one or reads slowly. Kept in memory
## only, and cleared on the title screen.

const KEEP: int = 50

static var lines: Array[Dictionary] = []  # {"who": a speaker of Subtitles.SPEAKERS or "lumi" / "juno", "text"}, newest last


static func add(text: String, who: String) -> void:
	var line := {"who": who, "text": Subtitles.plain(text).strip_edges()}
	if str(line["text"]) == "" or (not lines.is_empty() and lines[-1] == line):
		return
	lines.append(line)
	while lines.size() > KEEP:
		lines.pop_front()


## A line that was dropped before anybody saw it.
static func forget(text: String) -> void:
	for i: int in range(lines.size() - 1, -1, -1):
		if lines[i]["text"] == Subtitles.plain(text).strip_edges():
			lines.remove_at(i)
			return


static func name_of(who: String) -> String:
	if who in ["lumi", "juno", "glim"]:
		return ThoughtBubble.name_of("lumi" if who == "lumi" else "juno")
	var tag: String = (Subtitles.SPEAKERS.get(who, Subtitles.SPEAKERS[""]) as Dictionary)["tag"]
	return TranslationServer.translate(tag) if tag != "" else ""


## The Codex page. Every line can hold the focus, so keys and a controller scroll it like the wheel.
static func build(body: Control) -> Control:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	body.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	if lines.is_empty():
		list.add_child(UITheme.label(TranslationServer.translate("Nobody has said anything yet."), 16, UITheme.MUTED))
	var first: Control = null
	for i: int in range(lines.size() - 1, -1, -1):
		var row := _row(lines[i])
		list.add_child(row)
		if first == null:
			first = row
	return first


static func _row(line: Dictionary) -> Control:
	var who: String = line["who"]
	var row := PanelContainer.new()
	var rest := UITheme.box(Color(0.04, 0.045, 0.055, 0.85), Color(1, 1, 1, 0.07), 1, 8, 12)
	row.add_theme_stylebox_override("panel", rest)
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_filter = Control.MOUSE_FILTER_PASS  # the wheel reaches the list
	row.set_meta("own_focus_ring", true)
	row.focus_entered.connect(func() -> void: row.add_theme_stylebox_override("panel", UITheme.box(Color(0.12, 0.12, 0.12, 0.95), UITheme.GOLD, 1, 8, 12)))
	row.focus_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", rest))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	row.add_child(vb)
	var title := name_of(who)
	if title != "":
		var style: Dictionary = Subtitles.SPEAKERS.get("glim" if who == "juno" else who, Subtitles.SPEAKERS["wren"])
		vb.add_child(_label(title, 13, style["tag_col"]))
	var said := _label(str(line["text"]), 16, UITheme.CREAM)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(said)
	row.accessibility_name = ("%s: %s" % [title, line["text"]]) if title != "" else str(line["text"])
	return row


static func _label(text: String, px: int, col: Color) -> Label:
	var l := UITheme.label(text, px, col)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # shown as it was said
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
