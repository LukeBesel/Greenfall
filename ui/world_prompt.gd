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
## Dev (shots): --prompt-demo[=TEXT] holds a prompt on screen ("E   pick up bale" by default; the E
## becomes the interact key of the device in use, add --hud-pad for the pad's).

const FADE_IN_S: float = 0.12
const FADE_OUT_S: float = 0.18
const GAP: float = 8.0
const WORDS_DIM := Color(0.9, 0.9, 0.87, 0.78)
const REASON := Color(0.95, 0.55, 0.5)

var px: int = 16
var color: Color = UITheme.CREAM
## What is drawn now: {"parts": [["glyph", action] | ["text", s]], "dim": bool, "reason": String, "id": String}.
var shown: Dictionary = {}
var _alpha: float = 0.0
var _target: String = ""
var _target_id: String = ""
var _hold_w: float = 0.0
var _box_w: float = 0.0
## One badge spec per part (null for words), for the device in use.
var _specs: Array = []
var _dev_pad_told: bool = false


static func make(p_px: int = 16, p_color: Color = UITheme.CREAM) -> WorldPrompt:
	var w := WorldPrompt.new()
	w.px = p_px
	w.color = p_color
	return w


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_text = true  # the Label's own letters take no width; the drawn prompt sets it
	add_theme_font_size_override("font_size", px)
	for c: String in ["font_color", "font_shadow_color", "font_outline_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))


func _ready() -> void:
	add_theme_font_size_override("font_size", px)
	Settings.input_device_changed.connect(_on_device)
	Settings.changed.connect(_refresh_glyph)
	_refresh_glyph()
	_fit_height()


## [a11y] The size the words are drawn at: `px` after the floor and Text size (DrawnText), as the
## Label's own size is (ReadableUI); the badge grows with it.
func draw_px() -> int:
	return DrawnText.px(px)


func _fit_height() -> void:
	var dpx: int = draw_px()
	custom_minimum_size.y = maxf(_font().get_height(dpx), float(PromptGlyph.badge_h(dpx)) + 2.0)


func _on_device(_pad: bool) -> void:
	_refresh_glyph()


## The badges follow the device in use and the bindings at once (no fade).
func _refresh_glyph() -> void:
	_fit_height()  # [a11y] a Text size change reaches the prompt's height too
	_specs = []
	for p: Array in shown.get("parts", []):
		_specs.append(PromptGlyph.spec_for(str(p[1]), Settings.last_input_pad) if p[0] == "glyph" else null)
	if not shown.is_empty():
		_hold_w = maxf(_hold_w, content_width())
		custom_minimum_size.x = _hold_w
	queue_redraw()


func _font() -> Font:
	return get_theme_font("font") if is_inside_tree() else ThemeDB.fallback_font


# --- Parsing (pure) --------------------------------------------------------------------------

## The key at the start of a prompt line: the interact glyph on either device, then 2+ spaces.
static func lead_key(t: String) -> String:
	for pad: bool in [false, true]:
		var ev: InputEvent = Settings.binding("interact", pad)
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
static func parse(t: String) -> Dictionary:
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
	return out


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
	if t != _target:
		_target = t
		var p: Dictionary = parse(t)
		_target_id = str(p["id"])
		if _target_id != "" and _target_id == str(shown.get("id", "")):
			_show(p)  # the same prompt: swap in place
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
		_show(parse(_target))
	else:
		shown = {}
		_specs = []


func _show(p: Dictionary) -> void:
	shown = p
	_refresh_glyph()
	if _box_w <= 0.0:
		_box_w = _hold_w


## Width of what is shown now: badges, words and the reason, with their gaps.
func content_width() -> float:
	var f: Font = _font()
	var dpx: int = draw_px()
	var w: float = 0.0
	var n: int = 0
	var parts: Array = shown.get("parts", [])
	for i: int in parts.size():
		var p: Array = parts[i]
		if p[0] == "glyph":
			w += PromptGlyph.badge_w(_spec(i), dpx)
		else:
			w += f.get_string_size(str(p[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, dpx).x
		n += 1
	if str(shown.get("reason", "")) != "":
		w += f.get_string_size(str(shown["reason"]), HORIZONTAL_ALIGNMENT_LEFT, -1, dpx - 2).x
		n += 1
	return ceilf(w + GAP * maxf(0.0, n - 1))


func _spec(i: int) -> Dictionary:
	if i < _specs.size() and _specs[i] is Dictionary:
		return _specs[i]
	var parts: Array = shown.get("parts", [])
	return PromptGlyph.spec_for(str(parts[i][1]), Settings.last_input_pad) if i < parts.size() else {}


func _draw() -> void:
	if _alpha <= 0.0 or shown.is_empty():
		return
	var f: Font = _font()
	var dpx: int = draw_px()
	var box: float = maxf(_box_w, content_width())
	var x: float = roundf((size.x - box) * 0.5)
	var asc: float = f.get_ascent(dpx)
	var desc: float = f.get_descent(dpx)
	var base: float = roundf(size.y * 0.5 + (asc - desc) * 0.5)  # baseline of a line centred in the label
	var cap_mid: float = base - float(dpx) * PromptGlyph.CAP * 0.5
	var dim: bool = bool(shown.get("dim", false))
	var words: Color = Color(WORDS_DIM if dim else color, (WORDS_DIM.a if dim else color.a) * _alpha)
	var halo := Color(HudReadable.HALO, HudReadable.HALO.a * _alpha)
	var parts: Array = shown.get("parts", [])
	for i: int in parts.size():
		var p: Array = parts[i]
		if p[0] == "glyph":
			var spec: Dictionary = _spec(i)
			var bw: float = PromptGlyph.badge_w(spec, dpx)
			var bh: float = float(PromptGlyph.badge_h(dpx))
			var r := Rect2(Vector2(x, roundf(cap_mid - bh * 0.5)), Vector2(bw, bh))
			PromptGlyph.draw_badge(self, r, spec, Color(UITheme.CREAM, _alpha), PromptGlyph.inner_px(dpx), dim)
			x += bw + GAP
		else:
			var s: String = str(p[1])
			draw_string_outline(f, Vector2(x, base + 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, dpx, HudReadable.HALO_PX, halo)
			draw_string(f, Vector2(x, base), s, HORIZONTAL_ALIGNMENT_LEFT, -1, dpx, words)
			x += f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, dpx).x + GAP
	var reason: String = str(shown.get("reason", ""))
	if reason != "":
		var rc := Color(REASON, _alpha)
		draw_string_outline(f, Vector2(x, base + 1.0), reason, HORIZONTAL_ALIGNMENT_LEFT, -1, dpx - 2, HudReadable.HALO_PX, halo)
		draw_string(f, Vector2(x, base), reason, HORIZONTAL_ALIGNMENT_LEFT, -1, dpx - 2, rc)
