class_name Subtitles
extends CanvasLayer
## [intro2] The one subtitle line for the whole game: WREN, story narration
## and cinematic captions all go through here.
## Rules (owner playtest #1: "way too fast", "multiple lines at once", "words glitching"):
##   - ONE line on screen at a time, bottom centre, on a soft dark pill with a shadow.
##   - Readable text never scrambles while it is up: it fades in with a light glitch (a quick
##     chromatic flicker and a 1-2 frame scramble that resolves within ~150 ms), then stays clean.
##   - Story-redacted text glitches HEAVILY, but only the marked spans: wrap them in
##     [glitch]...[/glitch] (or write [REDACTED] / ████), and the rest of the line stays clean.
##   - Each line stays fully visible for duration_for(text) = 55 ms per character + 1.2 s
##     (at least 2.5 s; Chinese and Japanese 120 ms per character), then fades, then a short gap
##     before the next one. That is never faster than about 15 characters a second.
##   - Long lines are split at sentence (then clause) boundaries into chunks of at most 80
##     characters (30 CJK); [a11y] a chunk longer than one subtitle line (42, CJK 16) shows on two
##     balanced lines (wrap_two), the way broadcast subtitles do.
## [a11y] Settings: size presets (Small..Extra large, times Text size), the backing band (none,
## soft, solid), speech on/off (the speaker's name shows on every WREN line). Reduced motion: no
## flicker, jitter or scramble; redacted words show as a steady block.
## Lines queue; show_now() replaces whatever is up (cinematics that own their pacing).
## While the HUD is hidden (cinematics, letterbox) the line drops into the bottom letterbox bar and
## draws above the cinematic overlays; during play it sits just above the hotbar.

signal line_done(speaker: String)

const MS_PER_CHAR: float = 0.055
const BASE_S: float = 1.2
const MIN_S: float = 2.5
const FADE_S: float = 0.3
const GAP_S: float = 0.45
const MAX_CHARS: int = 80
const MAX_CHARS_CJK: int = 30
## [a11y] Reading time per character in Chinese and Japanese (each carries more than a Latin one).
const MS_PER_CHAR_CJK: float = 0.12
## [a11y] Longest subtitle line before the chunk wraps onto two (BBC / Xbox guidance: about 40).
const LINE_CHARS: int = 42
const LINE_CHARS_CJK: int = 16
## [a11y] Font sizes per Settings.SubtitleSize: [speaker name, text] in px at interface scale 1
## (the canvas is 1280x720, so Medium's 19 px is 28 px on a 1080p screen), before Text size.
const SIZE_PRESETS: Array = [[12, 16], [12, 19], [15, 25], [18, 31]]
## [a11y] Backing band opacity per Settings.SubtitleBacking. Soft keeps CREAM text at 4.5:1 or more
## even over a white sky (tests/test_contrast.gd); none leans on a heavier outline instead.
const BACKING_ALPHA: Array[float] = [0.0, 0.68, 0.92]
const MAX_QUEUE: int = 8
## [onboard2] Owner: "I can't read two lines at once." This bar is THE message line: speech
## (WREN, intro) and every toast (rewards, sightings, goals, unlocks, hints, achievements,
## "now playing") share it, one line at a time, each held its reading time. Priorities: speech 3,
## story 2, goal/level/hint/achievement 1, info 0, low (sightings, now playing) -1. Higher goes
## first (never cutting off the line on screen); a queued line with the same wording but other
## numbers is replaced by the newer one ("+12 cubes" then "+15 cubes" shows once); low-value lines
## that waited too long are dropped; speech and story are never dropped.
const TOAST_MAX_QUEUE: int = 6
const STALE_S: Dictionary = {1: 45.0, 0: 20.0, -1: 12.0}  # [v4calm] was {0: 25, -1: 40}; [guide] a hint or "goal done" line held back 45 s by the pace is stale too
const TOAST_KINDS: Dictionary = {
	"story": {"prio": 2, "col": Color(1.0, 0.86, 0.6)},
	"goal": {"prio": 1, "col": Color(0.7, 0.93, 1.0)},
	"level": {"prio": 1, "col": Color(0.72, 1.0, 0.85)},
	"hint": {"prio": 1, "col": Color(0.78, 1.0, 0.78)},
	"achievement": {"prio": 1, "col": Color(1.0, 0.82, 0.45)},
	"info": {"prio": 0, "col": Color(0.95, 0.94, 0.9)},
	"low": {"prio": -1, "col": Color(0.88, 0.88, 0.85)},
	"reward": {"prio": -1, "col": Color(0.88, 0.88, 0.85)},  # [v4calm] cut (CUT_KINDS)
	"tip": {"prio": 1, "col": Color(0.78, 1.0, 0.78)},  # [v4calm] same as hint
}

const SPEAKERS: Dictionary = {
	"": {"tag": "", "tag_col": Color(1, 1, 1), "col": Color(0.95, 0.94, 0.9)},
	"wren": {"tag": "WREN", "tag_col": Color(0.5, 0.86, 1.0), "col": Color(0.93, 0.96, 1.0)},
}

## The live instance (the game world's). Story code without a reference uses Subtitles.say().
static var current: Subtitles
## Cinematics that want the low placement even with the HUD up (refcount).
static var _forced_low: int = 0

var world: Node
## Seconds each chunk was actually fully visible (dev check: --intro prints the tightest margin).
var shown_log: Array[Dictionary] = []

var _root: Control
var _hush_s: float = 0.0  # [v7look] hush()
var _mc: MarginContainer
var _pill: PanelContainer
var _tag: Label
var _label: Label
var _queue: Array[Dictionary] = []
var _cur: Dictionary = {}
var _phase: int = 0  # 0 idle, 1 fade in, 2 hold, 3 fade out, 4 gap
var _pt: float = 0.0
var _hold: float = 0.0
var _beeps_left: int = 0  # [main] robot beep-talk under spoken lines (no human voice-over)
var _beep_t: float = 0.0
var _beep_pitch: float = 1.0
var _low: float = -1.0
var _chars: String = ""
var _mask: Array = []
var _heavy: bool = false
var _app_t: float = 0.0
var _noise_t: float = 0.0
var _col: Color = Color.WHITE
var _dirty: bool = false
var _clock: float = 0.0  # [onboard2] for stale toasts
var _speech_hidden: bool = false
var _calm_drawn: bool = false  # [a11y] reduced motion: the line is drawn once, still
var _factor_applied: float = 1.0


# --- Timing rule (pure, tested) ---------------------------------------------------------

## [v4calm] Owner item 49 ("far too many messages"): toast kinds that never reach the screen.
## reward = stat and reward chatter (parts found, hex level-ups, new looks, event payouts),
## achievement / level / low = unlocks the menus already show. Story beats, goals, how-to hints and
## warnings (info) still show, one at a time.
const CUT_KINDS: Array[String] = ["reward", "achievement", "level", "low"]
## [v4calm] Breathing room between two messages on the bar when a toast is involved.
const TOAST_GAP_S: float = 2.0
## [v4calm] Messages cut so far (dev: the clarity log's summary).
static var cut_count: int = 0
## [g8film] While a story film that plays in the live world owns the bar (story/verdance_ending.gd),
## toasts are kept and shown when it is over: an achievement line sat in the film's subtitle place.
static var film_holds_toasts: bool = false
var _held_toasts: Array = []


## A film takes the bar (true) or gives it back (false). Taking it also lifts off the toasts that are
## already waiting or showing: they came up in the film's subtitle place as soon as the bar was free.
static func film_hold(on: bool) -> void:
	film_holds_toasts = on
	var bar: Subtitles = current
	if not on or bar == null or not is_instance_valid(bar):
		return
	var keep: Array[Dictionary] = []
	for q: Dictionary in bar._queue:
		if str(q.get("speaker", "")).begins_with("toast:"):
			bar._held_toasts.append([str(q["text"]), str(q["speaker"]).trim_prefix("toast:")])
		else:
			keep.append(q)
	bar._queue = keep
	if str(bar._cur.get("speaker", "")).begins_with("toast:") and bar._phase in [1, 2, 3]:
		bar._held_toasts.push_front([str(bar._cur["text"]), str(bar._cur["speaker"]).trim_prefix("toast:")])
		bar.show_now("")


## Shows the toasts a film held back (called every frame; nothing to do while one plays).
func _flush_held_toasts() -> void:
	if film_holds_toasts or _held_toasts.is_empty():
		return
	var held: Array = _held_toasts.duplicate()
	_held_toasts.clear()
	for h: Array in held:
		queue_toast(str(h[0]), str(h[1]))


## [v4calm] True when a toast is cut (never shown). Same kind mapping as queue_toast.
## [guide] Also a how-to hint before the first robot is built: until then the card is the one
## teacher (a play-tester got "A robot part is buried nearby..." under the card "Buy an upgrade"
## in the first minute, and two keys taught inside 20 s at minute 7).
static func cut(text: String, kind: String) -> bool:
	var k: String = toast_kind(text, kind)
	return k in CUT_KINDS or (k in HINT_KINDS and hints_wait())


## [guide] Hints (kinds "hint" and "tip") and the pace of the bar in play.
const HINT_KINDS: Array[String] = ["hint", "tip"]
## One new message starts at a time, and no more than PACE_MAX of them inside PACE_WINDOW_S (the
## clarity log calls four in thirty seconds a burst); one new hint per HINT_GAP_S. A message is a
## toast or one whole spoken line (its later parts ride along). Film and intro lines are not paced.
const PACE_WINDOW_S: float = 32.0  # the log counts 30 s of play time; the bar's clock rests while a title hushes it
const PACE_MAX: int = 3
const HINT_GAP_S: float = 20.0
const PACED_SPEAKERS: Array[String] = ["wren"]
var starts_total: int = 0      # messages that started on the bar (the clarity log's burst count reads it)
var _starts: Array[float] = []  # the bar's clock at each start inside the window
var _last_hint: float = -1000.0


## [guide] True until the first robot is built.
static func hints_wait() -> bool:
	return int(GameState.stats.get("robots_built", 0)) <= 0


## [guide] True when queue item `q` begins a message (not a later part of one).
static func is_start(q: Dictionary) -> bool:
	if str(q.get("speaker", "")).begins_with("toast:"):
		return not later_part(str(q.get("key", "")))
	return bool(q.get("first", true))


## [guide] A toast's later parts carry the key "<merge key>#<n>" (queue_toast); merge keys themselves
## hold "#" where numbers stood, so only a trailing "#<digits>" marks a later part.
static func later_part(key: String) -> bool:
	var at: int = key.rfind("#")
	return at >= 0 and at < key.length() - 1 and key.substr(at + 1).is_valid_int()


## [guide] True when `q` is held to the pace (a toast or WREN in play; never the film's lines).
static func is_paced(q: Dictionary) -> bool:
	var spk: String = str(q.get("speaker", ""))
	return spk.begins_with("toast:") or spk in PACED_SPEAKERS


## [guide] Seconds the bar must still wait before `q` may start (0 = now): the window holds PACE_MAX
## starts already, or `q` is a hint and the last hint started under HINT_GAP_S ago.
static func pace_wait(q: Dictionary, starts: Array[float], last_hint: float, now: float) -> float:
	if not is_paced(q) or not is_start(q):
		return 0.0
	var wait: float = 0.0
	var inside: Array[float] = []
	for t: float in starts:
		if now - t < PACE_WINDOW_S:
			inside.append(t)
	if inside.size() >= PACE_MAX:
		wait = inside[inside.size() - PACE_MAX] + PACE_WINDOW_S - now
	if str(q.get("speaker", "")).substr(6) in HINT_KINDS:
		wait = maxf(wait, last_hint + HINT_GAP_S - now)
	return maxf(wait, 0.0)


## [v4calm] Seconds of empty bar after a line before the next one: a short beat between spoken
## lines, a longer one whenever a toast is the one leaving or the one coming.
static func gap_after(speaker: String, next_is_toast: bool) -> float:
	return TOAST_GAP_S if speaker.begins_with("toast:") or next_is_toast else GAP_S


func _next_is_toast() -> bool:
	return not _queue.is_empty() and int(_queue[0].get("prio", 3)) < 3


## [v4calm] Owner item 50: the soft chirp under a WREN line (dB).
const CHIRP_DB: float = -22.0


## [v4calm] Beeps under a spoken chunk: one soft chirp on the first chunk of a WREN line, else none.
static func beeps_for(speaker: String, first_chunk: bool) -> int:
	return 1 if speaker == "wren" and first_chunk else 0


## Seconds a line (or chunk) stays fully visible.
static func duration_for(text: String) -> float:
	var p: String = plain(text)
	return maxf(MIN_S, p.length() * (MS_PER_CHAR_CJK if _is_cjk(p) else MS_PER_CHAR) + BASE_S)


## [a11y] A chunk longer than one subtitle line on two balanced lines: the break goes at the space
## nearest the middle, a little earlier or later to land after a comma or full stop. CJK text breaks
## near the middle, after its punctuation where there is some. Pure (tested); "\n" marks the break.
static func wrap_two(text: String) -> String:
	if text.contains("\n"):
		return text
	var cjk: bool = _is_cjk(text)
	var n: int = text.length()
	if n <= (LINE_CHARS_CJK if cjk else LINE_CHARS):
		return text
	@warning_ignore("integer_division")
	var mid: int = n / 2
	var best: int = -1
	var best_score: float = INF
	for i: int in range(1, n - 1):
		var at_space: bool = text[i] == " "
		if not cjk and not at_space:
			continue
		var score: float = absf(i - mid)
		var prev: String = text[i - 1]
		if prev in [",", ".", ";", ":", "!", "?", "—", "、", "，", "。", "！", "？"]:
			score -= 6.0 if not cjk else 3.0
		if score < best_score:
			best_score = score
			best = i
	if best <= 0:
		return text
	if cjk and text[best] != " ":
		return text.substr(0, best) + "\n" + text.substr(best)
	return text.substr(0, best) + "\n" + text.substr(best + 1)


## [a11y] [speaker name, text] font sizes for the current Subtitle size and Text size.
static func font_sizes() -> Array[int]:
	var p: Array = SIZE_PRESETS[clampi(Settings.subtitle_size, 0, SIZE_PRESETS.size() - 1)]
	var f: float = Settings.text_factor()
	return [ReadableUI.size_for(int(p[0]), Settings.MIN_FONT_PX, f), ReadableUI.size_for(int(p[1]), Settings.MIN_FONT_PX, f)]


## [a11y] The backing band for a Settings.SubtitleBacking level (also the Settings preview's).
static func backing_style(level: int) -> StyleBoxFlat:
	var a: float = BACKING_ALPHA[clampi(level, 0, BACKING_ALPHA.size() - 1)]
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.025, 0.035, a)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35 * a / 0.68 if a > 0.0 else 0.0)
	sb.shadow_size = 10 if a > 0.0 else 0
	sb.shadow_offset = Vector2(0, 2)
	return sb


## [a11y] Text halo for a backing level: with no band the outline does the work.
static func style_text(l: Label, level: int) -> void:
	var none: bool = level <= 0
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9 if none else 0.6))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 9 if none else 4)


const GLITCH_OPEN := "[glitch]"
const GLITCH_CLOSE := "[/glitch]"
const NOISE: String = "#%&$@/\\|=+*<>01▒░▓"


## The text without glitch markup (what the reader reads; what timing counts).
static func plain(text: String) -> String:
	return text.replace(GLITCH_OPEN, "").replace(GLITCH_CLOSE, "")


## Splits marked-up text into its plain characters and a per-character "heavy glitch" mask.
## [REDACTED] and █ runs are always heavy.
static func glitch_mask(text: String) -> Array:
	var chars: String = ""
	var mask: Array[bool] = []
	var on: bool = false
	var i: int = 0
	while i < text.length():
		if text.substr(i, GLITCH_OPEN.length()) == GLITCH_OPEN:
			on = true
			i += GLITCH_OPEN.length()
			continue
		if text.substr(i, GLITCH_CLOSE.length()) == GLITCH_CLOSE:
			on = false
			i += GLITCH_CLOSE.length()
			continue
		chars += text[i]
		mask.append(on or text[i] == "█")
		i += 1
	var at: int = chars.find("[REDACTED]")
	while at >= 0:
		for k: int in 10:
			mask[at + k] = true
		at = chars.find("[REDACTED]", at + 1)
	return [chars, mask]


## Balances glitch tags across chunks (a span cut by a chunk break carries on in the next).
static func _balance(parts: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var open: bool = false
	for p: String in parts:
		var q: String = (GLITCH_OPEN + p) if open else p
		var o: int = q.rfind(GLITCH_OPEN)
		var c: int = q.rfind(GLITCH_CLOSE)
		open = o >= 0 and o > c
		out.append(q + GLITCH_CLOSE if open else q)
	return out


## Total screen time of a queued line: every chunk's hold plus its fades and the gaps.
static func total_time(text: String) -> float:
	var t: float = 0.0
	for c: String in chunks(text):
		t += duration_for(c) + FADE_S * 2.0 + GAP_S
	return t


static func _is_cjk(text: String) -> bool:
	for i: int in mini(text.length(), 12):
		if text.unicode_at(i) >= 0x2E80:
			return true
	return false


## The longest chunk chunks() produces for this text's script.
static func max_chars_for(text: String) -> int:
	return MAX_CHARS_CJK if _is_cjk(text) else MAX_CHARS


## Splits a line into chunks that each fit on one subtitle line: whole sentences where possible,
## then clauses (commas, dashes), then words.
static func chunks(text: String) -> PackedStringArray:
	text = text.strip_edges().replace("\n", " ")
	var out := PackedStringArray()
	if text == "":
		return out
	var cjk: bool = _is_cjk(text)
	var limit: int = max_chars_for(text)
	if plain(text).length() <= limit:
		out.append(text)
		return out
	var sentences: PackedStringArray = _split_after(text, ["。", "！", "？", ". ", "! ", "? ", "… "])
	var cur: String = ""
	for s: String in sentences:
		var cand: String = s if cur == "" else cur + ("" if cjk else " ") + s
		if plain(cand).length() <= limit:
			cur = cand
			continue
		if cur != "":
			out.append(cur)
		cur = ""
		if plain(s).length() <= limit:
			cur = s
		else:
			out.append_array(_split_long(s, limit))
	if cur != "":
		out.append(cur)
	return _balance(out)


## Splits after any of the separators (kept on the left piece, surrounding spaces dropped).
static func _split_after(text: String, seps: Array) -> PackedStringArray:
	var out := PackedStringArray()
	var start: int = 0
	var i: int = 0
	while i < text.length():
		var hit: String = ""
		for s: String in seps:
			if text.substr(i, s.length()) == s:
				hit = s
				break
		if hit != "":
			var piece: String = text.substr(start, i + hit.length() - start).strip_edges()
			if piece != "":
				out.append(piece)
			i += hit.length()
			start = i
		else:
			i += 1
	var rest: String = text.substr(start).strip_edges()
	if rest != "":
		out.append(rest)
	return out


## A sentence too long for one line: break at the clause mark nearest the middle, else a space.
static func _split_long(s: String, limit: int) -> PackedStringArray:
	var out := PackedStringArray()
	if plain(s).length() <= limit:
		out.append(s)
		return out
	@warning_ignore("integer_division")
	var mid: int = s.length() / 2
	var best: int = -1
	for mark: String in [", ", "; ", " — ", "— ", ": ", "、", "，"]:
		var from: int = 0
		while true:
			var at: int = s.find(mark, from)
			if at < 0:
				break
			var cut: int = at + mark.length()
			if best < 0 or absi(cut - mid) < absi(best - mid):
				best = cut
			from = at + 1
	if best <= 0 or best >= s.length() or absf(best - mid) > s.length() * 0.3:
		best = s.rfind(" ", mini(mid + 4, s.length() - 1))
		if best <= 0:
			best = mid  # no spaces (CJK): cut in the middle
	var a: String = s.substr(0, best).strip_edges()
	var b: String = s.substr(best).strip_edges()
	if a == "" or b == "":
		a = s.substr(0, mid)
		b = s.substr(mid)
	out.append_array(_split_long(a, limit))
	out.append_array(_split_long(b, limit))
	return out


# --- Static helpers for story code -------------------------------------------------------

## Queue a line on the live subtitle bar (no-op if there is none). speaker: "", wren.
static func say(text: String, speaker: String = "") -> void:
	if current and is_instance_valid(current):
		current.queue_line(text, speaker)


## [onboard2] Post a toast on the message line (kinds: TOAST_KINDS). Returns false if there is no bar.
static func post(text: String, kind: String = "info") -> bool:
	if current and is_instance_valid(current):
		current.queue_toast(text, kind)
		return true
	return false


## Keep the low (letterbox) placement even while the HUD is visible.
static func force_low(on: bool) -> void:
	_forced_low = maxi(0, _forced_low + (1 if on else -1))


# --- Node ------------------------------------------------------------------------------

func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	layer = 6
	EventBus.ui_modal_changed.connect(_on_modal)
	if world == null:
		world = get_parent()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_theme()
	add_child(_root)
	_mc = MarginContainer.new()  # [v6screens] placed by _place() every frame (keeps off Lumi and the goal card)
	_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_mc)
	_pill = PanelContainer.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mc.add_child(_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(row)
	_tag = UITheme.label("", 12, Color(0.5, 0.86, 1.0))
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tag.set_meta(&"a11y_text_fixed", true)  # [a11y] sized here: preset x Text size (font_sizes)
	row.add_child(_tag)
	_label = UITheme.label("", 19, Color(0.95, 0.94, 0.9))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_meta(&"a11y_text_fixed", true)
	row.add_child(_label)
	_pill.modulate.a = 0.0
	_pill.visible = false
	_apply_settings()
	Settings.changed.connect(_apply_settings)


## Subtitle settings: on/off, size (x Text size), the backing band.
## [g7] True while a screen that stops the game is open (the pause menu, Glim's panel, the Locker,
## Keepsakes, the radio list): a WREN line or a toast frozen mid-sentence showed beside or behind
## it. The bar hides for that time; the line is where it was when the screen closes. Screens that
## keep the game running (the map, the rocket list) keep the bar: lines are spoken over them.
var _under_screen: bool = false


## The workbench / Locker frame hides the layers under it (HoloFrame.hide_hud) by `visible`: a
## settings change must not bring the bar back under it.
func _hidden_by_frame() -> bool:
	return not visible and is_inside_tree() and get_tree().current_scene != null and get_tree().current_scene.has_method("any_modal_open") and bool(get_tree().current_scene.call("any_modal_open"))


func _on_modal(open: bool) -> void:
	_check_under_screen.call_deferred(open)  # the screen pauses the tree in the same call that tells us


func _check_under_screen(open: bool) -> void:
	var was: bool = _under_screen
	_under_screen = open and is_inside_tree() and get_tree().paused
	if _under_screen:
		visible = false
	elif was:
		visible = true  # only what this hid comes back: the workbench hides this layer itself (HoloFrame.hide_hud)


func _apply_settings() -> void:
	if not _under_screen and not _hidden_by_frame():
		visible = true  # [onboard2] toasts share this bar; the subtitle setting hides speech lines only
	_factor_applied = Settings.text_factor()
	var sz: Array[int] = font_sizes()
	_tag.add_theme_font_size_override("font_size", sz[0])
	_label.add_theme_font_size_override("font_size", sz[1])
	_pill.add_theme_stylebox_override("panel", backing_style(Settings.subtitle_backing))
	style_text(_label, Settings.subtitle_backing)
	style_text(_tag, Settings.subtitle_backing)
	_fit_width()


## [a11y] A line still too wide for the screen (huge text at a big interface scale) wraps inside
## 86% of the screen width instead of running off it.
func _fit_width() -> void:
	if _label == null or _root == null:
		return
	var view_w: float = _root.get_rect().size.x
	if view_w <= 0.0:
		return
	var room: float = view_w * 0.86 - 44.0 - (_tag.get_combined_minimum_size().x + 12.0 if _tag.visible else 0.0)
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size.x = 0.0
	if _label.get_minimum_size().x > room and room > 80.0:
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.custom_minimum_size.x = room


## Queue a line. Long lines become several one-line chunks shown back to back.
func queue_line(text: String, speaker: String = "") -> void:
	text = tr(text) if text != "" else text  # [l10n] raw data lines (formatted ones arrive translated)
	if text.strip_edges() == "":
		return
	var cs: PackedStringArray = chunks(text)
	var items: Array[Dictionary] = []
	for i: int in cs.size():
		items.append({"text": cs[i], "speaker": speaker, "first": i == 0, "last": i == cs.size() - 1, "prio": 3, "t": _clock})
	_enqueue(items)
	var speech: int = 0
	for q: Dictionary in _queue:
		speech += 1 if int(q["prio"]) >= 3 else 0
	# [clarity] Too much speech waiting: a whole later line goes (never a part of one, and never the
	# line that is next: it dropped the oldest, so the first line of a moment could vanish).
	while speech > MAX_QUEUE:
		var from: int = -1
		var seen_first: bool = false
		for k: int in _queue.size():
			if int(_queue[k]["prio"]) < 3:
				continue
			if bool(_queue[k].get("first", true)):
				if seen_first:
					from = k
					break
				seen_first = true
		if from < 0:
			break
		_queue.remove_at(from)
		speech -= 1
		while from < _queue.size() and int(_queue[from]["prio"]) >= 3 and not bool(_queue[from].get("first", true)):
			_queue.remove_at(from)
			speech -= 1
	if _phase == 0 or _phase == 5:
		_next()


## [onboard2] A toast on the message line (see TOAST_KINDS).
func queue_toast(text: String, kind: String = "info") -> void:
	if film_holds_toasts:  # [g8film] the ending film has the bar: the toast waits for its end
		_held_toasts.append([text, kind])
		return
	text = tr(text) if text != "" else text
	if text.strip_edges() == "":
		return
	kind = toast_kind(text, kind)
	if kind in CUT_KINDS:  # [v4calm] item 49
		cut_count += 1
		return
	var prio: int = int((TOAST_KINDS[kind] as Dictionary)["prio"])
	if current_text() == text or (_phase == 4 and str(_cur.get("text", "")) == text):
		return  # the same line is up right now
	var key: String = merge_key(text)
	for q: Dictionary in _queue:
		if q.has("key") and str(q["key"]) == key:
			q["text"] = text  # the newer numbers win; one line instead of several
			q["t"] = _clock
			return
	var cs: PackedStringArray = chunks(text)
	var items: Array[Dictionary] = []
	for i: int in cs.size():
		items.append({"text": cs[i], "speaker": "toast:" + kind, "last": i == cs.size() - 1, "prio": prio, "t": _clock, "key": key if i == 0 else key + "#%d" % i})
	_enqueue(items)
	# Too many toasts waiting: the lowest-value, oldest go (story is kept).
	var n: int = 0
	for q: Dictionary in _queue:
		n += 1 if int(q["prio"]) < 3 else 0
	while n > TOAST_MAX_QUEUE:
		var worst: int = -1
		for k: int in _queue.size():
			var pk: int = int(_queue[k]["prio"])
			if pk < 2 and (worst < 0 or pk < int(_queue[worst]["prio"])):
				worst = k
		if worst < 0:
			break
		_queue.remove_at(worst)
		n -= 1
	if _phase == 0 or _phase == 5:
		_next()


## Kind from the text when the caller only said "info" (achievements, sightings).
static func toast_kind(text: String, kind: String) -> String:
	if kind in ["info", "story", "hint"]:  # [v4calm] achievements arrive as "story"
		if text.begins_with("Achievement") or text.begins_with(TranslationServer.translate("Achievement: %s. %s").get_slice("%", 0)):
			return "achievement"
		if text.begins_with(TranslationServer.translate("New sighting: %s. It's in the Codex now.").get_slice("%", 0)) or text.begins_with("New sighting"):
			return "low"
	return kind if TOAST_KINDS.has(kind) else "info"


## The wording without its numbers: "+12 cubes" and "+15 cubes" merge.
static func merge_key(text: String) -> String:
	var re := RegEx.create_from_string("[0-9][0-9.,]*[KMBTkmbt%]?")
	return re.sub(text, "#", true)


## Inserts after everything of the same or higher priority (stable), never before the line on screen.
func _enqueue(items: Array[Dictionary]) -> void:
	if items.is_empty():
		return
	var prio: int = int(items[0]["prio"])
	var at: int = _queue.size()
	for k: int in _queue.size():
		if int(_queue[k]["prio"]) < prio:
			at = k
			break
	for i: int in items.size():
		_queue.insert(at + i, items[i])


## WREN's signal (stage was the old glitch level; every line is shown clean now).
func show_line(text: String, _stage: int = 2) -> void:
	queue_line(text, "wren")


## Drop the queued speech and show this line now (replaces whatever is up). "" just clears.
## [onboard2] Queued toasts are kept: nothing important is lost.
func show_now(text: String, speaker: String = "") -> void:
	_queue = _queue.filter(func(q: Dictionary) -> bool: return int(q["prio"]) < 3)
	if _phase == 2 and not _cur.is_empty():
		_log_shown()
	_cur = {}
	_phase = 0
	_beeps_left = 0
	_pill.modulate.a = 0.0
	_pill.visible = false
	if text != "":
		queue_line(text, speaker)


## [v6screens] The pill on screen (the layout audit measures it).
## [v7look] Hides the bar for `s` seconds; the line in it pauses and resumes after (0 releases now).
func hush(s: float) -> void:
	_hush_s = s


## [v7look] Whether the bar is hushed (tools/ui_audit_run.gd).
func hushed() -> bool:
	return _hush_s > 0.0 or _root.modulate.a < 0.05


func pill() -> Control:
	return _pill


func clear() -> void:
	show_now("")


## Anything showing or queued (for one speaker, or "*" for any).
func is_busy(speaker: String = "*") -> bool:
	if speaker == "*":  # [onboard2] speech only: toasts on the bar never hold up a cutscene
		if not _cur.is_empty() and int(_cur.get("prio", 3)) >= 3 and _phase in [1, 2, 3]:
			return true
		return _queue.any(func(q: Dictionary) -> bool: return int(q["prio"]) >= 3)
	if not _cur.is_empty() and str(_cur.get("speaker", "")) == speaker and _phase in [1, 2, 3]:
		return true
	for q: Dictionary in _queue:
		if str(q["speaker"]) == speaker:
			return true
	return false


## The text on screen ("" when nothing is).
func current_text() -> String:
	return str(_cur.get("text", "")) if _phase in [1, 2, 3] else ""


func _next() -> void:
	if _queue.is_empty():
		_phase = 0
		_cur = {}
		_pill.visible = false
		return
	var head: Dictionary = _queue[0]
	if int(head.get("prio", 3)) < 2 and STALE_S.has(int(head["prio"])) and _clock - float(head.get("t", _clock)) > float(STALE_S[int(head["prio"])]):
		_queue.pop_front()
		_next()  # waited too long; it no longer matters
		return
	if not _is_low() and pace_wait(head, _starts, _last_hint, _clock) > 0.0:  # [guide] one new thing at a time
		_phase = 5
		_cur = {}
		_pill.visible = false
		return
	_cur = _queue.pop_front()
	var spk: String = str(_cur["speaker"])
	if is_start(_cur) and is_paced(_cur):
		starts_total += 1
		_starts.append(_clock)
		while not _starts.is_empty() and _clock - _starts[0] > PACE_WINDOW_S:
			_starts.pop_front()
		if spk.substr(6) in HINT_KINDS:
			_last_hint = _clock
	var sp: Dictionary = SPEAKERS.get(spk, SPEAKERS[""])
	if spk.begins_with("toast:"):
		sp = {"tag": "", "tag_col": Color.WHITE, "col": (TOAST_KINDS.get(spk.substr(6), TOAST_KINDS["info"]) as Dictionary)["col"]}
	_tag.text = tr(str(sp["tag"])) if str(sp["tag"]) != "" else ""
	_tag.visible = _tag.text != ""
	_tag.add_theme_color_override("font_color", sp["tag_col"])
	_col = sp["col"]
	_label.add_theme_color_override("font_color", _col)
	_lumi_t = 0.0  # [hud2] Lumi's feet measured now, not up to LUMI_EVERY_S ago (another screen size)
	_measure_feet(_root.get_rect(), 0.0)
	var gm: Array = glitch_mask(str(_cur["text"]))
	_chars = gm[0]
	_mask = gm[1]
	_choose_lines()
	_heavy = _mask.has(true)
	_calm_drawn = false
	_bottom_y = -1.0  # [a11y] a new line fades in where it belongs (no glide across the prompt from the last spot)
	_app_t = 0.0
	_noise_t = 0.0
	_hold = duration_for(_chars)
	_phase = 1
	_pt = 0.0
	# Speech with subtitles switched off still runs its timing (cutscenes wait on it), unseen.
	_speech_hidden = not spk.begins_with("toast:") and not Settings.subtitles_enabled
	_pill.visible = not _speech_hidden
	_pill.modulate.a = 0.0
	if not _speech_hidden and not spk.begins_with("toast:"):
		Audio.duck(_hold + FADE_S * 2.0)  # [sound] music dips under the line
		# [v4calm] owner item 50: no beep-talk. One soft chirp at the start of a WREN line, none for narration
		_beeps_left = beeps_for(str(_cur["speaker"]), bool(_cur.get("first", true)))
		_beep_t = 0.0
		_beep_pitch = 1.2


## [a11y] Two balanced lines past LINE_CHARS; one line instead when the taller pill would not fit
## between Lumi's feet and the HUD in play (never covering her or the prompt wins over line length).
func _choose_lines() -> void:
	var wrapped: String = wrap_two(_chars)
	_label.text = wrapped
	_fit_width()
	if wrapped != _chars and not _is_low() and not _fits_play():
		_label.text = _chars
		_fit_width()
		if _label.autowrap_mode == TextServer.AUTOWRAP_OFF and _fits_play():
			return  # one line it is (_chars and _mask stay as they are)
		_label.text = wrapped
		_fit_width()
	if wrapped.length() > _chars.length():  # CJK: a break was inserted, not swapped for a space
		_mask.insert(wrapped.find("\n"), false)
	_chars = wrapped


## [a11y] Whether the pill as it is now fits above the HUD without reaching Lumi's feet.
func _fits_play() -> bool:
	var view: Rect2 = _root.get_rect()
	if view.size.y <= 0.0:
		return true
	var h: float = _mc.get_combined_minimum_size().y
	var feet: float = _feet_y if _feet_y >= 0.0 else view.size.y * FEET_FALLBACK
	return minf(view.size.y - PLAY_BOTTOM, _prompt_top() - 6.0) - h >= feet + FEET_GAP


## Purposeful glitches. Readable words: a light flicker and scramble on appearance only (~150 ms).
## Marked spans ([glitch], [REDACTED], █): heavy, continuous scramble.
## [a11y] Reduced motion: none of it; redacted words show once as a steady block (calm_text).
func _glitch(_delta: float) -> void:
	if Settings.reduced_motion:
		if not _calm_drawn:
			_calm_drawn = true
			_label.text = calm_text(_chars, _mask)
			_label.add_theme_color_override("font_color", _col)
			offset = Vector2.ZERO
			_dirty = false
		return
	# [g7] The line is always whole words (docs/ART_DIRECTION.md 7 and 9): scrambled glyphs such as
	# "Rocket piece: Se%d Stock" and "so we can 1$/k a0%", and the cyan / magenta flicker, read as
	# a font bug. It was a 150 ms scramble on every line (toasts share this bar) and a constant
	# one on [glitch] spans. The markup is still parsed and never reaches the screen.
	if _label.text != _chars:
		_label.text = _chars
	if offset != Vector2.ZERO or _dirty:
		offset = Vector2.ZERO
		_label.add_theme_color_override("font_color", _col)
		_dirty = false


## [a11y] The line with its heavy-glitch characters as a steady block (reduced motion). Pure.
static func calm_text(chars: String, mask: Array) -> String:
	var out: PackedStringArray = chars.split("")
	for i: int in out.size():
		if i < mask.size() and bool(mask[i]) and out[i] != " " and out[i] != "\n":
			out[i] = "▒"
	return "".join(out)


func _log_shown() -> void:
	var t: String = str(_cur.get("text", ""))
	shown_log.append({"text": t, "shown": _pt, "need": duration_for(t)})
	if shown_log.size() > 200:
		shown_log.pop_front()


# --- [v6screens] Placement in play -------------------------------------------------------
# Owner: the line sat across Lumi's lower body. In play the pill sits in the band between Lumi's
# feet (her meshes projected to the screen, LumiScreen) and the bottom HUD: just above the prompt
# line and the hotbar when there is room (PLAY_BOTTOM), else lower, right under her feet, over
# the hotbar, which dims while the line covers it (hud.gd reads cover_rect()). It also moves left
# of the goal card when a tall goal stack reaches down beside it. Checked at 1280x720, 1920x1080,
# 2560x1080 and 1280x800, interface scale 0.8 to 1.5: `--ui-audit` (tools/ui_audit_run.gd).

## Pill bottom above the screen bottom when there is room: just clear of the hotbar's ink (its
## level number); it rises above the prompt line while one shows.
const PLAY_BOTTOM: float = 148.0
## The lowest the pill goes (over the hotbar) and the gap kept under Lumi's feet.
const MIN_BOTTOM: float = 10.0
const FEET_GAP: float = 14.0
## Lumi's feet when she cannot be measured, as a share of the screen height.
const FEET_FALLBACK: float = 0.68
const LUMI_EVERY_S: float = 0.1

var _feet_y: float = -1.0
var _lumi_t: float = 0.0
var _bottom_y: float = -1.0
var _shift_x: float = 0.0
var _cover := Rect2()


## The pill's rect while it covers part of the bottom HUD in play (empty otherwise).
func cover_rect() -> Rect2:
	return _cover


func _measure_feet(view: Rect2, delta: float) -> void:
	_lumi_t -= delta
	if _lumi_t > 0.0 and _feet_y >= 0.0:
		return
	_lumi_t = LUMI_EVERY_S
	var patch: Node3D = world.get("patch") as Node3D if world else null
	var r: Rect2 = LumiScreen.rect(patch, get_viewport().get_camera_3d()) if patch else Rect2()
	var feet: float = r.end.y if r.size.y > 1.0 else view.size.y * FEET_FALLBACK
	_feet_y = feet if _feet_y < 0.0 or delta <= 0.0 else feet


## The goal stack's rect (top right), or empty.
func _goal_rect() -> Rect2:
	var hud: Node = world.get("hud") if world else null
	if hud and hud.has_method("corner_rect"):  # [v7look] the goal stack and the base card under it
		return hud.call("corner_rect")
	var g: Control = hud.get("goals") as Control if hud else null
	if g == null or not g.is_visible_in_tree():
		return Rect2()
	return g.get_global_rect()


## Top of the HUD's prompt / context line while one shows (canvas y), else INF.
func _prompt_top() -> float:
	var hud: Node = world.get("hud") if world else null
	if hud == null:
		return INF
	var top: float = INF
	for k: String in ["_prompt"]:  # the context line fades out under a line by itself (hud.gd)
		var l: Label = hud.get(k) as Label
		if l and l.is_visible_in_tree() and l.text.strip_edges() != "" and l.modulate.a > 0.05:
			var t0: float = l.get_global_rect().position.y
			if hud.has_method("prompt_lift_px"):  # [v9d] where the prompt sits unlifted (it rises over this bar)
				t0 += float(hud.call("prompt_lift_px"))
			top = minf(top, t0)
	if hud.has_method("hints_top"):  # [v7look] the key-hint pill, lifted over the hotbar on narrow screens
		top = minf(top, float(hud.call("hints_top")))
	return top


## Where the pill's bottom edge goes in play (canvas y) and how far it shifts left.
func play_spot(view: Rect2, pill_size: Vector2) -> Vector2:
	return spot_for(view, pill_size, _feet_y, _prompt_top(), _goal_rect())


## The placement rule (pure, tested): bottom edge y and left shift of the pill, given Lumi's feet
## (canvas y), the prompt line's top (INF when none) and the goal stack's rect (empty when none).
static func spot_for(view: Rect2, pill_size: Vector2, feet_y: float, prompt_top: float, goal: Rect2) -> Vector2:
	var h: float = view.size.y
	var want: float = minf(h - PLAY_BOTTOM, prompt_top - 6.0)
	var top_min: float = feet_y + FEET_GAP
	if want - pill_size.y < top_min:
		want = minf(top_min + pill_size.y, h - MIN_BOTTOM)  # no room above the HUD: under her feet
	var shift: float = 0.0
	if goal.size.y > 0.0 and goal.end.y + 8.0 > want - pill_size.y:
		var right: float = view.size.x * 0.5 + pill_size.x * 0.5
		if right > goal.position.x - 12.0:
			shift = maxf(goal.position.x - 12.0 - right, 12.0 - (view.size.x * 0.5 - pill_size.x * 0.5))
	return Vector2(shift, want)


func _place(delta: float) -> void:
	var view: Rect2 = _root.get_rect()
	if view.size.y <= 0.0:
		return
	_measure_feet(view, delta)
	var sz: Vector2 = _mc.get_combined_minimum_size()
	_mc.size = sz
	var spot: Vector2 = play_spot(view, sz)
	var bottom: float = lerpf(spot.y, view.size.y - 16.0, _low)
	var shift: float = lerpf(spot.x, 0.0, _low)
	if _bottom_y < 0.0 or delta <= 0.0 or not _pill.visible:
		_bottom_y = bottom
		_shift_x = shift
	else:  # glide, never jump
		_bottom_y = lerpf(_bottom_y, bottom, clampf(delta * 10.0, 0.0, 1.0))
		_shift_x = lerpf(_shift_x, shift, clampf(delta * 10.0, 0.0, 1.0))
	_mc.position = Vector2(roundf(view.size.x * 0.5 - sz.x * 0.5 + _shift_x), roundf(_bottom_y - sz.y))
	var over_hud: bool = _low < 0.5 and _pill.visible and _bottom_y > minf(view.size.y - PLAY_BOTTOM, _prompt_top() - 6.0) + 2.0
	_cover = Rect2(_mc.position, sz) if over_hud else Rect2()


func _is_low() -> bool:
	if _forced_low > 0:
		return true
	var hud: Variant = world.get("hud") if world else null
	return hud is CanvasLayer and not (hud as CanvasLayer).visible


func _process(delta: float) -> void:
	_flush_held_toasts()
	if not is_equal_approx(Settings.text_factor(), _factor_applied):  # [a11y] interface scale changed under Text size
		_factor_applied = Settings.text_factor()
		_apply_settings()
	# Placement: inside the bottom letterbox bar during cinematics, above the hotbar in play.
	var low: float = 1.0 if _is_low() else 0.0
	_low = low if _low < 0.0 else move_toward(_low, low, delta * 4.0)
	layer = 45 if low > 0.5 else 6
	_place(delta)
	# [v7look] A big moment has the screen (a base's arrival title): the bar fades out and the line
	# waits where it is, then comes back and plays on (hush()).
	_hush_s = maxf(_hush_s - delta, 0.0)
	_root.modulate.a = move_toward(_root.modulate.a, 0.0 if _hush_s > 0.0 else 1.0, delta * 4.0)
	if _hush_s > 0.0:
		return
	_clock += delta
	if _phase == 5:  # [guide] holding the next message back for the pace
		if _queue.is_empty() or _is_low() or pace_wait(_queue[0], _starts, _last_hint, _clock) <= 0.0:
			_next()
		return
	if _phase == 0:
		offset = Vector2.ZERO
		return
	_pt += delta
	if _beeps_left > 0:  # [main] beep-talk
		_beep_t -= delta
		if _beep_t <= 0.0:
			_beeps_left -= 1
			_beep_t = randf_range(0.07, 0.13)
			Audio.play("blip", _beep_pitch * randf_range(0.95, 1.05), CHIRP_DB, 0.0)
	if _phase in [1, 2, 3]:
		_glitch(delta)
	match _phase:
		1:
			_pill.modulate.a = clampf(_pt / FADE_S, 0.0, 1.0)
			if _pt >= FADE_S:
				_phase = 2
				_pt = 0.0
		2:
			_pill.modulate.a = 1.0
			if _pt >= _hold:
				_log_shown()
				_phase = 3
				_pt = 0.0
		3:
			_pill.modulate.a = 1.0 - clampf(_pt / FADE_S, 0.0, 1.0)
			if _pt >= FADE_S:
				_pill.modulate.a = 0.0
				if bool(_cur.get("last", true)):
					line_done.emit(str(_cur["speaker"]))
				_phase = 4
				_pt = 0.0
		4:
			if _pt >= gap_after(str(_cur.get("speaker", "")), _next_is_toast()):  # [v4calm] spacing
				_next()
