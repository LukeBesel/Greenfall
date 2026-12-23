class_name WorldPrompt
extends Label
## [prompts] The HUD's interact prompt: a key badge and a few words ("[E]  pick up bale"), in the
## same badge style as every other prompt (PromptGlyph). It stays a Label, so the HUD and its tools
## keep setting and reading `text` and its rect (ui/hud.gd sets it every frame to "E   pick up
## bale" with the interact glyph of the device in use, or a robot's line with no key); the Label's
## own letters are invisible and it draws the badge and the words itself.
##  - The key is the interact binding when the text starts with its glyph on either device (or a
##    "{action}" token anywhere); the badge follows the device in use and a rebind at once.
##  - It fades in (0.12 s) and out (0.18 s), never pops. A different prompt dips out and in; the
##    same prompt with a number ticking (a cost, a %) or on another device swaps in place.
##  - While one prompt shows, the width it holds only grows (smoothly), so the key never slides as
##    the words change length; it lets go when the prompt goes.
##  - A prompt that can't be done right now (not enough to pay, an outpost whose hex isn't clean
##    yet) dims its key and shows the reason in a soft red: pressing only explains.
##  - [hud2] It never runs past the HUD's safe width (max_w): a longer prompt (a landmark's line in
##    German or at UI scale 1.5) wraps, the key badge first and the words after it in one column;
##    a word too long for a line (CJK has no spaces) breaks between letters. Never an ellipsis.
## Dev (shots): --prompt-demo[=TEXT] holds a prompt on screen ("E   pick up bale" by default; the E
## becomes the interact key of the device in use, add --hud-pad for the pad's).

const FADE_IN_S: float = 0.12
const FADE_OUT_S: float = 0.18
const GAP: float = 8.0
const WORDS_DIM := Color(0.9, 0.9, 0.87, 0.78)
const REASON := Color(0.95, 0.55, 0.5)
## [hud2] Space between wrapped lines, and the least room a hanging indent leaves for the words.
const LINE_GAP: float = 3.0
const MIN_COLUMN: float = 160.0

var px: int = 16
var color: Color = UITheme.CREAM
## What is drawn now: {"parts": [["glyph", action] | ["text", s] | ["price", currency, digits]], "dim": bool, "reason": String, "id": String}.
var shown: Dictionary = {}
## A short timing window borrows this line while a transmission hides
## the normal gauge. Its deadline cannot wait for a label fade.
var press_painter: Callable
var _alpha: float = 0.0
var bill := {}
var _target_bill := {}
var _target: String = ""
var _target_id: String = ""
var _hold_w: float = 0.0
var _box_w: float = 0.0
## One badge spec per part (null for words), for the device in use.
var _specs: Array = []
var _dev_pad_told: bool = false
## [hud2] The widest the prompt may draw (logical px). The HUD sets its safe width; 0 = the
## viewport's width less HudReadable.SAFE on each side.
var max_w: float = 0.0:
	set(v):
		if absf(v - max_w) > 0.5:
			max_w = v
			_relayout()
## [hud2] What is shown, laid out (lay_out()): {"lines": [[item, ...], ...], "w": widest line incl.
## the indent, "indent": x of lines after the first}; item = [kind, payload, x, w] with kind
## "glyph" (part index), "price" (currency and amount), "text" or "reason" (words).
var _lay: Dictionary = {"lines": [], "w": 0.0, "indent": 0.0}
var _laid_limit: float = -1.0
var _laid_px: int = 0


static func make(p_px: int = 16, p_color: Color = UITheme.CREAM) -> WorldPrompt:
	var w := WorldPrompt.new()
	w.px = p_px
	w.color = p_color
	return w


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_text = true  # the Label's own letters take no width; the drawn prompt sets it
	add_theme_font_size_override("font_size", px)
	for c: String in ["font_color", "font_shadow_color", "font_outline_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))


func _ready() -> void:
	add_theme_font_size_override("font_size", px)
	Settings.input_device_changed.connect(_on_device)
	Settings.changed.connect(_refresh_glyph)
	_refresh_glyph()
	custom_minimum_size.y = line_h()


func _on_device(_pad: bool) -> void:
	_refresh_glyph()


## The badges follow the device in use and the bindings at once (no fade).
func _refresh_glyph() -> void:
	_specs = []
	for p: Array in shown.get("parts", []):
		_specs.append(PromptGlyph.spec_for(str(p[1]), Settings.last_input_pad) if p[0] == "glyph" else null)
	_relayout()


## [hud2] Lays out what is shown at the width there is, and sizes the label to it: the width it
## holds only grows while one prompt shows (never past the limit), the height is its lines.
func _relayout() -> void:
	var limit: float = avail_w()
	_laid_limit = limit
	_laid_px = draw_px()
	_lay = lay_out(shown.get("parts", []), str(shown.get("reason", "")), _specs, _font(), draw_px(), limit)
	if not shown.is_empty():
		_hold_w = minf(maxf(_hold_w, content_width()), maxf(limit, content_width()))
		_box_w = minf(_box_w, _hold_w)
		custom_minimum_size.x = _hold_w
	var n: int = maxi(1, (_lay["lines"] as Array).size())
	custom_minimum_size.y = line_h() * n + LINE_GAP * (n - 1)
	queue_redraw()


func _font() -> Font:
	return get_theme_font("font") if is_inside_tree() else ThemeDB.fallback_font


## [hud2] The size the words and the badge are drawn at: every size here goes through it (the
## layout, the height, the draw), so a text-size rule only has to change this one place.
func draw_px() -> int:
	return ReadableUI.px(px)


## One line's height: the words or the key badge, whichever is taller.
func line_h() -> float:
	var dpx: int = draw_px()
	return maxf(_font().get_height(dpx), float(PromptGlyph.badge_h(dpx)) + 2.0)


## [hud2] The widest the prompt may draw now (max_w, else the viewport less the safe margins).
func avail_w() -> float:
	if max_w > 0.0:
		return max_w
	var vw: float = get_viewport_rect().size.x if is_inside_tree() else 1280.0
	return maxf(MIN_COLUMN, vw - 2.0 * HudReadable.SAFE)


## [hud2] How `t` would lay out here, as this prompt draws it: {"w": widest line, "lines": n}
## (tools/ui_audit_run.gd checks the landmark prompts with it in every language).
func measure(t: String, cost: Dictionary = {}) -> Dictionary:
	var p: Dictionary = parse(t, cost)
	var specs: Array = []
	for part: Array in p["parts"]:
		specs.append(PromptGlyph.spec_for(str(part[1]), Settings.last_input_pad) if part[0] == "glyph" else null)
	var lay: Dictionary = lay_out(p["parts"], str(p["reason"]), specs, _font(), draw_px(), avail_w())
	return {"w": float(lay["w"]), "lines": (lay["lines"] as Array).size()}


## [hud2] Lays parts out in lines no wider than `limit` (pure). The key badge leads; the words after
## it wrap into a column under the first word (a hanging indent), or from the left edge when that
## column would be too narrow; words of one part are a space apart, parts GAP apart; a word wider
## than a line breaks between letters. Returns {"lines", "w", "indent"} (see _lay).
static func lay_out(parts: Array, reason: String, specs: Array, f: Font, p_px: int, limit: float) -> Dictionary:
	var items: Array = []  # [kind, payload, w, gap before, font px, spaces before (a word of a part)]
	for i: int in parts.size():
		var p: Array = parts[i]
		if p[0] == "glyph":
			var spec: Dictionary = specs[i] if i < specs.size() and specs[i] is Dictionary else PromptGlyph.spec_for(str(p[1]), Settings.last_input_pad)
			items.append(["glyph", i, PromptGlyph.badge_w(spec, p_px), GAP, p_px, ""])
		elif p[0] == "price":
			# One fixed item, so the currency can never wrap away from the number.
			var width := float(p_px) + 12.0 + _w(f, p[2], p_px)
			items.append(["price", p, width, GAP, p_px, ""])
		else:
			_words_into(items, "text", str(p[1]), f, p_px)
	if reason != "":
		_words_into(items, "reason", reason, f, p_px - 2)
	var indent: float = 0.0
	if not items.is_empty() and items[0][0] == "glyph" and limit - (float(items[0][2]) + GAP) >= MIN_COLUMN:
		indent = float(items[0][2]) + GAP
	var lines: Array = []
	var cur: Array = []
	var x: float = 0.0
	var widest: float = 0.0
	var k: int = 0
	while k < items.size():
		var it: Array = items[k]
		var start: float = indent if not lines.is_empty() else 0.0
		var gap: float = float(it[3]) if not cur.is_empty() else 0.0
		var w: float = float(it[2])
		if not cur.is_empty() and start + x + gap + w > limit + 0.5:
			if start + w > limit + 0.5 and it[0] in ["text", "reason"]:
				# A word wider than a whole line: what fits goes on this line, the rest on the next.
				var head: String = _fit_chars(str(it[1]), f, int(it[4]), limit - start - x - gap)
				if head != "":
					_put(cur, it, head, start + x + gap, f)
					x += gap + _w(f, head, int(it[4]))
					items[k] = [it[0], str(it[1]).substr(head.length()), _w(f, str(it[1]).substr(head.length()), int(it[4])), 0.0, it[4], ""]
			widest = maxf(widest, start + x)
			lines.append(cur)
			cur = []
			x = 0.0
			continue
		if cur.is_empty() and start + w > limit + 0.5 and it[0] in ["text", "reason"]:
			var head2: String = _fit_chars(str(it[1]), f, int(it[4]), limit - start)
			if head2 != "" and head2.length() < str(it[1]).length():
				_put(cur, it, head2, start, f)
				widest = maxf(widest, start + _w(f, head2, int(it[4])))
				lines.append(cur)
				cur = []
				x = 0.0
				var rest: String = str(it[1]).substr(head2.length())
				items[k] = [it[0], rest, _w(f, rest, int(it[4])), 0.0, it[4], ""]
				continue
		# Joins the word before it when both are words of one part (one string, drawn as one).
		if not cur.is_empty() and gap < GAP and it[0] in ["text", "reason"] and (cur[-1] as Array)[0] == it[0]:
			var last: Array = cur[-1]
			last[1] = str(last[1]) + str(it[5]) + str(it[1])
			last[3] = _w(f, str(last[1]), int(it[4]))
			x = float(last[2]) - start + float(last[3])
		else:
			cur.append([it[0], it[1], start + x + gap, w, it[4]])
			x += gap + w
		k += 1
	if not cur.is_empty():
		widest = maxf(widest, (indent if not lines.is_empty() else 0.0) + x)
		lines.append(cur)
	return {"lines": lines, "w": ceilf(widest), "indent": indent}


static func _words_into(items: Array, kind: String, s: String, f: Font, p_px: int) -> void:
	var first: bool = true
	var spaces: String = " "
	var sp: float = _w(f, " ", p_px)
	for word: String in s.split(" "):
		if word == "":
			spaces += " "  # a double space ("Wake the Crane  (40 cubes)") is kept
			continue
		items.append([kind, word, _w(f, word, p_px), GAP if first else sp * spaces.length(), p_px, spaces])
		first = false
		spaces = " "


static func _put(line: Array, it: Array, s: String, x: float, f: Font) -> void:
	line.append([it[0], s, x, _w(f, s, int(it[4])), it[4]])


static func _w(f: Font, s: String, p_px: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, p_px).x


## The longest start of `s` (whole letters) no wider than `room`; "" when not even one fits.
static func _fit_chars(s: String, f: Font, p_px: int, room: float) -> String:
	var n: int = 0
	while n < s.length() and _w(f, s.left(n + 1), p_px) <= room:
		n += 1
	return s.left(n)


# --- Parsing (pure) --------------------------------------------------------------------------

## The key at the start of a prompt line: the interact glyph on either device, then 2+ spaces.
static func lead_key(t: String) -> String:
	for pad: bool in [false, true]:
		var ev: InputEvent = Settings.prompt_binding("interact", pad)
		if ev == null:
			continue
		var g: String = PadGlyphs.event_name(ev) if pad else Settings.event_label(ev)
		if g != "" and t.begins_with(g + "  "):
			return g
	if t.begins_with("E  "):  # a raw "E   ..." line handed over as it is
		return "E"
	return ""


## Splits a prompt into parts, a dim flag and a reason; "id" names the prompt without its numbers
## (a cost or a % ticking is the same prompt).
static func parse(t: String, cost: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"parts": [], "dim": false, "reason": "", "id": ""}
	var s: String = t.strip_edges()
	if s == "":
		return out
	var need: String = TranslationServer.translate("  (need more)").strip_edges()
	if need != "" and s.ends_with(need):
		s = s.substr(0, s.length() - need.length()).strip_edges()
		out["dim"] = true
		out["reason"] = need.trim_prefix("(").trim_suffix(")")
	elif blocked(t):
		out["dim"] = true
	var parts: Array = []
	var lk: String = lead_key(s)
	if lk != "":
		parts.append(["glyph", "interact"])
		s = s.substr(lk.length()).strip_edges()
	parts.append_array(PromptLabel.parse(s, Settings.last_input_pad))
	var clean: Array = []
	for p: Array in parts:
		if p[0] == "text":
			var w: String = str(p[1]).strip_edges()
			if w != "":
				clean.append(["text", w])
		else:
			clean.append(p)
	out["parts"] = clean
	var id: String = ""
	for p: Array in clean:
		id += ("{%s}" % p[1]) if p[0] == "glyph" else str(p[1])
	var re := RegEx.create_from_string("[0-9]+")
	out["id"] = re.sub(id, "#", true) + ("!" if out["dim"] else "")
	if not cost.is_empty() and lk != "":
		out.parts = _priced(clean, cost)
	return out


## Keep the original localized label for input and accessibility. Replace
## only the full quote from this action. Never infer costs from numbers in
## directions, upgrade benefits or unrelated text.
static func _priced(parts: Array, cost: Dictionary) -> Array:
	var quote := Currencies.cost_text(cost)
	if quote.is_empty():
		return parts
	for i: int in parts.size():
		if parts[i][0] != "text":
			continue
		var line := str(parts[i][1])
		var at := line.rfind(quote)
		if at < 0:
			continue
		var left := line.left(at).strip_edges()
		var right := line.substr(at + quote.length()).strip_edges()
		for pair: String in ["()", "（）"]:
			if left.ends_with(pair[0]) and right.begins_with(pair[1]):
				left = left.trim_suffix(pair[0]).strip_edges()
				right = right.trim_prefix(pair[1]).strip_edges()
		var out := parts.slice(0, i)
		left = left.trim_suffix("·").strip_edges()
		if left != "":
			out.append(["text", left])
		var amounts := Currencies.fold(cost)
		for key: String in Currencies.IDS:
			var n := Currencies.price_units(float(amounts.get(key, 0.0)))
			if n > 0.0:
				out.append(["price", key, Currencies.exact_text(n)])
		if right != "":
			out.append(["text", right])
		out.append_array(parts.slice(i + 1))
		return out
	return parts


## Prompts whose key only explains why not yet (matched in the player's language).
static func blocked(t: String) -> bool:
	for fmt: String in [TranslationServer.translate("E   Ruined outpost · clear its hex first (%d%% / %d%%)")]:
		var pat: String = "^" + _escape(fmt).replace("%d", "[0-9]+").replace("%s", ".*").replace("%%", "%") + "$"
		var re := RegEx.create_from_string(pat)
		var body: String = t.strip_edges()
		var lk: String = lead_key(body)
		if lk != "" and lk != "E":
			body = "E" + body.substr(lk.length())
		if re.is_valid() and re.search(body) != null:
			return true
	return false


static func _escape(s: String) -> String:
	var out: String = ""
	for ch: String in s:
		out += ("\\" + ch) if ch in ".^$*+?()[]{}|\\/" else ch
	return out


# --- Running ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var t: String = text
	if DevHooks.has("prompt-demo"):
		var demo: String = DevHooks.get_s("prompt-demo", "")
		demo = demo if demo.length() > 2 else "E   pick up bale"  # a bare flag reads "1"
		t = "{interact}" + demo.substr(1) if demo.begins_with("E ") else demo
		if DevHooks.has("hud-pad") and Settings.last_input_pad and not _dev_pad_told:
			_dev_pad_told = true  # --hud-pad sets the flag only (ui/hotbar.gd): tell every prompt
			Settings.input_device_changed.emit(true)
	if t != _target or bill != _target_bill:
		_target = t
		_target_bill = bill.duplicate()
		var p: Dictionary = parse(t, _target_bill)
		var quote := Currencies.cost_text(_target_bill) if not _target_bill.is_empty() else ""
		accessibility_name = t.replace(quote, Currencies.cost_text(_target_bill, 1.0, true)) if quote != "" else ""
		_target_id = str(p["id"])
		if _target_id != "" and _target_id == str(shown.get("id", "")):
			_show(p)  # the same prompt: swap in place
	if not shown.is_empty() and (absf(avail_w() - _laid_limit) > 0.5 or draw_px() != _laid_px):
		_relayout()  # [hud2] the screen or the UI scale changed under it
	var a0: float = _alpha
	var b0: float = _box_w
	if _alpha <= 0.0:
		_swap()
	var want: bool = _target_id != "" and _target_id == str(shown.get("id", ""))
	if want:
		_alpha = move_toward(_alpha, 1.0, delta / FADE_IN_S)
	else:
		_alpha = move_toward(_alpha, 0.0, delta / FADE_OUT_S)
		if _alpha <= 0.0:
			_swap()
	if _box_w != _hold_w:
		_box_w = _hold_w if _box_w <= 0.0 else move_toward(_box_w, _hold_w, delta * 500.0)
	if _alpha != a0 or _box_w != b0:
		queue_redraw()


## Out of sight: let go of the old prompt and its width, take up the next (if any).
func _swap() -> void:
	if _target_id == str(shown.get("id", "")) and (not shown.is_empty() or _target_id == ""):
		return
	_hold_w = 0.0
	_box_w = 0.0
	custom_minimum_size.x = 0.0
	if _target_id != "":
		_show(parse(_target, _target_bill))
	else:
		shown = {}
		_specs = []
		_relayout()


func _show(p: Dictionary) -> void:
	shown = p
	_refresh_glyph()
	if _box_w <= 0.0:
		_box_w = _hold_w


## Width of what is shown now: badges, words and the reason, with their gaps; [hud2] the widest
## line when it wraps.
func content_width() -> float:
	return float(_lay.get("w", 0.0))


## [hud2] Lines the prompt shows now (1 unless it wraps).
func line_count() -> int:
	return maxi(1, (_lay.get("lines", []) as Array).size())


func _spec(i: int) -> Dictionary:
	if i < _specs.size() and _specs[i] is Dictionary:
		return _specs[i]
	var parts: Array = shown.get("parts", [])
	return PromptGlyph.spec_for(str(parts[i][1]), Settings.last_input_pad) if i < parts.size() else {}


func _draw() -> void:
	if press_painter.is_valid() and press_painter.call(self):
		return
	if _alpha <= 0.0 or shown.is_empty():
		return
	var f: Font = _font()
	var box: float = maxf(_box_w, content_width())
	var x0: float = roundf((size.x - box) * 0.5)
	var dpx: int = draw_px()
	var asc: float = f.get_ascent(dpx)
	var desc: float = f.get_descent(dpx)
	var lines: Array = _lay.get("lines", [])
	var lh: float = line_h()
	var top: float = (size.y - (lh * lines.size() + LINE_GAP * maxf(0.0, lines.size() - 1))) * 0.5
	var dim: bool = bool(shown.get("dim", false))
	var words: Color = Color(WORDS_DIM if dim else color, (WORDS_DIM.a if dim else color.a) * _alpha)
	var halo := Color(HudReadable.HALO, HudReadable.HALO.a * _alpha)
	var rc := Color(REASON, _alpha)
	for li: int in lines.size():
		var base: float = roundf(top + li * (lh + LINE_GAP) + lh * 0.5 + (asc - desc) * 0.5)  # this line's baseline
		var cap_mid: float = base - float(dpx) * PromptGlyph.CAP * 0.5
		for it: Array in lines[li]:
			var x: float = x0 + float(it[2])
			if it[0] == "glyph":
				var spec: Dictionary = _spec(int(it[1]))
				var bh: float = float(PromptGlyph.badge_h(dpx))
				var r := Rect2(Vector2(x, roundf(cap_mid - bh * 0.5)), Vector2(float(it[3]), bh))
				PromptGlyph.draw_badge(self, r, spec, Color(UITheme.CREAM, _alpha), PromptGlyph.inner_px(dpx), dim)
			elif it[0] == "price":
				var item: Array = it[1]
				var height := float(dpx) + 5.0
				var box_rect := Rect2(x, roundf(cap_mid - height * 0.5), float(it[3]), height)
				var ink := Color(0.02, 0.055, 0.075, 0.92 * _alpha)
				var rim := Color(CurrencyIcon.tint(item[1]), 0.5 * _alpha)
				draw_rect(box_rect, ink)
				draw_line(box_rect.position, Vector2(box_rect.end.x, box_rect.position.y), rim)
				var center := Vector2(x + 3.0 + dpx * 0.5, box_rect.get_center().y)
				CurrencyIcon.draw_token(self, item[1], center, dpx * 0.5, Color(CurrencyIcon.tint(item[1]), _alpha))
				draw_string(f, Vector2(x + dpx + 7.0, base), item[2], HORIZONTAL_ALIGNMENT_LEFT, -1, dpx, Color(color, _alpha))
			else:
				var s: String = str(it[1])
				var fpx: int = int(it[4])
				draw_string_outline(f, Vector2(x, base + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fpx, HudReadable.HALO_PX, halo)
				draw_string(f, Vector2(x, base), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fpx, rc if it[0] == "reason" else words)
