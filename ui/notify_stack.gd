class_name NotifyStack
extends VBoxContainer
## One tidy notification stack (bottom-left) for toasts, achievements, Codex entries and story
## lines: at most MAX rows, short lifetimes, soft fades. A repeat of a visible message refreshes
## that row ("x2") instead of stacking. These use the radio panel when a shared subtitle bar is absent.

const TransmissionPanel = preload("res://ui/transmission_panel.gd")
const MAX: int = 3
## [vqa] The stack never shows more than about this many text lines: older rows fade out early.
const MAX_LINES: int = 3
const WIDTH: float = 300.0
## [onboard2] A row on its way out fades over this long, then is gone: no half-faded "ghost"
## rows lingering behind newer ones.
const FADE_OUT_S: float = 0.25
const LIFE: Dictionary = {"info": 3.5, "hint": 5.0, "story": 5.0, "goal": 3.8, "level": 3.5}  # [v9d] long enough to read
## [v9d] The toast queue (owner: "easy to understand"): a burst of toasts used to land at once and
## the stack threw the first lines away. Now lines wait their turn: a new row shows only once the
## newest one has been up GAP_S, at most LIVE_MAX rows are readable together, and a burst keeps
## story, hint and goal lines (never dropped) while extra "info" / "level" lines beyond QUEUE_MAX
## are skipped (counted in skipped).
const GAP_S: float = 1.8
const LIVE_MAX: int = 2
const QUEUE_MAX: int = 4
## A message longer than ROW_LINES comes in two or more rows, cut between sentences: the next one waits
## until this one has been read for PAGE_S. It used to be cut off with "…".
const ROW_LINES: int = 2
const PAGE_S: float = 3.6
const PRIO: Dictionary = {"story": 3, "hint": 2, "goal": 2, "level": 1, "info": 1}

var _rows: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var skipped: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)
	custom_minimum_size = Vector2(WIDTH, 0)


## WREN and routine status share Lumi’s cyan. A tip or story cue gets a warm signal.
static func accent(kind: String) -> Color:
	return UITheme.GOLD if kind in ["hint", "tip", "story", "warn"] else TransmissionPanel.SIGNAL


## [v9d] A small picture for a toast (ui/step_icons.gd), from the line's English source when it
## has one, else from its kind.
const ICON_WORDS: Array = [["cube", "cube"], ["Cube", "cube"], ["bale", "bale"],
	["seed", "seed"], ["Seed", "seed"], ["Rain", "drop"], ["plant", "sprout"], ["Part", "part"], ["part", "part"],
	["robot", "bot"], ["Robot", "bot"], ["hiccup", "bot"], ["Rocket", "rocket"], ["rocket", "rocket"], ["awake", "flag"],
	["station", "flag"], ["Outpost", "house"], ["base", "house"], ["Hub", "house"], ["research", "flask"],
	["Research", "flask"], ["visitor", "heart"], ["cat", "heart"], ["Juno", "lantern"], ["workbench", "gear"],
	["build", "gear"], ["Achievement", "trophy"], ["hex", "hex"], ["sells", "cube"], ["CD", "star"]]


static func icon_for(src: String, kind: String) -> String:
	match kind:
		"crew_sale": return Currencies.local_icon()
		"crew_parts": return "part"
		"crew_clean": return "hex"
	for wv: Array in ICON_WORDS:
		if str(wv[0]) in src:
			return Currencies.local_icon() if str(wv[1]) == "cube" else str(wv[1])  # [planets-money] the planet's money
	match kind:
		"story": return "star"
		"hint": return "data"
		"goal": return "check"
		"level": return "trophy"
	return "star"


func push(text: String, kind: String = "info") -> void:
	if text.strip_edges() == "":
		return
	var src: String = text
	text = tr(text)  # [l10n] plain data toasts (formatted ones arrive translated); [v9d] key names follow the binding
	if "{" in text:
		text = Later.of("res://story/objectives.gd").glyphs(text)
	for r: Dictionary in _rows:
		if str(r["text"]) == text and is_instance_valid(r["node"]):
			r["count"] = int(r["count"]) + 1
			(r["label"] as Label).text = "%s   x%d" % [text, int(r["count"])]
			r["left"] = maxf(float(r["left"]), float(LIFE.get(kind, 4.0)))
			(r["node"] as Control).modulate.a = 1.0
			return
	for q: Dictionary in _queue:
		if str(q["text"]) == text:
			q["count"] = int(q["count"]) + 1
			return
	_queue.append({"text": text, "kind": kind, "src": src, "count": 1, "prio": int(PRIO.get(kind, 1))})
	while _queue.size() > QUEUE_MAX:  # a burst: skip the oldest low-priority line, if any
		var k: int = -1
		for i: int in _queue.size():
			if int(_queue[i]["prio"]) <= 1:
				k = i
				break
		if k < 0:
			break
		_queue.remove_at(k)
		skipped += 1
	_pump()


## Lines waiting their turn.
func pending() -> int:
	return _queue.size()


## Shows the next queued line when the stack has room and the newest row has been read a moment.
func _pump() -> void:
	while not _queue.is_empty():
		var live: int = live_count()
		if live >= LIVE_MAX:
			return
		var best: int = 0
		for i: int in _queue.size():  # story first, then oldest
			if int(_queue[i]["prio"]) > int(_queue[best]["prio"]):
				best = i
		var q: Dictionary = _queue[best]
		if not _rows.is_empty() and live > 0 and float(_rows[-1]["age"]) < float(q.get("wait", GAP_S)):
			return
		_queue.remove_at(best)
		_show(str(q["text"]), str(q["kind"]), str(q["src"]), int(q["count"]))


func _show(text: String, kind: String, src: String, count: int) -> void:
	var row := HBoxContainer.new()
	const GAP := 18
	row.add_theme_constant_override("separation", GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := accent(kind)
	var pic := TransmissionPanel.SignalMark.new()
	pic.show_mark(icon_for(src, kind), light)
	row.add_child(pic)
	var back := TransmissionPanel.new()
	back.configure(Color(TransmissionPanel.INK, 0.83), pic, GAP, true)
	back.tint(back.ink, light)
	var face: Font = UITheme.face("medium")
	var room: float = WIDTH - back.get_theme_stylebox("panel").get_minimum_size().x - pic.custom_minimum_size.x - GAP
	var parts := pages(text, face, HudReadable.PX_BODY, room)
	if parts.size() > 1:
		text = parts[0]
		_queue.push_front({"text": parts[1], "kind": kind, "src": src, "count": 1, "prio": maxi(int(PRIO.get(kind, 1)), 2), "wait": PAGE_S})
	var l := UITheme.label(text if count <= 1 else "%s   x%d" % [text, count], HudReadable.PX_BODY, Color("#eff7ff"))
	l.add_theme_font_override("font", face)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(room, 0)
	l.max_lines_visible = ROW_LINES + 1  # [vqa] one long sentence in a long language may take a third
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	back.add_child(row)
	back.modulate.a = 0.0
	add_child(back)
	_rows.append({"node": back, "label": l, "text": text, "count": count, "left": float(LIFE.get(kind, 4.0)), "age": 0.0})
	while _rows.size() > MAX:
		var old: Dictionary = _rows.pop_front()
		var n: Control = old["node"]
		if is_instance_valid(n):
			n.queue_free()
	_retire_over_budget(1 if text.length() <= 32 else 2)  # ~32 characters fit one line beside the icon


## [what fits in one row, the rest], or [text] when it fits or is a single sentence.
static func pages(text: String, face: Font, px: int, width: float) -> PackedStringArray:
	var most: float = face.get_height(px) * (ROW_LINES + 0.5)
	var fits := func(t: String) -> bool: return face.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, width, px).y <= most
	if fits.call(text):
		return [text]
	var cut: int = 0
	for i: int in range(1, text.length()):
		var ends: bool = text[i - 1] in "。！？" or (text[i] == " " and text[i - 1] in ".!?")
		if ends and (cut == 0 or fits.call(text.left(i))):
			cut = i
	return [text] if cut == 0 or text.substr(cut).strip_edges() == "" else [text.left(cut), text.substr(cut).strip_edges()]


func _process(delta: float) -> void:
	# [vqa] Line budget: while the rows wrap to more than MAX_LINES lines, the oldest fades out now.
	_retire_over_budget(-1)
	for i: int in range(_rows.size() - 1, -1, -1):
		var r: Dictionary = _rows[i]
		var n: Control = r["node"]
		if not is_instance_valid(n):
			_rows.remove_at(i)
			continue
		r["age"] = float(r["age"]) + delta
		r["left"] = float(r["left"]) - delta
		var a: float = minf(clampf(float(r["age"]) / 0.3, 0.0, 1.0), clampf(float(r["left"]) / FADE_OUT_S, 0.0, 1.0))
		n.modulate.a = a
		if float(r["left"]) <= 0.0:
			n.queue_free()
			_rows.remove_at(i)
	_pump()  # [v9d] the next queued line, once the newest has been up a moment


## Oldest rows leave (FADE_OUT_S) while the stack is over MAX_LINES text lines. new_lines: the
## newest row's line count if its label hasn't been laid out yet (-1 = ask the label).
func _retire_over_budget(new_lines: int) -> void:
	var lines: int = 0
	for i: int in _rows.size():
		var l: Label = _rows[i]["label"]
		if not is_instance_valid(l) or float(_rows[i]["left"]) <= FADE_OUT_S:
			continue  # already leaving
		var n: int = new_lines if (i == _rows.size() - 1 and new_lines > 0) else maxi(1, l.get_line_count())
		lines += mini(n, 2)
	var k: int = 0
	while lines > MAX_LINES and k < _rows.size() - 1:
		var r: Dictionary = _rows[k]
		if float(r["left"]) > FADE_OUT_S and is_instance_valid(r["label"]):
			lines -= mini(maxi(1, (r["label"] as Label).get_line_count()), 2)
			r["left"] = FADE_OUT_S
		k += 1


## Rows currently readable (not on their way out).
func live_count() -> int:
	var n: int = 0
	for r: Dictionary in _rows:
		if float(r["left"]) > FADE_OUT_S:
			n += 1
	return n


func count() -> int:
	return _rows.size()
