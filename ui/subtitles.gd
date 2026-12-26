class_name Subtitles
extends CanvasLayer
## [intro2] The one subtitle line for the whole game: WREN, story narration
## and cinematic captions all go through here.
## Rules (owner playtest #1: "way too fast", "multiple lines at once", "words glitching"):
##   - ONE line on screen at a time, left in play and bottom centre in films.
##   - Readable text never scrambles while it is up: it fades in with a light glitch (a quick
##     chromatic flicker and a 1-2 frame scramble that resolves within ~150 ms), then stays clean.
##   - Story-redacted text glitches HEAVILY, but only the marked spans: wrap them in
##     [glitch]...[/glitch] (or write [REDACTED] / ████), and the rest of the line stays clean.
##   - Each line stays fully visible for 55 ms per character + 1.2 s (at least 2.5 s,
##     Chinese and Japanese 120 ms per character), or longer to keep to 15 characters
##     a second. The fades and the short gap come outside that reading time.
##   - Long lines are split at sentence (then clause) boundaries into chunks of at most 80
##     characters (30 CJK); [a11y] a chunk longer than one subtitle line (42, CJK 16) shows on two
##     balanced lines (wrap_two), the way broadcast subtitles do.
## [a11y] Settings: size presets (Small..Extra large, times Text size), the backing band (none,
## soft, solid), speech on/off (the speaker's name shows on every WREN line). Reduced motion: no
## flicker, jitter or scramble; redacted words show as a steady block.
## Lines queue; show_now() replaces whatever is up (cinematics that own their pacing).
## While the HUD is hidden (cinematics, letterbox) the line drops into the bottom letterbox bar and
## draws above the cinematic overlays; during play it stays clear of the tool dock.

signal line_done(speaker: String)

const TransmissionPanel = preload("res://ui/transmission_panel.gd")
const SIGNAL_GAP := 28

const MS_PER_CHAR: float = 0.055
const BASE_S: float = 1.2
const MIN_S: float = 2.5
const MAX_CPS: float = 15.0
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
const BACKING_ALPHA: Array[float] = [0.0, 0.83, 0.96]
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
const INFO_STYLE := {"prio": 0, "col": Color(0.95, 0.94, 0.9)}
const TOAST_KINDS: Dictionary = {
	"warn": {"prio": 2, "col": Color(1.0, 0.86, 0.6)},  # goes next, see WARNINGS
	"story": {"prio": 2, "col": Color(1.0, 0.86, 0.6)},
	"goal": {"prio": 1, "col": Color(0.7, 0.93, 1.0)},
	"level": {"prio": 1, "col": Color(0.72, 1.0, 0.85)},
	"hint": {"prio": 1, "col": Color(0.78, 1.0, 0.78)},
	"achievement": {"prio": 1, "col": Color(1.0, 0.82, 0.45)},
	"info": INFO_STYLE,
	"crew_sale": INFO_STYLE,
	"crew_parts": INFO_STYLE,
	"crew_clean": INFO_STYLE,
	"low": {"prio": -1, "col": Color(0.88, 0.88, 0.85)},
	"reward": {"prio": -1, "col": Color(0.88, 0.88, 0.85)},  # [v4calm] cut (CUT_KINDS)
	"tip": {"prio": 1, "col": Color(0.78, 1.0, 0.78)},  # [v4calm] same as hint
}

## Messages the player has to act on, by their English text, with the check that they still hold
## (_still_true). They arrive as info, hint or story like any other line, and used to wait behind the
## rest of a burst until they were dropped. A sender may also use the kind "warn" itself.
const WARNINGS: Dictionary = {
	"%s is stuck in sand! Press {open_juno}, choose Robots and walk to Help.": "stuck",
	"%s is stuck in mud! Press {open_juno}, choose Robots and walk to Help.": "stuck",
	"%s has the hiccups. Walk over and press {interact}.": "hiccup",
	"Too hot. Ease off boost or cross clean ground. Fit an Air Conditioner at the workbench.": "climate",
	"Too cold. Boost to warm up or cross clean ground. Fit a Heater at the workbench.": "climate",
}
## A warning without a check of its own is dropped after this long.
const WARN_STALE_S: float = 45.0

const SPEAKERS: Dictionary = {
	"": {"tag": "", "tag_col": Color(1, 1, 1), "col": Color(0.95, 0.94, 0.9)},
	"wren": {"tag": "WREN", "tag_col": TransmissionPanel.SIGNAL, "col": Color(0.93, 0.96, 1.0)},
	"tv": {"tag": "TV", "tag_col": Color("#ffcf7a"), "col": Color(0.98, 0.96, 0.9)},
	"glim": {"tag": "Juno", "tag_col": Color("#8af3ce"), "col": Color("#ecfff6")},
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
var _pill: TransmissionPanel
var _badge: VBoxContainer
var _mark: TransmissionPanel.SignalMark
var _tag: Label
var _label: Label
var _queue: Array[Dictionary] = []
var _cur: Dictionary = {}
var _phase: int = 0  # 0 idle, 1 fade in, 2 hold, 3 fade out, 4 gap, 5 waiting to start
var _pt: float = 0.0
var _hold: float = 0.0
var _beeps_left: int = 0  # [main] robot beep-talk under spoken lines (no human voice-over)
var _beep_t: float = 0.0
var _beep_pitch: float = 1.0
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
## Lumi and Juno are chatting (story/banter.gd): small notices and the guide wait the few seconds it
## takes. Speech, story lines and warnings do not, and end it (needs_bar).
static var chat_up: bool = false
## A race is on (planet/races/races.gd): story lines, hints and rewards wait for its end the same way.
## Warnings still come. The music and the counters go on, unlike in a film.
static var race_holds: bool = false
var _held_toasts: Array[Dictionary] = []


## A race begins (true) or is over (false).
static func race_hold(on: bool) -> void:
	race_holds = on
	if on and is_instance_valid(current):
		current._lift_toasts()


## A film takes the bar (true) or gives it back (false). Taking it also lifts off the toasts that are
## already waiting or showing: they came up in the film's subtitle place as soon as the bar was free.
static func film_hold(on: bool) -> void:
	film_holds_toasts = on
	if on and is_instance_valid(current):
		current._lift_toasts()


func _lift_toasts() -> void:
	var keep: Array[Dictionary] = []
	for q: Dictionary in _queue:
		if str(q.get("speaker", "")).begins_with("toast:"):
			_held_toasts.append(q)
		else:
			keep.append(q)
	if str(_cur.get("speaker", "")).begins_with("toast:") and _phase in [1, 2, 3]:
		# A fading page has already had its full reading time. Resume an
		# interrupted page as part of the same turn, even at the pace cap.
		if _phase != 3:
			var resume := _cur.duplicate()
			if is_start(resume):
				resume["key"] = str(resume.get("key", "")) + "#0"
			_held_toasts.push_front(resume)
		show_now("")
	# show_now also clears pending speech. Put dialogue back afterwards.
	_queue = keep


## Shows the toasts a film held back (called every frame; nothing to do while one plays).
func _flush_held_toasts() -> void:
	if film_holds_toasts or race_holds or _held_toasts.is_empty():
		return
	var held := _held_toasts.duplicate()
	_held_toasts.clear()
	for h: Dictionary in held:
		if h.has("notice"):
			_enqueue([h])  # preserve the page, its final flag and its pacing key
		else:
			queue_toast(str(h["text"]), str(h["speaker"]).trim_prefix("toast:"))
	if not _queue.is_empty() and _phase in [0, 5]:
		_next()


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
const PACED_SPEAKERS: Array[String] = ["wren", "glim"]
var starts_total: int = 0      # gameplay messages that took a radio slot
var cradle_starts := 0         # the title and each new line in the timed conversation
var _starts: Array[float] = []  # the bar's clock at each start inside the window
var _last_hint: float = -1000.0
## Longest the guide waits on toasts alone (guide_ready), and the bar clock when it last could start.
const GUIDE_WAIT_S: float = 30.0
var _guide_free_t: float = 0.0
var _guide_free_run: float = 0.0


## [guide] True until the first robot is built.
## A later world starts with fresh stats (GameState.new_game) and its kit robots are not counted, so
## only the first world waits: there a one-shot climate warning was cut after its Once was spent.
static func hints_wait() -> bool:
	return int(GameState.stats.get("robots_built", 0)) <= 0 and CradleMode.current_index() == 0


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


## [guide] In play, toasts and both speakers share the same pace.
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
	# One warning may start on top of a full window: a hot casing stalls long before the window ends.
	var most: int = PACE_MAX + (1 if is_warning(q) else 0)
	if inside.size() >= most:
		wait = inside[inside.size() - most] + PACE_WINDOW_S - now
	if str(q.get("speaker", "")).substr(6) in HINT_KINDS:
		wait = maxf(wait, last_hint + HINT_GAP_S - now)
	return maxf(wait, 0.0)


static func is_warning(q: Dictionary) -> bool:
	return str(q.get("speaker", "")) == "toast:warn"


## The check for a known warning ("" for any other line), whatever the language and the robot's name.
static func warning_check(text: String) -> String:
	for source: String in WARNINGS:
		var parts: PackedStringArray = Tutorial.glyphs(TranslationServer.translate(source)).split("%s")
		if text == parts[0] or (parts.size() == 2 and text.length() > parts[0].length() + parts[1].length() \
				and text.begins_with(parts[0]) and text.ends_with(parts[1])):
			return WARNINGS[source]
	return ""


## Whether a waiting warning still holds. With no world to ask (or no check) it does, until WARN_STALE_S.
func _still_true(q: Dictionary) -> bool:
	match str(q.get("check", "")):
		"stuck":
			var orbit: Node = world.get("orbit") if world else null
			var crews: Node = orbit.get("crews") if orbit else null
			var crew: Node = crews.get("crew") if crews else null
			if crew:
				var lost: Dictionary = crew.get("rescue")
				return not lost.is_empty() and str(lost.get("name", "")) in str(q["text"])
		"hiccup":
			var events: Node = world.get("events") if world else null
			if events:
				return str((events.get("active") as Dictionary).get("id", "")) == "robot_hiccup"
		"climate":
			var lumi: Node = world.get("patch") if world else null
			if lumi:
				return lumi.get("thermal").needs_gauge()
	return _clock - float(q.get("t", _clock)) <= WARN_STALE_S


## [v4calm] Seconds of empty bar after a line before the next one: a short beat between spoken
## lines, a longer one whenever a toast is the one leaving or the one coming.
static func gap_after(speaker: String, next_is_toast: bool) -> float:
	return TOAST_GAP_S if speaker.begins_with("toast:") or next_is_toast else GAP_S


func _next_is_toast() -> bool:
	return not _queue.is_empty() and int(_queue[0].get("prio", 3)) < 3


## [v4calm] Owner item 50: the soft chirp under a speaker's line (dB).
const CHIRP_DB: float = -22.0


## [v4calm] Only the first chunk of a spoken line gets a chirp.
static func beeps_for(speaker: String, first_chunk: bool) -> int:
	return 1 if speaker in PACED_SPEAKERS and first_chunk else 0


## Apply the limit to the actual translated text on screen. Only a bubble spends
## part of its timer fading in. The subtitle bar times that phase separately.
static func reading_time(visible_chars: int, planned_s: float, fade_in_s: float = 0.0) -> float:
	return maxf(planned_s, fade_in_s + visible_chars / MAX_CPS)


## Seconds a line (or chunk) stays fully visible. `stay`: the player's own multiplier (hold_now).
static func duration_for(text: String, stay: float = 1.0) -> float:
	var p: String = plain(text)
	var planned := maxf(MIN_S, p.length() * (MS_PER_CHAR_CJK if _is_cjk(p) else MS_PER_CHAR) + BASE_S)
	return reading_time(p.length(), planned) * stay


## How much longer spoken lines stay now (Settings.subtitle_hold; unseen lines keep the usual time).
static func hold_now() -> float:
	return Settings.subtitle_hold if Settings.subtitles_enabled else 1.0


## The time a film gives a line: what it planned, or more when the player's lines stay longer, so
## they never pile up behind the picture.
static func film_slot(text: String, planned: float) -> float:
	var stay: float = hold_now()
	return planned if stay <= 1.0 else maxf(planned, total_time(text, stay))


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
	sb.bg_color = Color(TransmissionPanel.INK, a)
	sb.set_corner_radius_all(4)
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
static func total_time(text: String, stay: float = 1.0) -> float:
	var t: float = 0.0
	for c: String in chunks(text):
		t += duration_for(c, stay) + FADE_S * 2.0 + GAP_S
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
	Audio.end_duck(self)  # [O193] a bar freed mid-line (title return, film end) leaves no duck behind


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
	_pill = TransmissionPanel.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mc.add_child(_pill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SIGNAL_GAP)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(row)
	_badge = VBoxContainer.new()
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_constant_override("separation", 2)
	row.add_child(_badge)
	_pill.configure(backing_style(Settings.subtitle_backing).bg_color, _badge, SIGNAL_GAP)
	_mark = TransmissionPanel.SignalMark.new()
	_badge.add_child(_mark)
	_tag = UITheme.label("", 12, TransmissionPanel.SIGNAL)
	_tag.add_theme_font_override("font", UITheme.face("bold", 2))
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tag.set_meta(&"a11y_text_fixed", true)  # [a11y] sized here: preset x Text size (font_sizes)
	_badge.add_child(_tag)
	_label = UITheme.label("", 19, Color(0.95, 0.94, 0.9))
	_label.add_theme_font_override("font", UITheme.face("medium"))
	_label.add_theme_constant_override("line_spacing", -1)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_meta(&"a11y_text_fixed", true)
	row.add_child(_label)
	_pill.modulate.a = 0.0
	_pill.visible = false
	_apply_settings()
	Settings.changed.connect(_apply_settings)


## Subtitle settings: on/off, size (x Text size), the backing band.
## Pause the bar under a paused screen and under Juno's live radio. The
## map and rocket list continue to show story lines as usual.
var _under_screen: bool = false


## The workbench / Locker frame hides the layers under it (HoloFrame.hide_hud) by `visible`: a
## settings change must not bring the bar back under it.
func _hidden_by_frame() -> bool:
	return not visible and is_inside_tree() and get_tree().current_scene != null and get_tree().current_scene.has_method("any_modal_open") and bool(get_tree().current_scene.call("any_modal_open"))


func _on_modal(open: bool) -> void:
	if open and _live_radio():
		_check_under_screen(true)  # hold even a pending chirp on this frame
		return
	_check_under_screen.call_deferred(open)  # the screen pauses the tree in the same call that tells us


func _live_radio() -> bool:
	var picker := world.get_node_or_null("TunesPicker") as TunesPicker if world else null
	return picker != null and picker.is_open


## The Codex hides the layers under it itself, but not one that a page before it (Juno's music) had
## hidden already: that one came back over the open page.
func _codex_up() -> bool:
	var book := world.get("codex") as CodexScreen if world else null
	return book != null and book.is_open


## The screen that closed lay over another one, which is still open.
func _covered() -> bool:
	var hud := world.get("hud") as HUD if world else null
	return hud != null and hud.covered()


func _check_under_screen(open: bool) -> void:
	var was: bool = _under_screen
	_under_screen = is_inside_tree() and ((get_tree().paused if open else _covered()) or _live_radio() or _codex_up())
	if _under_screen:
		visible = false
	elif was:
		visible = true  # only what this hid comes back: the workbench hides this layer itself (HoloFrame.hide_hud)
		_duck_line()


## The live player suspends this queue. It cannot advance until the player
## closes, so a requested song must not wait on it. Any audible duck still
## runs to completion in Audio.voice_busy().
func blocks_music() -> bool:
	return is_busy() and not (_under_screen and _live_radio())


## The text clock freezes under the player. The audio clock keeps running.
## On return, cover just the remaining line without restarting its chirp.
func _duck_line() -> void:
	if _under_screen or _speech_hidden or _cur.is_empty() or str(_cur.get("speaker", "")).begins_with("toast:"):
		return
	match _phase:
		1: Audio.duck(_hold + 2.0 * FADE_S - _pt, self)
		2: Audio.duck(_hold + FADE_S - _pt, self)
		3: Audio.duck(FADE_S - _pt, self)


func _apply_settings() -> void:
	if not _under_screen and not _hidden_by_frame():
		visible = true  # [onboard2] toasts share this bar; the subtitle setting hides speech lines only
	_factor_applied = Settings.text_factor()
	var sz: Array[int] = font_sizes()
	_tag.add_theme_font_size_override("font_size", sz[0])
	_label.add_theme_font_size_override("font_size", sz[1])
	_pill.tint(backing_style(Settings.subtitle_backing).bg_color, _pill.accent)
	style_text(_label, Settings.subtitle_backing)
	style_text(_tag, Settings.subtitle_backing)
	_fit_width()


## Fit the label within the current radio column or the cinematic safe area.
func _fit_width() -> void:
	if _label == null or _root == null:
		return
	var view_w: float = _root.get_rect().size.x
	if view_w <= 0.0:
		return
	var width := view_w * 0.86 if _is_low() else radio_width(view_w)
	var room: float = width - _pill.get_theme_stylebox("panel").get_minimum_size().x
	if _badge.visible:
		room -= _badge.get_combined_minimum_size().x + SIGNAL_GAP
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.custom_minimum_size.x = 0.0
	if _label.get_minimum_size().x > room and room > 80.0:
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.custom_minimum_size.x = room


## Directions are ephemeral. Juno waits for a free slot and checks the
## live objective again instead of queuing instructions behind radio scenes.
func guide_ready() -> bool:
	if chat_up or not Settings.subtitles_enabled:
		return false
	if story_toast_ready():
		return true
	# A steady run of toasts (finds, keepsakes, CDs) kept the bar from ever being idle with a free
	# pace slot, so the next instruction waited for as long as they kept coming. After GUIDE_WAIT_S
	# the guide may queue once no speech is up or waiting: speech goes ahead of toasts and still
	# takes the next pace slot.
	if _clock - _guide_free_t < GUIDE_WAIT_S or is_busy("*"):
		return false
	return not (Loader.active or not visible or _under_screen or film_holds_toasts or race_holds or hushed() or _is_low())


## Story notices and Juno share the same pacing. Turning off spoken
## subtitles leaves workbench notices on.
func story_toast_ready() -> bool:
	if Loader.active or not visible or _under_screen or film_holds_toasts or race_holds:
		return false
	if _phase != 0 or not _queue.is_empty() or not _held_toasts.is_empty() or hushed() or _is_low():
		return false
	return pace_wait({"speaker": "toast:story"}, _starts, _last_hint, _clock) <= 0.0


## A voluntary flight hint needs two free starts. The warning in the
## middle of the climb must be able to follow immediately.
func room_for_warning() -> bool:
	return _starts.size() < PACE_MAX - 1 or _clock - _starts[-(PACE_MAX - 1)] >= PACE_WINDOW_S


## Queue a line. Long lines become several one-line chunks shown back to back.
func queue_line(text: String, speaker: String = "", guide_id: String = "") -> void:
	text = tr(text) if text != "" else text  # [l10n] raw data lines (formatted ones arrive translated)
	if text.strip_edges() == "":
		return
	SaidLately.add(text, speaker)
	var cs: PackedStringArray = chunks(text)
	var items: Array[Dictionary] = []
	for i: int in cs.size():
		items.append({"text": cs[i], "speaker": speaker, "first": i == 0, "last": i == cs.size() - 1, "prio": 3, "t": _clock})
		if not guide_id.is_empty():
			items[i]["guide"] = guide_id
	items[0]["line"] = text  # in full, to take it off the list of what was said if it is dropped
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
		SaidLately.forget(str(_queue[from].get("line", "")))
		_queue.remove_at(from)
		speech -= 1
		while from < _queue.size() and int(_queue[from]["prio"]) >= 3 and not bool(_queue[from].get("first", true)):
			_queue.remove_at(from)
			speech -= 1
	if _phase == 0 or _phase == 5:
		_next()


## Attach a receipt to this speech's last page. Additional wrapping
## copies it onto the new last page. A scene that clears the message
## discards the receipt too, even if the same speaker talks next.
func on_read(speaker: String, receipt: Callable) -> bool:
	if _phase in [1, 2, 3] and _cur.get("speaker") == speaker and _cur.get("last", true):
		_cur["receipt"] = receipt
		return true
	for page: Dictionary in _queue:
		if page.get("speaker") == speaker and page.get("last", true):
			page["receipt"] = receipt
			return true
	return false


## A purchase can finish Juno's task while the bench hides the bar.
## Match the cue across translated pages, leaving other dialogue in order.
func dismiss_guide(id: String) -> void:
	if id.is_empty():
		return
	for q: Dictionary in _queue:
		if q.get("guide", "") == id and q.get("first", true):
			SaidLately.forget(str(q.get("line", "")))
	_queue = _queue.filter(func(q: Dictionary) -> bool: return q.get("guide", "") != id)
	if _cur.get("guide", "") == id:
		_beeps_left = 0
		_next()


## [onboard2] A toast on the message line (see TOAST_KINDS).
func queue_toast(text: String, kind: String = "info") -> void:
	if film_holds_toasts or (race_holds and kind != "warn"):  # [g8film] the ending film has the bar: the toast waits for its end
		_held_toasts.append({"text": text, "speaker": "toast:" + kind})
		return
	text = tr(text) if text != "" else text
	if text.strip_edges() == "":
		return
	kind = toast_kind(text, kind)
	if kind in CUT_KINDS:  # [v4calm] item 49
		cut_count += 1
		return
	var prio: int = int((TOAST_KINDS[kind] as Dictionary)["prio"])
	if _phase in [1, 2, 3, 4] and str(_cur.get("notice", _cur.get("text", ""))) == text:
		return  # the same line is up right now
	var key: String = merge_key(text)
	for q: Dictionary in _queue:
		if q.has("key") and str(q["key"]) == key:
			q["text"] = text  # the newer numbers win; one line instead of several
			q["t"] = _clock
			return
	# Merge and expire whole notices. Splitting before a merge left old
	# numbers in the tail, even when the first page had been updated.
	var item := {"text": text, "speaker": "toast:" + kind, "last": true, "prio": prio, "t": _clock, "key": key}
	if kind == "warn":
		item["check"] = warning_check(text)
	_enqueue([item])
	# Too many toasts waiting: the lowest-value, oldest go (story is kept).
	var n: int = 0
	for q: Dictionary in _queue:
		n += 1 if int(q["prio"]) < 3 else 0
	while n > TOAST_MAX_QUEUE:
		var worst: int = -1
		for k: int in _queue.size():
			var pk: int = int(_queue[k]["prio"])
			if pk < 2 and is_start(_queue[k]) and (worst < 0 or pk < int(_queue[worst]["prio"])):
				worst = k
		if worst < 0:
			break
		_queue.remove_at(worst)
		n -= 1
	if _phase == 0 or _phase == 5:
		_next()


## A direction is only good until its step is done or Lumi has left. Whoever gave it takes it back here, if it
## still waits its turn; what is on the bar already stays until it is read.
static func withdraw(text: String) -> void:
	if text.is_empty() or not is_instance_valid(current):
		return
	var old := func(q: Dictionary) -> bool: return str(q.get("speaker", "")).begins_with("toast:") and q["text"] == text and is_start(q)
	current._queue = current._queue.filter(func(q: Dictionary) -> bool: return not old.call(q))
	current._held_toasts = current._held_toasts.filter(func(q: Dictionary) -> bool: return not old.call(q))


## Kind from the text when the caller only said "info" (achievements, sightings).
static func toast_kind(text: String, kind: String) -> String:
	if kind in ["info", "story", "hint"]:  # [v4calm] achievements arrive as "story"
		if text.begins_with("Achievement") or text.begins_with(TranslationServer.translate("Achievement: %s. %s").get_slice("%", 0)):
			return "achievement"
		if text.begins_with(TranslationServer.translate("New sighting: %s. It's in the Codex now.").get_slice("%", 0)) or text.begins_with("New sighting"):
			return "low"
		if warning_check(text) != "":
			return "warn"
	return kind if TOAST_KINDS.has(kind) else "info"


## The wording without its numbers: "+12 cubes" and "+15 cubes" merge.
static func merge_key(text: String) -> String:
	var re := RegEx.create_from_string("[0-9][0-9.,]*[KMBTkmbt%]?")
	return re.sub(text, "#", true)


## Inserts after everything of the same or higher priority (stable), never before the line on screen.
## A warning goes before all but other warnings and the rest of the message on screen.
func _enqueue(items: Array[Dictionary]) -> void:
	if items.is_empty():
		return
	# A film can own its dialogue timing. Boarding hides the HUD too, but
	# must not turn an earlier radio message into a cinematic cue.
	if visible and not _under_screen and _is_low() and int(items[0]["prio"]) >= 3:
		items[0]["film_cue"] = true
	var prio: int = int(items[0]["prio"])
	var warning := is_warning(items[0])
	var at: int = _queue.size()
	for k: int in _queue.size():
		if is_warning(_queue[k]):
			continue
		if (warning and is_start(_queue[k])) or (not warning and int(_queue[k]["prio"]) < prio):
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
	Audio.end_duck(self)  # [O193] the cut line's reading time no longer holds the music down
	_cur = {}
	_phase = 0
	_beeps_left = 0
	_pill.modulate.a = 0.0
	_pill.visible = false
	if text != "":
		queue_line(text, speaker)


## A broadcast takes the bar: hands over what was being said and what waits, for give_back().
func lend() -> Array[Dictionary]:
	film_hold(true)
	var kept: Array[Dictionary] = []
	if _phase in [1, 2] and not _cur.is_empty():
		kept.append(_cur.duplicate())
	kept.append_array(_queue)
	show_now("")
	return kept


## Speech that came while the bar was lent joins what waits: the broadcast's next caption clears the queue.
func keep_speech(kept: Array[Dictionary], lent_to: String) -> void:
	if _phase in [1, 2] and not _cur.is_empty() and str(_cur.get("speaker", "")) != lent_to:
		kept.append(_cur.duplicate())
	for q: Dictionary in _queue:
		if int(q.get("prio", 3)) >= 3 and str(q.get("speaker", "")) != lent_to:
			kept.append(q)


func give_back(kept: Array[Dictionary]) -> void:
	show_now("")
	_queue.append_array(kept)
	film_hold(false)
	if not _queue.is_empty():
		_next()


## [v6screens] The pill on screen (the layout audit measures it).
## [v7look] Hides the bar for `s` seconds; the line in it pauses and resumes after (0 releases now).
func hush(s: float) -> void:
	_hush_s = s
	if s > 0.0:
		Audio.end_duck(self)  # [O193] the line is off screen: the music comes back until it resumes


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


func has_continuation() -> bool:
	return _phase == 4 and not _speech_hidden and not _queue.is_empty() and gap_after(str(_cur.get("speaker","")), _next_is_toast()) == GAP_S


func _waiting_for_slot(head: Dictionary) -> bool:
	if head.get("film_cue", false) and _is_low():
		return false
	if chat_up and int(head.get("prio", 3)) < 2:
		return true
	return pace_wait(head, _starts, _last_hint, _clock) > 0.0


## Something is up or waiting that small talk must give way to.
func needs_bar() -> bool:
	return not _cur.is_empty() or _queue.any(func(q: Dictionary) -> bool: return int(q.get("prio", 3)) >= 2)


func _next() -> void:
	if _queue.is_empty():
		_phase = 0
		_cur = {}
		_pill.visible = false
		return
	var head: Dictionary = _queue[0]
	# A hint or goal ages from when it is next in line, not while story and speech go first:
	# a burst of milestones otherwise spent its 45 s and dropped one-shot instructions unseen.
	if int(head.get("prio", 3)) == 1 and not head.has("head_t"):
		head["head_t"] = _clock
	if is_start(head) and int(head.get("prio", 3)) < 2 and STALE_S.has(int(head["prio"])) and _clock - float(head.get("head_t", head.get("t", _clock))) > float(STALE_S[int(head["prio"])]):
		_queue.pop_front()
		_next()  # waited too long; it no longer matters
		return
	if is_warning(head) and is_start(head) and not _still_true(head):
		_queue.pop_front()
		_next()  # the robot is free, the casing is cool: nothing to say
		return
	# A purchase can queue lines synchronously while the Bot Bay hides both layers.
	# Only a visible bar over a hidden HUD gets the cinematic timing.
	if Loader.active or not visible or _under_screen or _waiting_for_slot(head):
		_phase = 5
		_cur = {}
		_pill.visible = false
		return
	_cur = _queue.pop_front()
	var spk: String = str(_cur["speaker"])
	# The Cradle's eight scripted lines wait for one another in
	# _advance_transmission. They do not spend the player's radio slots.
	# A held gameplay message and the failed climb warning still count.
	var transmission := CradleAnswers.playing and _is_low() and bool(_cur.get("film_cue", false))
	if transmission and is_start(_cur):
		cradle_starts += 1
	elif is_start(_cur) and is_paced(_cur):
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
	var toast := spk.begins_with("toast:")
	var light: Color = NotifyStack.accent(spk.substr(6)) if toast else sp["tag_col"]
	_badge.visible = _tag.visible or toast
	if _badge.visible:
		var symbol := NotifyStack.icon_for(str(_cur["text"]), spk.substr(6)) if toast else ""
		_mark.show_mark("bot" if spk == "glim" else symbol, light)
	_pill.tint(_pill.ink, light)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _badge.visible else HORIZONTAL_ALIGNMENT_CENTER
	_col = sp["col"]
	_label.add_theme_color_override("font_color", _col)
	_paginate_radio(toast and _cur.has("key") and is_start(_cur))
	var gm: Array = glitch_mask(str(_cur["text"]))
	_chars = gm[0]
	_mask = gm[1]
	_choose_lines()
	_heavy = _mask.has(true)
	_calm_drawn = false
	_app_t = 0.0
	_noise_t = 0.0
	_hold = duration_for(_chars, Settings.subtitle_hold if toast else hold_now())
	_phase = 1
	_pt = 0.0
	# Speech with subtitles switched off still runs its timing (cutscenes wait on it), unseen.
	_speech_hidden = not spk.begins_with("toast:") and not Settings.subtitles_enabled
	_pill.visible = not _speech_hidden
	_pill.modulate.a = 0.0
	if not _speech_hidden and not spk.begins_with("toast:"):
		_duck_line()
		# One soft chirp per speaker turn. Narration stays silent.
		_beeps_left = beeps_for(str(_cur["speaker"]), bool(_cur.get("first", true)))
		_beep_t = 0.0
		_beep_pitch = 1.78 if spk == "glim" else 1.2


## Large type can turn a single caption into a wall of text on a handheld.
## Use the fitted font and translated speaker name to page it before display.
func _paginate_radio(new_notice: bool) -> void:
	var text := str(_cur["text"])
	var items := PackedStringArray([text])
	if new_notice:
		_cur["notice"] = text
		items = chunks(text)
	var view := _root.size
	if not _is_low() and view.x > 0.0 and view.y > 0.0:
		var room := radio_width(view.x) - _pill.get_theme_stylebox("panel").get_minimum_size().x
		if _badge.visible:
			room -= _badge.get_combined_minimum_size().x + SIGNAL_GAP
		var limit := maxf(90.0, minf(view.y - 292.0, view.y * 0.30) - 20.0)
		var face := _label.get_theme_font("font")
		var px := _label.get_theme_font_size("font_size")
		var width := maxf(room - 2.0, 80.0)
		if new_notice and str(_cur["speaker"]).begins_with("toast:crew_") and text.contains("  ·  "):
			items = _report_pages(text, face, px, width, limit)
		var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		var i := 0
		while i < items.size():
			var line := plain(items[i])
			var measured := face.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, flags)
			if measured.y <= limit or line.length() < 10:
				i += 1
				continue
			var parts := _balance(_split_long(items[i], line.length() - 1))
			items.remove_at(i)
			for j: int in range(parts.size() - 1, -1, -1):
				items.insert(i, parts[j])
	for j: int in range(items.size() - 1, 0, -1):
		var more := _cur.duplicate()
		more["text"] = items[j]
		more["first"] = false
		if more.has("key"):
			more["key"] = str(more["key"]) + "#%d" % j
		_queue.push_front(more)
		_cur["last"] = false
	_cur["text"] = items[0]


## A crew receipt is one message. Wrap between complete amounts so
## "94 cleared" stays together even at the end of the first line.
static func _report_pages(text: String, face: Font, px: int, width: float, height: float) -> PackedStringArray:
	var pages := PackedStringArray()
	var page := ""
	var row := ""
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	# Let a translated heading and its totals share a hold when they fit.
	for field: String in text.split("  ·  ", false):
		if page.is_empty():
			page = field
			row = field
			continue
		var next_row := row + " · " + field
		var fits := face.get_string_size(next_row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width
		var candidate := page + (" · " if fits else "\n") + field
		if face.get_multiline_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, flags).y > height:
			pages.append(page)
			page = field
			row = field
		else:
			page = candidate
			row = next_row if fits else field
	pages.append(page)
	return pages


## Flow radio messages in their column and balance centred cinematic captions.
func _choose_lines() -> void:
	if not _is_low():
		# Flow the translation into the radio column. A manual break plus
		# word wrapping would leave an orphan word on the middle line.
		_label.text = _chars
		_fit_width()
		return
	var wrapped: String = wrap_two(_chars)
	_label.text = wrapped
	_fit_width()
	if wrapped.length() > _chars.length():  # CJK: a break was inserted, not swapped for a space
		_mask.insert(wrapped.find("\n"), false)
	_chars = wrapped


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
# Radio traffic has its own left channel. Keep a horizontal gutter from
# the tool dock, or move to the clear space below currency on small screens.
const RADIO_GAP := 36.0
const RADIO_MAX := 450.0
const RADIO_MIN := 338.0
var _layout_width := -1.0
var _layout_dock := -1.0  # the dock's width it was laid out beside
var _cinema := false


static func radio_width(canvas_w: float) -> float:
	var lane := canvas_w * 0.5 - Hotbar.level_w() * 0.5 - HudReadable.SAFE - RADIO_GAP
	if lane >= RADIO_MIN:
		return minf(RADIO_MAX, lane)
	return minf(RADIO_MAX, maxf(180.0, canvas_w * 0.5 - HudReadable.SAFE - 68.0))


static func radio_origin(view: Vector2, panel: Vector2) -> Vector2:
	var gap := view.x * 0.5 - Hotbar.level_w() * 0.5 - HudReadable.SAFE - panel.x
	var y := view.y - HudReadable.SAFE - panel.y
	if gap < RADIO_GAP - 1.0 or DisplayServer.is_touchscreen_available():
		y = minf(HudReadable.SAFE + 88.0 * ReadableUI.drawn(), y)  # under the counter
	return Vector2(HudReadable.SAFE, maxf(HudReadable.SAFE, y))


func _place(_delta: float) -> void:
	var view: Rect2 = _root.get_rect()
	if view.size.y <= 0.0:
		return
	var cinema := _is_low()
	if _layout_width != view.size.x or cinema != _cinema or _layout_dock != Hotbar.level_w():
		_layout_width = view.size.x
		_layout_dock = Hotbar.level_w()
		_cinema = cinema
		_fit_width()
	var sz: Vector2 = _mc.get_combined_minimum_size()
	_mc.size = sz
	if cinema:
		_mc.position = Vector2((view.size.x - sz.x) * 0.5, view.size.y - 16.0 - sz.y).round()
	else:
		var receiver := radio_origin(view.size, sz)
		var hud := world.get("hud") as HUD if world else null
		if hud and hud.now_playing.is_visible_in_tree():
			receiver = message_with_music(view.size,receiver,sz,hud.now_playing.get_global_rect())
		var map := world.get_node_or_null("SphereCommand") as SphereCommand if world else null
		if map and map.overlay and SphereCommand.open_in(world):
			receiver = clear_of_cards(view.size, receiver, sz, map.overlay.panels)
		_mc.position = receiver.round()


## During speech the dock is hidden. Use its space to put the transmission
## on the same baseline as the music player instead of stacking two panels.
static func message_with_music(view: Vector2, origin: Vector2, panel: Vector2, deck: Rect2) -> Vector2:
	var middle := Vector2((view.x - panel.x)*0.5, view.y - HudReadable.SAFE - panel.y)
	if middle.x < deck.end.x+16:
		middle.x = deck.end.x+16
	if middle.x+panel.x <= view.x-HudReadable.SAFE and middle.y >= view.y-152.0 and deck.end.y >= view.y-40:
		return middle
	return avoid_player(origin,panel,deck)


## The robots' map has its own card where the bar goes on a small screen. The tool dock is away
## there, so the bar takes the bottom row: in the corner, or beside the card if that reaches down to it.
static func clear_of_cards(view: Vector2, origin: Vector2, panel: Vector2, cards: Array[Dictionary]) -> Vector2:
	var low := view.y - HudReadable.SAFE - panel.y
	var spots: Array[Vector2] = [origin, Vector2(HudReadable.SAFE, low)]
	for c: Dictionary in cards:
		spots.append(Vector2((c["rect"] as Rect2).end.x + 12.0, low))
	spots.append(Vector2(view.x - HudReadable.SAFE - panel.x, low))
	for at: Vector2 in spots:
		var box := Rect2(at, panel)
		if box.end.x <= view.x - 8.0 and not cards.any(func(c: Dictionary) -> bool: return box.grow(6.0).intersects(c["rect"])):
			return at
	return origin


static func avoid_player(origin: Vector2, panel: Vector2, deck: Rect2) -> Vector2:
	if Rect2(origin,panel).intersects(deck.grow(10.0)):
		origin.y = maxf(HudReadable.SAFE,deck.position.y-panel.y-12.0)
	return origin


## Whether a scene, film or full screen has the view (the HUD is away). Cards that belong to play wait.
static func scene_up() -> bool:
	return current != null and is_instance_valid(current) and current._is_low()


func _is_low() -> bool:
	# The preview and replay own their captions, even without a gameplay HUD.
	if get_parent() is Intro and (get_parent() as Intro).busy():
		return true
	if _forced_low > 0:
		return true
	var hud: Variant = world.get("hud") if world else null
	return hud is CanvasLayer and not (hud as CanvasLayer).visible


func _process(delta: float) -> void:
	# The city starts processing during warm-up, before the loader fades.
	# Keep the first line and its reading time for the visible game.
	if Loader.active or _under_screen or not visible:
		return
	_flush_held_toasts()
	if not is_equal_approx(Settings.text_factor(), _factor_applied):  # [a11y] interface scale changed under Text size
		_factor_applied = Settings.text_factor()
		_apply_settings()
	# Never slide through the tool dock when switching in and out of a film.
	layer = 45 if _is_low() else 6
	_place(delta)
	# [v7look] A big moment has the screen (a base's arrival title): the bar fades out and the line
	# waits where it is, then comes back and plays on (hush()).
	_hush_s = maxf(_hush_s - delta, 0.0)
	_root.modulate.a = move_toward(_root.modulate.a, 0.0 if _hush_s > 0.0 else 1.0, delta * 4.0)
	if _hush_s > 0.0:
		return
	_clock += delta
	# Only a free spell long enough for a guide to settle (GlimGuide.SETTLE_S) counts as a turn.
	if _phase == 0 and _queue.is_empty() and pace_wait({"speaker": "toast:story"}, _starts, _last_hint, _clock) <= 0.0:
		_guide_free_run += delta
		if _guide_free_run >= 1.0:
			_guide_free_t = _clock
	else:
		_guide_free_run = 0.0
	if _phase == 5:  # [guide] holding the next message back for the pace
		if _queue.is_empty() or not _waiting_for_slot(_queue[0]):
			_next()
		return
	if _phase == 0:
		offset = Vector2.ZERO
		return
	if _phase in [1, 2, 3]:
		_duck_line()  # [O193] the text clock stalls (hush, a frame, a pausing screen) while the duck's runs: re-cover the rest
	_pt += delta
	if _beeps_left > 0:  # [main] beep-talk
		_beep_t -= delta
		if _beep_t <= 0.0:
			_beeps_left -= 1
			_beep_t = randf_range(0.07, 0.13)
			Audio.play("speech", _beep_pitch * randf_range(0.95, 1.05), CHIRP_DB, 0.0)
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
					var receipt: Callable = _cur.get("receipt", Callable())
					line_done.emit(str(_cur["speaker"]))
					if receipt.is_valid():
						receipt.call()
				_phase = 4
				_pt = 0.0
		4:
			if _pt >= gap_after(str(_cur.get("speaker", "")), _next_is_toast()):  # [v4calm] spacing
				_next()
