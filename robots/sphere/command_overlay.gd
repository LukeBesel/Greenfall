class_name CommandOverlay
extends Control
## [orbC] What Command view draws over the globe, kept readable with hundreds of robots.
## [v6crew] Made simple enough for a young kid, mouse or controller:
## - every painted zone as filled hexes in its job's colour (the job being painted is brighter),
##   and the hex under the cursor outlined;
## - robots as job-coloured pips: bright with a ring while working, grey when resting, amber
##   with a "!" when one needs the player. Pips that would overlap merge into a counted cluster;
## - a card on the left: the crew of the hub in view and its effect ("3 robots, about 55 hexes an
##   hour"), the colour legend with what each job's robots are doing, and how to paint;
## - one line at the top for the guided first zone, and the robot under the cursor says what it
##   is doing (CrewTalk.look_text).
## Robots behind the planet's horizon are not drawn. Everything is drawn in one _draw pass.

const CARD_W := 400.0  ## about the widest the crew card gets
const ROLE_COL: Dictionary = BotBadge.ROLE_COL
# l10n:begin
const ROLE_NAME: Dictionary = {"clean": "Cleaners", "haul": "Haulers", "plant": "Planters", "water": "Waterers", "skim": "Skimmers", "find": "Parts Finder"}
const PAINT_WHAT: Dictionary = {"clean": "Pick a dirty hex to clean first.", "plant": "Pick where to plant.",
	"water": "Pick where to water.", "skim": "Pick water to skim first."}
# l10n:end
const LEGEND_ORDER: Array[String] = ["clean", "haul", "plant", "water", "skim", "find"]
const TITLE_PX: int = 19  ## what a click does, the first line
const CLUSTER_PX: float = 26.0
## [v8bot] The - / + buttons beside "Robots here" (width with its gap, height).
const BTN_W: float = 36.0
const BTN_H: float = 26.0
const HINT_PX: int = 16  ## the two key lines under the hint
const PIP_R: float = 8.0  # [v7look] was 6: robots read as specks on the pale ground

# Hit-test the same single dots that were drawn. A cluster never picks an arbitrary worker.
var dots: Array[Dictionary] = []


func worker_at(at: Vector2) -> Dictionary:
	var nearest := {}
	var limit := 14.0
	for dot: Dictionary in dots:
		var d := at.distance_to(dot.pos)
		if d < limit:
			nearest = dot.unit
			limit = d
	return nearest


var cmd: SphereCommand
var _font: Font
var _btn: StyleBoxFlat
var stats: Dictionary = {}  # pips / clusters drawn last frame (tests, dev)
## [v6screens] The boxes drawn last frame, {name, rect, text_w}, so the layout audit
## (tools/ui_audit_run.gd) can check them like Controls: on screen, clear of the HUD and each other.
var panels: Array[Dictionary] = []
## [v8bot] The card's "how many robots" buttons drawn last frame: {"minus": Rect2, "plus": Rect2}.
var buttons: Dictionary = {}
var worker_rows: Dictionary = {}


func _ready() -> void:
	EventBus.hex_cleaned.connect(_on_clear)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # [v6screens] was set_anchors_preset: it kept a small size, so the top hints sat off the left edge
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_btn = UITheme.box(UITheme.TEAL, Color(UITheme.ICE, 0.45), 1)  # [v8bot] the - / + buttons


## Every box of this view is the HUD's own plate, denser: these hold more text.
func _plate(r: Rect2) -> void:
	ObjectiveCard.plate(self, r, 0.78)


## Screen position of a world point if the camera sees it (in front, above the horizon), else null.
static func screen_of(cam: Camera3D, surface: SphereSurface, p: Vector3) -> Variant:
	var c: Vector3 = cam.global_position
	if (p - c).dot(-cam.global_basis.z) <= 0.0:
		return null
	var cr: float = (c - surface.center).length()
	var dir_p: Vector3 = (p - surface.center).normalized()
	var dir_c: Vector3 = (c - surface.center).normalized()
	if dir_p.dot(dir_c) < surface.radius / maxf(cr, surface.radius + 0.01) - 0.002:
		return null  # past the horizon
	return cam.unproject_position(p)


## Pips -> clusters on a screen grid. Returns [{pos, n, role_counts, worst}] (tests use it).
static func cluster(points: Array, cell_px: float) -> Array:
	var cells: Dictionary = {}
	for pt: Dictionary in points:
		var sp: Vector2 = pt["pos"]
		var k := Vector2i(floori(sp.x / cell_px), floori(sp.y / cell_px))
		if not cells.has(k):
			cells[k] = {"pos": Vector2.ZERO, "n": 0, "roles": {}, "worst": 0}
		var cl: Dictionary = cells[k]
		cl["pos"] = (cl["pos"] as Vector2) + sp
		cl["unit"] = pt.get("unit", {})
		cl["n"] = int(cl["n"]) + 1
		(cl["roles"] as Dictionary)[pt["role"]] = int((cl["roles"] as Dictionary).get(pt["role"], 0)) + 1
		cl["worst"] = maxi(int(cl["worst"]), int(pt["state"]))
	var out: Array = []
	for k: Vector2i in cells:
		var cl: Dictionary = cells[k]
		cl["pos"] = (cl["pos"] as Vector2) / float(cl["n"])
		out.append(cl)
	return out


func _process(_d: float) -> void:
	var on: bool = cmd != null and cmd.is_active() and cmd.input_enabled and cmd.cam.input_enabled
	visible = on
	if not _finishes.is_empty():
		_age_finishes(_d, on)
	_opening = maxf(_opening - _d / 0.42, 0.0) if on and not Settings.reduced_motion else 0.0
	if on:
		queue_redraw()


## The key or button that opens and closes this view, as text ("B").
static func back_key(pad: bool) -> String:
	return key_name(back_event(pad), pad)


static func back_event(pad: bool) -> InputEvent:
	for ev: InputEvent in InputMap.action_get_events("open_juno") if InputMap.has_action("open_juno") else []:
		if pad and (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
			return ev
		if not pad and (ev is InputEventKey or ev is InputEventMouseButton):
			return ev
	return null


static func key_name(ev: InputEvent, pad: bool) -> String:
	if ev == null:
		return "J"
	return PadGlyphs.event_name(ev) if pad else Settings.event_label(ev)


## The hints are drawn, not made of Controls, so a key in them is held by one private-use
## character (KEY_MARK + its place in `keys`). _draw_line_keys draws its badge there, as
## PromptLabel does elsewhere; name_keys writes its name instead.
const KEY_MARK: int = 0xE000
const KEY_GAP: float = 2.0  ## clear of the words on each side of a badge


static func _mark(keys: Array[InputEvent], ev: InputEvent) -> String:
	keys.append(ev)
	return String.chr(KEY_MARK + keys.size() - 1)


static func name_keys(text: String, keys: Array[InputEvent], pad: bool) -> String:
	for i: int in keys.size():
		text = text.replace(String.chr(KEY_MARK + i), key_name(keys[i], pad))
	return text


## [text or InputEvent] pieces of a line, left to right.
static func _pieces(text: String, keys: Array[InputEvent]) -> Array:
	var out: Array = []
	var from := 0
	for i: int in text.length():
		var k := text.unicode_at(i) - KEY_MARK
		if k < 0 or k >= keys.size():
			continue
		if i > from:
			out.append(text.substr(from, i - from))
		out.append(keys[k])
		from = i + 1
	if from < text.length():
		out.append(text.substr(from))
	return out


static func _key_badge(ev: InputEvent) -> Dictionary:
	return PadGlyphs.badge(ev) if ev else {"shape": "key", "text": "J", "color": UITheme.CREAM, "dir": Vector2.ZERO}


static func line_width(face: Font, text: String, keys: Array[InputEvent], fs: int) -> float:
	var w := 0.0
	for piece: Variant in _pieces(text, keys):
		w += face.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if piece is String \
			else PromptGlyph.badge_w(_key_badge(piece), fs) + KEY_GAP * 2.0
	return w


func _draw_line_keys(at: Vector2, face: Font, text: String, keys: Array[InputEvent], fs: int, col: Color) -> void:
	for piece: Variant in _pieces(text, keys):
		if piece is String:
			draw_string(face, at, piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			at.x += face.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			continue
		var spec := _key_badge(piece)
		var w := PromptGlyph.badge_w(spec, fs)
		var h := float(PromptGlyph.badge_h(fs))
		var mid := at.y - fs * PromptGlyph.CAP * 0.5
		PromptGlyph.draw_badge(self, Rect2(Vector2(roundf(at.x + KEY_GAP), roundf(mid - h * 0.5)), Vector2(w, h)), spec, UITheme.CREAM, PromptGlyph.inner_px(fs))
		at.x += w + KEY_GAP * 2.0


## Wider than 16:9 the HUD's corners sit in a centred 16:9 frame (HUD._fit_safe): so do these boxes.
static func side_inset(view: Vector2) -> float:
	return floorf(maxf(0.0, (view.x - view.y * HudReadable.MAX_ASPECT) * 0.5))


## The card's lines for the hub in view: [{text, col, size, dot?}] (tests read it too). `bases`: the
## other bases' rows if they are known already.
static func card_lines(p_cmd: SphereCommand, available: float = INF, bases: Variant = null) -> Array:
	var crew: SphereCrew = p_cmd.crew
	var hub: int = p_cmd.view_hub()
	var out: Array = [{"text": TranslationServer.translate("ROBOT COMMAND"), "col": UITheme.ICE, "size": 13}]
	if crew.crossing and p_cmd.grid:
		var cell := p_cmd.hover_cell
		if cell < 0 and p_cmd.cam and p_cmd.cam.command_focus != Vector3.ZERO:
			cell = p_cmd.grid.cell_at(p_cmd.cam.command_focus)
		if p_cmd.in_signal(cell) and p_cmd.focus_in_signal():
			var bank: Dictionary = crew.crossing.town.section_progress(cell)
			if not bank.is_empty():
				out.append({"text": "%s   %d / %d" % [str(bank.name).to_upper(), bank.ok, bank.n], "col": UITheme.ICE, "size": 13, "head": true})
	if not p_cmd.focus_in_signal():
		out.append({"text": TranslationServer.translate("Signal %d%%") % 0, "col": UITheme.CREAM, "size": 16})
		return out
	var sum: Dictionary = CrewTalk.hub_summary(crew, hub)
	var n: int = int(sum["robots"])
	if n == 0:
		out.append({"text": TranslationServer.translate("No robots here yet."), "col": UITheme.CREAM, "size": 18})
		var site: int = 0 if hub == crew.hub_cell else crew.hubs.find(hub)
		if site >= 0:
			var next: String = TranslationServer.translate("Build a robot at the Bot Bay") if BotBay.built(str(site)) else TranslationServer.translate("Build the Bot Bay")
			out.append({"text": next, "col": UITheme.MUTED, "size": 16})
		_append_dispatch(out, crew, hub, available, bases)
		return out
	out.append({"text": TranslationServer.translate_plural("%d robot", "%d robots", n) % n, "col": UITheme.CREAM, "size": 20})
	if str(sum.get("delivery", "")) != "":
		out.append({"text": sum["delivery"], "col": BotBadge.AMBER, "size": 16})
	elif float(sum["active_hexes_per_hour"]) >= 1.0:
		out.append({"text": TranslationServer.translate("About %d hexes an hour") % roundi(float(sum["active_hexes_per_hour"])), "col": UITheme.GREEN, "size": 16})
	# Legend: one row per job the hub has robots for, with what they are doing.
	var by: Dictionary = {}
	var islands := false
	var needs_help := false
	for u: Dictionary in crew.hub_robots(hub):
		if is_same(u, crew.rescue):
			needs_help = true
			continue
		var r: String = str(u["role"])
		if r == "clean" and u["idle"] == "islands" and not CrewTalk.busy(u) and not crew.waits(u):
			islands = true
		if not by.has(r):
			by[r] = [0, 0, 0]
		by[r][0 if CrewTalk.busy(u) else 1] += 1  # [v8bot] busy, not the badge state: working while bales pile up is working
		# A Multibot assigned to clean can carry bales between sweeps.
		by[r][2] += (u.get("carry", []) as Array).size()
	for r: String in LEGEND_ORDER:
		if not by.has(r):
			continue
		var w: int = int(by[r][0])
		var idle: int = int(by[r][1])
		var what: String = CrewTalk.working_line(w, idle)
		if int(by[r][2]) > 0:
			what += " · %s %d" % [TranslationServer.translate("Bales in transit"), int(by[r][2])]
		out.append({"text": "%s: %s" % [TranslationServer.translate(str(ROLE_NAME[r])), what], "col": UITheme.CREAM, "size": 16,
			"job": r, "dot": ROLE_COL[r], "sel": r == p_cmd.role and p_cmd.roles().size() > 1})
	if needs_help:
		var help := TranslationServer.translate("1 stuck · Walk to Help") if p_cmd.worker_visible(crew.rescue) else TranslationServer.translate("1 stuck · Outside signal")
		out.append({"text": help, "col": Color("ff8664"), "size": 16})
	out.append_array(count_lines(p_cmd))  # [v8bot]
	if bool(sum["needs_hauler"]):
		out.append({"text": CrewTalk.pile_line(crew, hub), "col": BotBadge.AMBER, "size": 16})
	elif islands and int(by["clean"][0]) == 0:
		out.append({"text": TranslationServer.translate(CrewTalk.IDLE_LINE["islands"]), "col": BotBadge.AMBER, "size": 16})
	_append_dispatch(out, crew, hub, available, bases)
	return out


const HEAD_GAP := 6.0  ## air above a section of the card


static func _row_height(row: Dictionary) -> float:
	var fs := float(ReadableUI.px(int(row["size"])))
	return fs + 9.0 + (HEAD_GAP if row.has("head") else 0.0) + (maxf(0.0, BTN_H - fs - 4.0) if row.has("count") else 0.0)


## A requested worker may be sent to a yard outside the top five. Keep that
## assignment visible here after automatic hires rotate the delivery history.
static func _dispatch(crew: SphereCrew) -> Array:
	if not BotFabricator.local_orders(crew.planet_id) or not is_instance_valid(crew.world):
		return []
	var fab := BotFabricator.of(crew.world)
	if not fab:
		return []
	var order := fab.latest_request()
	if order.is_empty():
		return []
	var location := HubPlan.hub_name(crew.planet_id, int(order.site))
	if location.is_empty():
		location = TranslationServer.translate("Base %d") % (int(order.site) + 1)
	var kind := TranslationServer.translate(str(Economy.robots[order.type].name))
	return [
		{"text": "%s · %s" % [TranslationServer.translate("Bot Fabricator").to_upper(), kind], "col": UITheme.ICE, "size": 13, "head": true},
		{"text": "%s  →  %s" % [order.name, location], "col": UITheme.CREAM, "size": 16},
		{"text": fab.delivery_line(order), "col": UITheme.MUTED, "size": 15},
	]


static func _append_dispatch(out: Array, crew: SphereCrew, hub: int, available: float, known: Variant = null) -> void:
	var room := available - 14.0
	for row: Dictionary in out:
		room -= _row_height(row)
	var news := _dispatch(crew)
	var bases: Array = other_bases(crew, hub) if known == null else known
	var needed := 0.0
	for row: Dictionary in news:
		needed += _row_height(row)
	# Reserve room for the most urgent other base, even on short displays.
	var minimum := _row_height(bases[0]) + _row_height(bases[1]) if bases.size() >= 2 else 0.0
	if room >= needed + minimum:
		out.append_array(news)
		room -= needed
	if room < minimum:
		return
	for row: Dictionary in bases:
		room -= _row_height(row)
		if room < 0.0:
			break
		out.append(row)


## [v8bot] With a zone painted for the job in view: "Robots here: 2 of 3" (drawn with - and +
## buttons), what the called robots are doing, and how to change the count.
static func count_lines(p_cmd: SphereCommand) -> Array:
	if not p_cmd.zone_here():
		return []
	var ct: Array[int] = p_cmd.count_now()
	if ct[1] <= 0:
		return []
	var txt: String = TranslationServer.translate("Robots here: all %d") % ct[1] if ct[0] == 0 \
		else TranslationServer.translate("Robots here: %d of %d") % [ct[0], ct[1]]
	var zc: Dictionary = p_cmd.crew.zone_crew(p_cmd.role, p_cmd.view_hub())
	var out: Array = [{"text": txt, "col": UITheme.CREAM, "size": 18, "count": true}]
	out.append({"text": TranslationServer.translate("%d on the way, %d working here") % [int(zc["coming"]), int(zc["working"])],
		"col": UITheme.GREEN, "size": 15})
	if ct[1] > 1:
		out.append({"text": TranslationServer.translate("D-pad left / right: how many come") if p_cmd.using_pad
			else TranslationServer.translate("Click - or + to choose how many come"), "col": UITheme.MUTED, "size": 14})
	return out


## [v6crew] The other bases with robots, one short row each, so one glance shows the whole crew:
## a header and up to MAX_OTHER rows. Missing drivers first, then overloaded yards and large crews.
const MAX_OTHER: int = 5


## The rows as drawn, counted twice a second: each one reads every robot of the planet and all the
## bales waiting at its base, and the card asked for all of them again for every frame.
const OTHERS_EVERY_MS: int = 500
var _others: Array = []
var _others_hub: int = -1
var _others_ms: int = -OTHERS_EVERY_MS


func _others_now() -> Array:
	var hub := cmd.view_hub()
	var now := Time.get_ticks_msec()
	if hub != _others_hub or now - _others_ms >= OTHERS_EVERY_MS:
		_others_hub = hub
		_others_ms = now
		_others = other_bases(cmd.crew, hub)
	return _others


static func other_bases(crew: SphereCrew, here: int) -> Array:
	var rows: Array = []
	for i: int in crew.hubs.size():
		var h: int = crew.hubs[i]
		if h == here:
			continue
		var sum: Dictionary = CrewTalk.hub_summary(crew, h)
		if int(sum["robots"]) > 0:
			rows.append({"i": i, "n": int(sum["robots"]), "w": int(sum["working"]),
				"drivers": int(sum["drivers"]), "missing": bool(sum["missing_driver"]),
				"delivery": sum.get("delivery", ""), "waiting": int(sum["bales_waiting"])})
	if rows.is_empty():
		return []
	# A lone cleaner with no deliveries must remain visible among larger crews.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["missing"] != b["missing"]:
			return bool(a["missing"])
		var wa := int(a["waiting"]) if a["delivery"] != "" else 0
		var wb := int(b["waiting"]) if b["delivery"] != "" else 0
		return wa > wb if wa != wb else int(a["n"]) > int(b["n"]))
	var out: Array = [{"text": TranslationServer.translate("OTHER BASES"), "col": UITheme.ICE, "size": 13, "head": true}]
	for r: Dictionary in rows.slice(0, MAX_OTHER):
		var nm: String = HubPlan.hub_name(crew.planet_id, int(r["i"]))
		if nm == "":
			nm = TranslationServer.translate("Base %d") % (int(r["i"]) + 1)
		if r["delivery"] != "":
			if int(r["drivers"]) > 0:
				nm += " · %s %d" % [TranslationServer.translate("Haulers"), int(r["drivers"])]
			out.append({"text": "%s · %s" % [nm, r["delivery"]], "col": BotBadge.AMBER, "size": 15})
			continue
		var n: int = int(r["n"])
		out.append({"text": "%s: %s, %s" % [nm, TranslationServer.translate_plural("%d robot", "%d robots", n) % n,
			TranslationServer.translate("%d working") % int(r["w"])], "col": UITheme.CREAM, "size": 15})
	return out


## How to paint and direct one robot, for the device in use.
static func hint_lines(p_cmd: SphereCommand, _mac: bool = OS.get_name() == "macOS") -> Array:
	var keys: Array[InputEvent] = []
	return marked_hints(p_cmd, keys).map(func(line: String) -> String: return name_keys(line, keys, p_cmd.using_pad))


## The same lines with a mark for each key, which is added to `keys`.
static func marked_hints(p_cmd: SphereCommand, keys: Array[InputEvent]) -> Array:
	var pad: bool = p_cmd.using_pad
	var what: String = TranslationServer.translate(str(PAINT_WHAT.get(p_cmd.role, PAINT_WHAT["clean"])))
	# The zone can survive Continue or disappear in a single erase.
	if p_cmd.zone_here():
		what = TranslationServer.translate("Your robots will work here first.")
	if p_cmd.beyond_signal or not p_cmd.focus_in_signal():
		what = p_cmd.signal_hint()
	if p_cmd.drag_role != "":
		return [TranslationServer.translate(str(ROLE_NAME[p_cmd.drag_role])), TranslationServer.translate("Release here to work the selection, or drag to a hex."), ""]
	if not p_cmd.drag_worker.is_empty():
		var action := TranslationServer.translate("Drag to a hex with work.")
		if p_cmd.crew and is_same(p_cmd.drag_worker, p_cmd.crew.rescue):
			action = TranslationServer.translate("Release to mark my spot. Walk up to free me.")
		elif p_cmd.crew and is_same(p_cmd.drag_worker, p_cmd.crew.hiccup):
			action = CrewTalk.line(p_cmd.crew, p_cmd.drag_worker)
		elif p_cmd.drag_worker.role == "haul" or p_cmd.drag_worker.mode not in ["go", "work", "idle"]:
			action = TranslationServer.translate("This robot is busy.")
		elif p_cmd.beyond_signal:
			action = p_cmd.signal_hint()
		return [str(p_cmd.drag_worker.name), action, ""]
	if not p_cmd.dispatch_hint.is_empty() and p_cmd.drag_worker.is_empty():
		what = p_cmd.dispatch_hint
	var how: String
	if pad:
		how = TranslationServer.translate("Hold %s to paint   Hold %s to erase   %s to go back") % [
			_mark(keys, Settings.binding("cmd_paint", true)), _mark(keys, Settings.binding("cmd_erase", true)), _mark(keys, back_event(true))]
	else:  # only the mouse and the key that opened the view: no other key is ever named on screen
		how = TranslationServer.translate("Click to select   ·   Right-click to undo   ·   Drag to pan   ·   %s to go back") % _mark(keys, back_event(false))
	var controls := PackedStringArray()
	var binding := SphereCommand.dispatch_binding(pad)
	if not pad:
		if p_cmd.crew and not p_cmd.crew.hub_robots(p_cmd.view_hub()).is_empty():
			controls.append(TranslationServer.translate("Drag a robot to a hex to send it there"))
	elif binding:
		var label := _mark(keys, binding)
		if binding is InputEventJoypadButton and binding.button_index in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
			controls.append(TranslationServer.translate("Click %s to send the nearest robot") % label)
		else:
			controls.append(TranslationServer.translate("%s · Send nearest robot") % label)
	var role_key := Settings.binding("cmd_next_role", pad)
	if p_cmd.roles().size() > 1 and role_key:
		var next := _mark(keys, role_key)
		controls.append(TranslationServer.translate("%s · Next job") % next)
	return [what, how, "   ".join(controls)]


func _text(pos: Vector2, text: String, fs: int, col: Color, centred: bool = false) -> float:
	fs = ReadableUI.px(fs)
	var tw: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var at: Vector2 = pos - Vector2(tw.x * 0.5, 0) if centred else pos
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.03, 0.03, 0.04, 0.85))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return tw.x


func _hex(cam: Camera3D, surf: SphereSurface, c: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for d: Vector3 in cmd.grid.corners(c):
		var sp: Variant = screen_of(cam, surf, surf.ground(d))
		if sp == null:
			return PackedVector2Array()
		out.append(sp)
	# Steep terrain can project corners out of order during the camera transition.
	if out.size() < 3:
		return PackedVector2Array()
	var hull := Geometry2D.convex_hull(out)
	if hull.size() < 4:
		return PackedVector2Array()
	hull.resize(hull.size() - 1)
	return hull


## [O056] The four side planes of the pyramid of rays through `rect` (outward normals). A ground
## point whose screen position lies in `rect` is inside it, so a hex whose centre lies more than
## HEX_SLACK_M outside any plane has no corner in `rect`: the paint loop's on-screen test
## (poly[0] in the same rect) cannot pass. Empty when the camera is not set up (no shortcut).
const HEX_SLACK_M: float = 15.0  # > any hex's centre-to-corner distance (10 m hexes: about 6 m)


static func view_pyramid(cam: Camera3D, rect: Rect2) -> Array[Plane]:
	var out: Array[Plane] = []
	if cam == null or not cam.is_inside_tree():
		return out
	var o := cam.project_ray_origin(rect.get_center())
	var pts: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var rays: Array[Vector3] = []
	for p: Vector2 in pts:
		rays.append(cam.project_ray_normal(p))
	var inside := cam.project_ray_normal(rect.get_center())
	for i: int in 4:
		var n := rays[i].cross(rays[(i + 1) % 4]).normalized()
		if n.dot(inside) > 0.0:
			n = -n
		out.append(Plane(n, o))
	return out


static func outside_view(planes: Array[Plane], p: Vector3) -> bool:
	for pl: Plane in planes:
		if pl.distance_to(p) > HEX_SLACK_M:
			return true
	return false


var _opening := 0.0


func open_survey() -> void:
	_opening = 0.0 if Settings.reduced_motion else 1.0
	Audio.play("focus", 1.32, -11.0, 0.0)


## Clean share and hexes, in the words of the survey map: "0.4% clean  ·  3 of 743 hexes".
static func clean_text(counts: Vector2i) -> String:
	if counts.y <= 0:
		return ""
	return _clean_line(float(counts.x) / counts.y, counts.x, counts.y)


static func _clean_line(share: float, done: int, of: int) -> String:
	return TranslationServer.translate("%s%% clean") % HUD.fmt_area_pct(share) + "  ·  " \
		+ TranslationServer.translate("%s of %s hexes") % [GlobeView._num(done), GlobeView._num(of)]


## The planet's lines: [heading, text]. Until its goal (Homeward.leave_pct on the base areas, the
## HUD's %) is met, the hexes count toward that goal, not toward every hex on the globe.
static func planet_lines(name: String, counts: Vector2i, goal: float, met: bool) -> Array[String]:
	if counts.y <= 0:
		return []
	if goal <= 0.0 or met:
		return [name, clean_text(counts)]
	var need := ceili(goal * counts.y - 1e-9)
	if counts.x >= need:  # clean enough: what is still missing (the story, a repair) is on the goals card
		return [name, clean_text(counts)]
	return [TranslationServer.translate("%s · Goal %d%% clean") % [name, roundi(goal * 100.0)],
		_clean_line(float(counts.x) / counts.y, mini(counts.x, need), need)]


func _draw() -> void:
	if cmd == null or cmd.cam == null or cmd.cam.camera == null or cmd.crew == null:
		return
	if _font == null:
		_font = get_theme_default_font()
	var cam: Camera3D = cmd.cam.camera
	var crew: SphereCrew = cmd.crew
	panels.clear()  # [v6screens]
	var surf: SphereSurface = cmd.surface
	# [v7look] A light shade over the world: from Command height the dusty ground and paper litter
	# wash out to pale cream, and the painted hexes and robot marks drowned in it.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.24))
	_draw_coverage(cam, surf)
	var ob := crew.world.get("objectives") as Objectives if is_instance_valid(crew.world) else null
	var orbit := crew.world.get("orbit") as SliceOrbit if is_instance_valid(crew.world) else null
	var bank := ""
	var yard := -1
	var survey: SiteManager
	if ob and not ob.guide_off():
		if crew.crossing and ob._river_id in ["wend_east", "wend_west", "wend_approach"]:
			bank = ob._river_id
		elif ob.survey_yard >= 0 and orbit and orbit.globe and orbit.globe.site_manager:
			yard = ob.survey_yard
			survey = orbit.globe.site_manager
		elif ob.survey_target > 0.0:
			survey = ob._survey
	_draw_survey(cam, surf, crew, bank, survey, yard)
	if _opening > 0.0:
		var radius := size.length() * 0.55 * (1.0 - _opening * _opening)
		for i: int in 3:
			draw_arc(size * 0.5, maxf(0.1, radius - i * 6), 0, TAU, 96, Color(0.27, 0.94, 1.0, _opening * (0.65 - 0.2 * i)), 2.0 + i * 3, true)
	# Painted zones, every job: filled hexes (the job being painted on top and brighter).
	var drawn: int = 0
	var shapes: bool = Settings.show_shapes()  # each job's own mark and hatch beside its colour
	var view_planes := view_pyramid(cam, Rect2(Vector2(-80, -80), size + Vector2(160, 160)))
	var order: Array = crew.zones.keys()
	order.erase(cmd.role)
	order.append(cmd.role)
	for r: Variant in order:
		var zone: Dictionary = crew.zones.get(r, {})
		var zc: Color = ROLE_COL.get(str(r), Color.WHITE)
		var sel: bool = str(r) == cmd.role
		for c: int in zone:
			if not cmd.in_signal(c):
				continue
			if r == "clean" and crew.zone_cell_done("clean", c):
				continue
			if drawn > 900:
				break
			if outside_view(view_planes, surf.ground(cmd.grid.centers[c])):
				continue  # [O056] cannot pass the test below; skips six projections and a hull
			var poly: PackedVector2Array = _hex(cam, surf, c)
			if poly.size() < 3 or not Rect2(Vector2(-80, -80), size + Vector2(160, 160)).has_point(poly[0]):
				continue
			drawn += 1
			draw_colored_polygon(poly, Color(zc, 0.34 if sel else 0.16))
			if shapes:
				RoleMark.hatch_zone(self, poly, str(r), Color(zc, 0.7 if sel else 0.4))
			poly.append(poly[0])
			draw_polyline(poly, Color(zc, 0.9 if sel else 0.45), 2.0 if sel else 1.2, true)
	var zcol: Color = ROLE_COL.get(cmd.role, Color.WHITE)
	if cmd.can_highlight(cmd.hover_cell):  # the hex under the cursor
		var hp: PackedVector2Array = _hex(cam, surf, cmd.hover_cell)
		if hp.size() >= 3:
			# [v6crew] an unpainted hex under the cursor shows what a click does: it fills in the job's colour
			if not (crew.zones.get(cmd.role, {}) as Dictionary).has(cmd.hover_cell):
				draw_colored_polygon(hp, Color(zcol, 0.22))
			hp.append(hp[0])
			draw_polyline(hp, Color(1, 1, 1, 0.95), 3.0, true)
			draw_polyline(hp, Color(zcol, 0.95), 1.5, true)
	if not _finishes.is_empty():
		_draw_finishes(cam, surf)
	# Bales waiting for a Haul Bug: small squares.
	var nb: int = 0
	for b: Dictionary in crew.bales:
		if not cmd.in_signal(int(b["cell"])):
			continue
		if nb > 250:
			break
		var bd: Vector3 = b.get("dir", cmd.grid.centers[int(b["cell"])])
		var bs: Variant = screen_of(cam, surf, surf.ground(bd))
		if bs != null:
			nb += 1
			draw_rect(Rect2((bs as Vector2) - Vector2(3, 3), Vector2(6, 6)), Color(0.86, 0.8, 0.66, 0.9))
			draw_rect(Rect2((bs as Vector2) - Vector2(3, 3), Vector2(6, 6)), Color(0.1, 0.09, 0.08, 0.9), false, 1.0)
	# Robots: 0 working, 1 resting, 2 needs help / stuck.
	var pts: Array = []
	for u: Dictionary in crew.robots():
		if not cmd.worker_visible(u):
			continue
		var p: Vector3 = (u["bot"] as SphereBot).global_position if u["bot"] != null else surf.ground(crew.unit_dir(u))
		var sp: Variant = screen_of(cam, surf, p + surf.up_at(p) * 0.8)
		if sp == null:
			continue
		var st: int = CrewTalk.state(crew, u)
		var state: int = 2 if crew.is_stuck(u) or st == CrewTalk.HELP else (1 if st == CrewTalk.IDLE else 0)
		pts.append({"unit": u, "pos": sp, "role": str(u["role"]), "state": state})
	dots.clear()
	var groups: Array = cluster(pts, CLUSTER_PX)
	var nclusters: int = 0
	for cl: Dictionary in groups:
		var best: String = "clean"
		var bn: int = -1
		for r: String in cl["roles"]:
			if int(cl["roles"][r]) > bn:
				bn = int(cl["roles"][r])
				best = r
		var col: Color = ROLE_COL.get(best, Color.WHITE)
		var pos: Vector2 = cl["pos"]
		if cl.n == 1:
			dots.append({"pos": pos, "unit": cl.unit})
		var worst: int = int(cl["worst"])
		if int(cl["n"]) == 1:
			draw_circle(pos, PIP_R + 2.5, Color(0, 0, 0, 0.7))
			if shapes and worst == 1:  # resting: the mark alone, no disc
				RoleMark.draw(self, best, pos, PIP_R * 0.8, BotBadge.GREY)
			elif shapes:
				RoleMark.token(self, best, pos, PIP_R, col)
			else:
				draw_circle(pos, PIP_R, BotBadge.GREY if worst == 1 else col)
			if worst == 0:
				draw_arc(pos, PIP_R + 4.0, 0.0, TAU, 24, Color(col, 0.6), 1.6, true)
			elif worst == 1 and not shapes:
				draw_circle(pos, PIP_R * 0.45, col)
		else:
			nclusters += 1
			var r: float = clampf(8.0 + sqrt(float(cl["n"])) * 2.2, 9.0, 22.0)
			var fs: int = ReadableUI.px(13 if r < 14.0 else 15)
			r *= Settings.text_factor()
			draw_circle(pos, r + 1.5, Color(0, 0, 0, 0.55))
			draw_circle(pos, r, Color(col, 0.88))
			var txt: String = str(int(cl["n"]))
			var tw: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			draw_string(_font, pos + Vector2(-tw.x * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.06, 0.07))
			if shapes:  # the commonest job, on the cluster's shoulder
				var shoulder: Vector2 = pos + Vector2(0.8, -0.8) * r
				draw_circle(shoulder, 7.5, Color(0, 0, 0, 0.8))
				RoleMark.draw(self, best, shoulder, 5.0, col)
		if worst == 2:
			var rr: float = PIP_R + 4.0 if int(cl["n"]) == 1 else 24.0 * Settings.text_factor()
			draw_arc(pos, rr, 0.0, TAU, 24, BotBadge.AMBER, 2.2, true)
			_text(pos + Vector2(0, -rr - 3.0), "!", 18, BotBadge.AMBER, true)
	stats = {"robots": pts.size(), "marks": groups.size(), "clusters": nclusters, "zone_hexes": drawn}
	if (cmd.drag_role != "" or not cmd.drag_worker.is_empty()) and cmd._map_dragging:
		var end := cmd._map_last
		var col := Color.CYAN if cmd.hover_cell >= 0 else BotBadge.AMBER
		draw_line(cmd._map_origin, end, Color(col, 0.2), 6.0, true)
		draw_dashed_line(cmd._map_origin, end, col, 2.0, 8.0, true, true)
		draw_arc(end, 11, 0, TAU, 32, col, 2.0, true)
		var slash := drop_slash(cmd.hover_cell, end)
		if not slash.is_empty():
			draw_line(slash[0], slash[1], RoleMark.INK, 4.0, true)
			draw_line(slash[0], slash[1], col, 2.0, true)
	# The card (left, under the cube counter) and the paint hints (top centre, clear of the HUD).
	var hud := crew.world.get("hud") as HUD if is_instance_valid(crew.world) else null
	var wallet := hud.top_left_rect() if hud else Rect2()
	var keys: Array[InputEvent] = []
	var hints: Array = marked_hints(cmd, keys)
	var side := side_inset(size)
	var left := wallet.end.x + 12.0
	var room := size.x - side - left - 48.0
	var face := _font
	var big := ReadableUI.px(TITLE_PX)
	var small := ReadableUI.px(HINT_PX)
	if _hint_width(face, hints, keys, big, small) > room:
		face = UITheme.face("cond_semibold")
		big = mini(big, maxi(TITLE_PX, ReadableUI.fit_px(face, str(hints[0]), TITLE_PX, room)))
		while small > HINT_PX and maxf(line_width(face, hints[1], keys, small), line_width(face, hints[2], keys, small)) > room:
			small -= 1
	var w0 := face.get_string_size(hints[0], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var w1 := line_width(face, hints[1], keys, small)
	var w2 := line_width(face, hints[2], keys, small)
	var hint_width := maxf(maxf(w0, w1), w2)
	var more := small - HINT_PX  # what larger text adds to each line
	var more0 := big - TITLE_PX
	var bw := hint_width + 36.0
	var mid_x := maxf(size.x * 0.5, left + bw * 0.5)
	var top := JunoHub.inset  # under Juno's tabs
	var hint_box := Rect2(Vector2(mid_x - bw * 0.5, 16 + top), Vector2(bw, 90 + more0 + 2 * more if w2 > 0 else 64 + more0 + more))
	# Reserve both wallet rows so a Parts payment won't move the controls.
	# Keep a strip below the card for hover text on narrow displays.
	var origin := Vector2(22 + side, maxf(112.0, wallet.end.y + 8.0))
	if JunoHub.inset > 0.0 and hint_box.position.x < origin.x + CARD_W * Settings.text_factor():  # his tabs push the hints down to the card
		origin.y = maxf(origin.y, hint_box.end.y + 8.0)
	var progress: Array = []
	if yard >= 0:
		var count := ob.survey_work
		progress.append({"text": tr("Goal area") + "  ·  %d / %d" % [count.x, count.y], "col": Color("#ffcb61"), "size": 16, "mark": Survey.GOAL})
	elif survey:
		var goal_text := tr("Base areas") + "  ·  " + str(Objectives.survey_progress(survey.live_counts(), ob.survey_target, false)[1])
		progress.append({"text": goal_text, "col": Color("#ffcb61"), "size": 16, "mark": Survey.GOAL})
	if orbit and orbit.globe and orbit.globe.site_manager:
		var sm := orbit.globe.site_manager
		if sm.cells and sm.cells.world_counts.y > 0:
			var k := Homeward.current_planet()
			var goal := Homeward.leave_pct(k) if k >= 0 else 0.0
			var planet := planet_lines(Homeward.planet_name(k), sm.live_counts(), goal, goal > 0.0 and Homeward.leave_ready(k))
			if not planet.is_empty():
				progress.append({"text": planet[0].to_upper(), "col": UITheme.ICE, "size": 13, "head": true})
				progress.append({"text": planet[1], "col": UITheme.CREAM, "size": 16})
			# Anchor local progress to Lumi, independent of where Juno pans.
			if is_instance_valid(cmd.cam.target):
				var cell := sm.grid.cell_at(surf.up_at(cmd.cam.target.global_position))
				var site := sm.region_at(cell, yard)
				if site >= 0:
					var local := clean_text(sm.region_counts(site))
					if not local.is_empty():
						progress.append({"text": HubPlan.hub_name(crew.planet_id, site).to_upper(), "col": UITheme.ICE, "size": 13, "head": true})
						progress.append({"text": local, "col": UITheme.CREAM, "size": 16})
	var available := size.y - origin.y - 96.0
	for line: Dictionary in progress:
		available -= _row_height(line)
	var lines: Array = card_lines(cmd, available, _others_now())
	lines.append_array(progress)
	var key := [
		{"text": tr("Dirty"), "col": UITheme.ICE, "size": 14, "mark": Survey.DIRTY},
		{"text": tr("Clean"), "col": Color("#dcfff6"), "size": 14, "mark": Survey.CLEAN}]
	if bank != "":
		key.append({"text": tr("Goal area"), "col": Color("#ffcb61"), "size": 14, "mark": Survey.GOAL})
	var needed := 54.0
	for row: Dictionary in lines + key:
		needed += _row_height(row)
	if origin.y + needed <= size.y:
		lines.append_array(key)
	var cw: float = 0.0
	var ch: float = 14.0
	for l: Dictionary in lines:
		cw = maxf(cw, _font.get_string_size(str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, ReadableUI.px(int(l["size"]))).x + (22.0 if l.has("dot") or l.has("mark") else 0.0) + (24.0 if l.has("job") and l.job != "haul" else 0.0) + (2.0 * BTN_W + 8.0 if l.has("count") else 0.0))
		ch += _row_height(l)
	var card := Rect2(origin, Vector2(cw + 32.0, ch))
	_plate(card)
	panels.append({"name": "card", "rect": card, "text_w": cw})
	var y: float = origin.y + 10.0
	worker_rows.clear()
	buttons.clear()  # [v8bot]
	for l: Dictionary in lines:
		var fs2: int = ReadableUI.px(int(l["size"]))
		y += fs2 + 2.0 + (HEAD_GAP if l.has("head") else 0.0)
		var x: float = origin.x + 16.0
		if l.has("count"):  # [v8bot] [-] Robots here: 2 of 3 [+]
			var tw2: float = _font.get_string_size(str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			var by: float = y - fs2 * 0.33 - BTN_H * 0.5
			buttons["minus"] = Rect2(Vector2(x, by), Vector2(BTN_W - 8.0, BTN_H))
			buttons["plus"] = Rect2(Vector2(x + BTN_W + tw2 + 8.0, by), Vector2(BTN_W - 8.0, BTN_H))
			for k: String in buttons:
				var br: Rect2 = buttons[k]
				draw_style_box(_btn, br)
				var sym: String = "-" if k == "minus" else "+"
				_text(br.get_center() + Vector2(0, 7), sym, 20, UITheme.CREAM, true)
			draw_string(_font, Vector2(x + BTN_W, y), str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, l["col"])
			y += 7.0 + maxf(0.0, BTN_H - fs2 - 4.0)
			continue
		if l.has("mark"):
			var pt := Vector2(x + 6, y - 5)
			if l.mark == Survey.DIRTY or l.mark == Survey.GOAL:
				draw_circle(pt, 6.0, Color(l.col, 0.55), true, -1, true)
			draw_arc(pt, 7, 0, TAU, 7, Color(l.col, 0.45 if l.mark == Survey.CLEAN else 1.0), 1.8, true)
			var inset := goal_inset(l.mark)
			if inset > 0.0:
				draw_arc(pt, 7.0 * inset, 0, TAU, 7, RoleMark.INK, 1.8, true)
			x += 22
		if l.has("dot"):
			if l.has("job") and l.job != "haul":
				var row := Rect2(x - 6, y - fs2 - 1, cw + 12, fs2 + 7)
				worker_rows[l.job] = row
				var hot: bool = cmd.drag_role == l.job or row.has_point(get_local_mouse_position())
				var accent := UITheme.ICE
				draw_rect(row, Color(accent, 0.25 if hot else 0.10))
				var tip := Vector2(row.end.x - 9, row.get_center().y)
				draw_polyline(PackedVector2Array([tip + Vector2(-5,-5), tip, tip + Vector2(-5,5)]), accent, 2.0, true)
			if bool(l.get("sel", false)):
				draw_circle(Vector2(x + 6.0, y - fs2 * 0.33), 9.0, Color(1, 1, 1, 0.9))
			if shapes and l.has("job"):
				RoleMark.token(self, str(l["job"]), Vector2(x + 6.0, y - fs2 * 0.33), 7.5, l["dot"])
			else:
				draw_circle(Vector2(x + 6.0, y - fs2 * 0.33), 6.5, l["dot"])
			x += 22.0
		draw_string(_font, Vector2(x, y), str(l["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, l["col"])
		y += 7.0
	_plate(hint_box)
	panels.append({"name": "hints", "rect": hint_box, "text_w": hint_width})
	var dot := Vector2(mid_x - w0 * 0.5 - 4.0, 36 + more0 * 0.6 + top)
	if shapes:
		RoleMark.token(self, cmd.role, dot, 8.0, zcol)
	else:
		draw_circle(dot, 7.0, zcol)
	draw_string(face, Vector2(mid_x - w0 * 0.5 + 10.0, 43 + more0 + top), str(hints[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, big, UITheme.CREAM)
	var quiet := Color(UITheme.CREAM, 0.86)
	_draw_line_keys(Vector2(mid_x - w1 * 0.5, 68 + more0 + more + top), face, hints[1], keys, small, quiet)
	if w2 > 0:
		_draw_line_keys(Vector2(mid_x - w2 * 0.5, 94 + more0 + 2 * more + top), face, hints[2], keys, small, quiet)
	# The robot under the cursor says what it is doing.
	if cmd.drag_role == "" and cmd.drag_worker.is_empty() and not cmd.hover_unit.is_empty():
		var hu: Dictionary = cmd.hover_unit
		var hp3: Vector3 = surf.ground(crew.unit_dir(hu))
		var hs: Variant = screen_of(cam, surf, hp3 + surf.up_at(hp3) * 0.8)
		if hs != null:
			var line: String = CrewTalk.look_text(crew, hu)
			var job_keys: Array[InputEvent] = []
			if not crew.waits(hu) and hu.role != "haul" and hu.mode in ["go", "work", "idle"] and not cmd.centered() and is_same(worker_at(hs), hu):
				line += "  ·  " + tr("Drag to a hex with work.")
			if hu.type == "multibot" and CrewTalk.reassign_block(crew, hu) == "":
				var job_key := SphereCommand.job_binding(cmd.using_pad)
				if not cmd.centered():
					line += "  ·  " + tr("Click to change its job.")
				elif job_key and cmd.using_pad:
					line += "  ·  " + tr("%s to change its job.") % _mark(job_keys, job_key)
			var px: int = ReadableUI.px(16)
			var w: float = line_width(_font, line, job_keys, px)
			var box := _look_rect(hs, w, size, card)
			_plate(box)
			panels.append({"name": "look", "rect": box, "text_w": w})
			_draw_line_keys(box.position + Vector2(8, 3 + px), _font, line, job_keys, px, UITheme.CREAM)

	_draw_flag_controls()
	_draw_navigation(cam, surf, crew)


## How tall Lumi (1.4 m) stands on screen from here, in pixels, whichever way the camera tips.
static func lumi_px(cam: Camera3D, at: Vector3, view_h: float) -> float:
	return 1.4 / maxf(cam.global_position.distance_to(at) * tan(deg_to_rad(cam.fov) * 0.5) * 2.0, 0.01) * view_h


func _draw_navigation(cam: Camera3D, surf: SphereSurface, crew: SphereCrew) -> void:
	var pilot := cmd.cam.target
	if not is_instance_valid(pilot) or not is_instance_valid(crew.world):
		return
	var here := pilot.global_position
	var grow := ReadableUI.drawn()  # the badges here are the HUD's own, at its size
	var spot: Variant = screen_of(cam, surf, here)
	if spot is Vector2 and Rect2(Vector2.ZERO, size).has_point(spot):
		# Lumi's own mark, as on the map. Close by it goes: there he is.
		var ahead := Vector2.ZERO
		var motor: Object = pilot.get("sphere_motor") as Object
		if motor:
			var before: Variant = screen_of(cam, surf, here + (motor.get("fwd") as Vector3))
			if before is Vector2:
				ahead = (before as Vector2) - (spot as Vector2)
		LumiMark.draw(self, spot, ahead, LumiMark.fade(lumi_px(cam, here, size.y)), grow)

	var avoid: Array[Rect2] = []
	for panel: Dictionary in panels:
		avoid.append(panel.rect.grow(14))
	var hud := crew.world.get("hud") as HUD
	if hud:
		for r: Rect2 in hud.guide_panels():
			avoid.append(r.grow(14))
	if spot is Vector2:
		avoid.append(Rect2(spot - Vector2(16, 16), Vector2(32, 32)))
	_draw_flag(cam, surf, here, spot, avoid)
	if not crew.rescue.is_empty():
		_draw_event(cam, surf, here, surf.ground(crew.unit_dir(crew.rescue)), Color("ff8664"), avoid, tr("Help") + " ")
	var events := crew.world.get("events") as WorldEvents
	if events and events.marker_pos() is Vector3:
		_draw_event(cam, surf, here, events.marker_pos(), events.active.get("color", UITheme.GOLD), avoid)
	var objectives := crew.world.get("objectives") as Objectives
	if not objectives or not objectives.waypoint or objectives.guide_off():
		return
	var target: Variant = objectives.waypoint.command_target()
	if target is Vector3 and objectives.waypoint.station_marker():
		target = objectives.waypoint._bench_anchor
	var home := Waypoint.home_site(crew.world.get("orbit") as SliceOrbit)
	if home != Vector3.ZERO and OrbitUp.ground_dist(here, home) >= Waypoint.HOME_GOAL_M and (
			not target is Vector3 or OrbitUp.ground_dist(target, home) >= 24.0):
		var slot := Waypoint.Badge.home_slot(Rect2(Vector2.ZERO, size), avoid)
		var toward := Waypoint.home_direction(here, home, cam.global_basis)
		if slot.is_finite() and not toward.is_zero_approx():
			draw_set_transform(slot, 0.0, Vector2.ONE * grow)
			Waypoint.Badge.draw_home(self, _font, Waypoint.Badge.distance_text(OrbitUp.ground_dist(here, home)), toward)
			draw_set_transform(Vector2.ZERO)
			avoid.append(Waypoint.Badge.strip_box(slot))
	if not target is Vector3:
		return
	var metres := OrbitUp.ground_dist(here, target)
	if metres <= Waypoint.NEAR_M:
		return
	var frame := Rect2(Vector2.ZERO, size).grow(-48)
	var covered := cmd.coverage == null or cmd.in_signal(cmd.grid.cell_at(surf.up_at(target)))
	var projected: Variant = screen_of(cam, surf, target) if covered else null
	var local := cam.to_local(target)
	var direction := Vector2(local.x, -local.y)
	if spot is Vector2 and frame.has_point(spot):
		# On the globe the initial bearing follows the tangent at Lumi.
		var aim := objectives.waypoint.walk_heading(here, target)
		var tangent := (aim - here).slide(surf.up_at(here))
		direction = Vector2(tangent.dot(cam.global_basis.x), -tangent.dot(cam.global_basis.y))
		if projected is Vector2 and aim == target:
			direction = projected - spot
	if direction.is_zero_approx():
		direction = Vector2.UP
	var outside := projected == null or not frame.has_point(projected)
	var at := route_pin(frame, spot, projected, direction, covered)
	if spot is Vector2 and frame.has_point(spot):
		if at.distance_to(spot) > 84.0:
			_draw_bearing(spot, direction.normalized(), avoid)
		if outside:
			avoid.append(Rect2(spot - Vector2(23, 23), Vector2(46, 46)))
	at = Waypoint.Badge.clear_position(at, frame, avoid)
	if not at.is_finite():
		return
	draw_set_transform(at, 0.0, Vector2.ONE * grow)
	Waypoint.Badge.draw_badge(self, objectives.waypoint.station_marker(), false)
	draw_set_transform(Vector2.ZERO)
	var above := outside and direction.normalized().y > 0.55
	var distance := Waypoint.Badge.distance_text(metres)
	var title := objectives.waypoint._destination_name(target)
	var caption := title + "  ·  " + distance
	var label := Rect2()
	if not title.is_empty():
		var width := ceilf(_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, ReadableUI.px(16)).x) + 20
		label = destination_box(at, above, width, size, avoid)
	if label.has_area():
		_plate(label)
		draw_string(_font, label.position + Vector2(0, 3 + ReadableUI.px(16)), caption, HORIZONTAL_ALIGNMENT_CENTER,
				label.size.x, ReadableUI.px(16), Waypoint.Badge.GOLD)
	else:
		draw_set_transform(at - Vector2(0, 58) * grow if above else at, 0.0, Vector2.ONE * grow)
		Waypoint.Badge.draw_distance(self, _font, distance)
	if outside:
		draw_set_transform(at, direction.angle(), Vector2.ONE * grow)
		draw_colored_polygon(PackedVector2Array([Vector2(18,-6), Vector2(27,0), Vector2(18,6)]), Waypoint.Badge.GOLD)
	draw_set_transform(Vector2.ZERO)


## Keep a named destination attached to the real pin, even at the screen edge.
## If other UI blocks the label, preserve the compact distance instead.
static func destination_box(at: Vector2, above: bool, width: float, viewport: Vector2, avoid: Array[Rect2]) -> Rect2:
	var safe := Rect2(Vector2.ZERO, viewport).grow(-6.0)
	if width > safe.size.x or width > 300.0 * Settings.text_factor():
		return Rect2()
	var x := clampf(at.x - width * 0.5, safe.position.x, safe.end.x - width)
	# An edge arrow can extend 27 px. Try both sides before dropping the name.
	for offset: float in ([-60.0, 32.0] if above else [32.0, -60.0]):
		var box := Rect2(x, at.y + offset * ReadableUI.drawn(), width, 12.0 + ReadableUI.px(16))
		if not safe.encloses(box):
			continue
		var blocked := false
		for panel: Rect2 in avoid:
			if panel.has_area() and panel.intersects(box.grow(3.0)):
				blocked = true
				break
		if not blocked:
			return box
	return Rect2()


## Zooming out must never reveal the exact pin beyond tower coverage.
static func route_pin(frame: Rect2, spot: Variant, projected: Variant, direction: Vector2, covered: bool) -> Vector2:
	if covered and projected is Vector2 and frame.has_point(projected):
		return projected
	if not spot is Vector2 or not frame.has_point(spot):
		return Waypoint.edge_point(frame, direction)
	var edge := Vector2(frame.end.x if direction.x > 0 else frame.position.x,
			frame.end.y if direction.y > 0 else frame.position.y)
	var room: Vector2 = edge - spot
	var tx := room.x / direction.x if not is_zero_approx(direction.x) else INF
	var ty := room.y / direction.y if not is_zero_approx(direction.y) else INF
	return spot + direction * minf(tx, ty)


func _draw_bearing(origin: Vector2, forward: Vector2, avoid: Array[Rect2]) -> void:
	var side := forward.orthogonal() * 5.0
	for offset: float in [27.0, 40.0]:
		var tip := origin + forward * offset
		for panel: Rect2 in avoid:
			if panel.has_point(tip):
				return
		var rear := tip - forward * 5.0
		var points := PackedVector2Array([rear - side, tip, rear + side])
		draw_polyline(points, Waypoint.Badge.INK, 4.5, true)
		draw_polyline(points, Waypoint.Badge.GOLD, 2.0, true)


static func _hint_width(f: Font, hints: Array, keys: Array[InputEvent], big: int, small: int) -> float:
	var w := f.get_string_size(hints[0], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	for k: int in [1, 2]:
		w = maxf(w, line_width(f, hints[k], keys, small))
	return w


static func _look_rect(point: Vector2, width: float, viewport: Vector2, card: Rect2) -> Rect2:
	var tall := 12.0 + ReadableUI.px(16)
	var box := Rect2(point + Vector2(6, -5.0 - tall), Vector2(width + 16, tall))
	box.position.x = clampf(box.position.x, 4.0, maxf(4.0, viewport.x - box.size.x - 4.0))
	box.position.y = clampf(box.position.y, card.position.y, maxf(card.position.y, viewport.y - box.size.y - 4.0))
	if box.intersects(card.grow(6.0)):
		if card.end.x + 8.0 + box.size.x <= viewport.x - 4.0:
			box.position.x = card.end.x + 8.0
		else:
			box.position.y = card.end.y + 8.0
	return box


## A barred circle when there is no cell in signal under the drag.
## A plain circle still says nothing about whether a worker is free.
static func drop_slash(cell: int, at: Vector2) -> PackedVector2Array:
	if cell >= 0 or not Settings.show_shapes():
		return PackedVector2Array()
	var arm := Vector2(7.5, -7.5)
	return PackedVector2Array([at - arm, at + arm])


## Survey state belongs to the ground, independent of missions and crew orders.
enum Survey { HIDDEN, DIRTY, CLEAN, GOAL }


## A second rim on the map and on the matching key. The clean mark
## stays hollow and ordinary dirty land keeps its single rim.
static func goal_inset(state: Survey) -> float:
	return 0.5 if state == Survey.GOAL and Settings.show_shapes() else 0.0


## _hex gives an open convex hull, sometimes five corners or fewer.
## Collect edges in one batch, even with a whole district in view.
static func _add_rim(lines: PackedVector2Array, poly: PackedVector2Array, inset: float) -> void:
	if poly.size() < 3 or inset <= 0.0:
		return
	var mid := Vector2.ZERO
	for p: Vector2 in poly:
		mid += p
	mid /= poly.size()
	# At the widest zoom a whole hex can be three pixels across. Its
	# inner rim reads as a single spot. Keep just its short diameter.
	var other := poly[poly.size() >> 1]
	if poly[0].distance_squared_to(other) < 12.0 * 12.0:
		lines.append(mid.lerp(poly[0], 0.3))
		lines.append(mid.lerp(other, 0.3))
		return
	var prev := mid.lerp(poly[-1], inset)
	for p: Vector2 in poly:
		var tip := mid.lerp(p, inset)
		lines.append(prev)
		lines.append(tip)
		prev = tip


static func survey_state(cells: SphereCells, c: int, goal: bool) -> Survey:
	if cells.state[c] == PlanetData.State.WATER or cells.flags[c] & SphereCells.F_HUB:
		return Survey.HIDDEN
	if not cells.is_dirty(c):
		return Survey.CLEAN
	return Survey.GOAL if goal else Survey.DIRTY


static func regional_state(sm: SiteManager, cell: int, all_regions: bool, yard: int = -1) -> Survey:
	if yard >= 0:
		return survey_state(sm.cells, cell, sm.region_at(cell, yard) == yard)
	return survey_state(sm.cells, cell, sm.counts_for_pct(cell, all_regions))


func _draw_survey(cam: Camera3D, surf: SphereSurface, crew: SphereCrew, bank: String, survey: SiteManager, yard: int) -> void:
	if not cmd.grid or not crew.cells:
		return
	var town := crew.crossing.town if crew.crossing else null
	var east := bank == "wend_east"
	var active := town != null and bank != ""
	var all_regions := survey != null and survey.all_regions_count()
	var view := Rect2(Vector2.ZERO, size).grow(96.0)
	var focus := cmd.cam.command_focus
	if focus == Vector3.ZERO:
		focus = cam.global_position.normalized()
	var reach := cmd.cam.command_height * 2.5 + 42.0
	var nearby := cmd.coverage.frame(focus, reach) if cmd.coverage else cmd.grid.cells_within(focus, reach)
	var inset := goal_inset(Survey.GOAL)
	var rims := PackedVector2Array()
	for c: int in nearby:
		var pt := surf.ground(cmd.grid.centers[c])
		if cam.is_position_behind(pt):
			continue
		var center := cam.unproject_position(pt)
		if not view.has_point(center):
			continue
		var state := regional_state(survey, c, all_regions, yard) if survey else survey_state(crew.cells, c, active and town.can_outline(c, east))
		if state == Survey.HIDDEN or state == Survey.CLEAN:
			continue
		var poly := _hex(cam, surf, c)
		if poly.size() < 3:
			continue
		var fill := Color(1.0, 0.73, 0.18, 0.21) if state == Survey.GOAL else Color(0.03, 0.85, 1.0, 0.23)
		draw_colored_polygon(poly, fill)
		if inset > 0.0 and state == Survey.GOAL:
			_add_rim(rims, poly, inset)
		poly.append(poly[0])
		if state == Survey.GOAL:
			draw_polyline(poly, Color(1.0, 0.78, 0.36, 0.85), 1.8, true)
		else:
			draw_polyline(poly, Color(0.32, 0.94, 1.0, 0.32), 1.1, true)
	if not rims.is_empty():
		draw_multiline(rims, RoleMark.INK, 2.8, true)
		draw_multiline(rims, Color(1.0, 0.78, 0.36, 0.9), 1.2, true)


## Cyan rim stays behind pins and arrows. Home and story guidance work anywhere.
func _draw_coverage(cam: Camera3D, surf: SphereSurface) -> void:
	if not cmd.coverage:
		return
	var edges := cmd.signal_edges
	var lines := PackedVector2Array()
	var bounds := Rect2(Vector2.ZERO, size).grow(6)
	for i: int in range(0, edges.size(), 2):
		var a: Variant = screen_of(cam, surf, surf.center + edges[i] * surf.radius)
		if a == null:
			continue
		var b: Variant = screen_of(cam, surf, surf.center + edges[i + 1] * surf.radius)
		if b != null and (bounds.has_point(a) or bounds.has_point(b) or bounds.intersects(Rect2(a, b - a).abs().grow(1))):
			lines.append(a)
			lines.append(b)
	if not lines.is_empty():
		draw_multiline(lines, Color(0.0, 0.85, 1.0, 0.17), 6.0, true)
		draw_multiline(lines, Color(0.36, 0.97, 1.0, 0.89), 1.4, true)


const FLAG := Waypoint.Badge.Navigator.PIN


func _draw_flag_controls() -> void:
	var binding := cmd.pin_control(true) if cmd.using_pad else null  # the keyboard's key is not one of the few we show
	if not binding:
		return
	var keys: Array[InputEvent] = []
	var key := _mark(keys, binding)
	var label := tr("%s  ·  Set waypoint") % key
	if Waypoint.personal_point() != Vector3.ZERO:
		label = tr("%s  ·  Move waypoint or mark it again to clear") % key
	var flag_px: int = ReadableUI.px(15)
	var width := line_width(_font, label, keys, flag_px) + 28
	var box := Rect2(Vector2(size.x - side_inset(size) - width - 20, size.y - 56), Vector2(width, 34))
	_plate(box)
	_draw_line_keys(box.position + Vector2(14, 7 + flag_px), _font, label, keys, flag_px, FLAG)
	panels.append({"name": "flag", "rect": box, "text_w": width - 28})


func _draw_flag(cam: Camera3D, surf: SphereSurface, here: Vector3, spot: Variant, avoid: Array[Rect2]) -> void:
	var point := Waypoint.personal_point()
	if point == Vector3.ZERO:
		return
	var frame := Rect2(Vector2.ZERO, size).grow(-48)
	var covered := cmd.in_signal(cmd.pin_cell())
	var projected: Variant = screen_of(cam, surf, point) if covered else null
	var local := cam.to_local(point)
	var direction := Vector2(local.x, -local.y)
	if spot is Vector2 and frame.has_point(spot):
		var tangent := (point - here).slide(surf.up_at(here))
		direction = Vector2(tangent.dot(cam.global_basis.x), -tangent.dot(cam.global_basis.y))
	if direction.is_zero_approx():
		direction = Vector2.UP
	var at := route_pin(frame, spot, projected, direction, covered)
	var edge := projected == null or not frame.has_point(projected)
	at = Waypoint.Badge.clear_position(at, frame, avoid)
	if not at.is_finite():
		return
	var centre := at
	Waypoint.Badge.Navigator.draw_destination(self, centre, 17.0)
	if edge:
		var tip := direction.normalized()
		var side := tip.orthogonal() * 5
		draw_colored_polygon(PackedVector2Array([centre + tip * 16 + side, centre + tip * 24, centre + tip * 16 - side]), FLAG)
	var distance := Waypoint.Badge.distance_text(OrbitUp.ground_dist(here, point))
	var label := flag_label(_font, Waypoint.personal_label(), distance, at, size, avoid)
	_text(at + Vector2(0, 20 + ReadableUI.px(15)), label, 15, FLAG, true)
	avoid.append(Rect2(at - Vector2(55, 54), Vector2(110, 106)))


## Keep an optional destination name only when the flag's label clears the HUD.
static func flag_label(font: Font, pet: String, distance: String, at: Vector2, viewport: Vector2, avoid: Array[Rect2]) -> String:
	if pet.is_empty():
		return distance
	var title := pet + "  " + distance
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ReadableUI.px(15)).x + 10
	var box := Rect2(at.x-width*0.5, at.y+15, width, 28)
	if width > 110 * Settings.text_factor() or not Rect2(Vector2.ZERO,viewport).encloses(box):
		return distance
	for panel in avoid:
		if panel.intersects(box):
			return distance
	return title


## Show only the event's public search location inside Juno's coverage.
## The exact hidden pickup and the player's flag remain independent.
func _draw_event(cam: Camera3D, surf: SphereSurface, here: Vector3, target: Vector3, tint: Color, avoid: Array[Rect2], prefix := "") -> void:
	if cmd.coverage and not cmd.in_signal(cmd.grid.cell_at(surf.up_at(target))):
		return
	var projected: Variant = screen_of(cam, surf, target)
	var frame := Rect2(Vector2.ZERO, size).grow(-48)
	if not projected is Vector2 or not frame.has_point(projected):
		return
	var at := Waypoint.Badge.clear_position(projected, frame, avoid)
	if not at.is_finite():
		return
	if at.distance_to(projected) > 12:
		draw_line(at, projected, Color(tint, 0.65), 1.5, true)
	var grow := ReadableUI.drawn()
	Waypoint.Badge.draw_signal(self, at, tint, grow)
	if prefix != "":
		dots.push_front({"pos": at, "unit": cmd.crew.rescue})
	_text(at + Vector2(0, 26) * grow, prefix + Waypoint.Badge.distance_text(OrbitUp.ground_dist(here, target)), 15, tint, true)
	avoid.append(Rect2(at - Vector2(38, 15), Vector2(76, 48)))


const Finish := preload("res://art/hex_finish.gd")
var _finishes := {}


func _on_clear(cell: int, _center: Vector3, _bonus: BigNum) -> void:
	# Include distant robot clears even if ground audio and dust are muted.
	if not cmd or not cmd.is_active() or not cmd.input_enabled or not cmd.cam.input_enabled:
		return
	if not cmd.grid or cell < 0 or cell >= cmd.grid.cell_count() or not cmd.in_signal(cell):
		return
	if _finishes.has(cell):
		return
	if _finishes.size() >= Finish.LIMIT:
		_finishes.erase(_finishes.keys()[0])
	_finishes[cell] = 0.0


func _age_finishes(delta: float, on: bool) -> void:
	if not on:
		_finishes.clear()
		return
	for cell: int in _finishes.keys():
		_finishes[cell] += delta / Finish.LIFE
		if _finishes[cell] >= 1.0:
			_finishes.erase(cell)


func _draw_finishes(cam: Camera3D, surf: SphereSurface) -> void:
	for cell: int in _finishes:
		if not cmd.in_signal(cell):
			continue
		var poly := _hex(cam, surf, cell)
		if poly.is_empty():
			continue
		var t: float = _finishes[cell]
		var fade := 1.0 - smoothstep(0.62, 1.0, t)
		var sweep := 1.0 if Settings.reduced_motion else minf(1.0, t * 1.65)
		draw_colored_polygon(poly, Color(Finish.MINT, 0.14 * fade))
		if not Settings.reduced_motion and t > 0.0 and t < 0.88:
			var middle := Vector2.ZERO
			for pt in poly:
				middle += pt
			middle /= poly.size()
			var radius := 1.0 - pow(1.0 - smoothstep(0.0, 0.88, t), 1.35)
			var wave := PackedVector2Array()
			for pt in poly:
				wave.append(middle.lerp(pt, radius))
			wave.append(wave[0])
			var strength := fade * smoothstep(0.0, 0.15, t)
			draw_polyline(wave, Color(Finish.MINT, 0.24 * strength), 7.0, true)
			draw_polyline(wave, Color(Finish.CORE, 0.85 * strength), 1.5, true)
		var segments := PackedVector2Array()
		for i: int in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			for start: Vector2 in [a, b]:
				var tip := start.lerp((a + b) * 0.5, sweep)
				segments.append(start)
				segments.append(tip)
				if sweep < 1.0:
					draw_circle(tip, 2.1, Color(Finish.CORE, fade), true, -1.0, true)
		draw_multiline(segments, Color(Finish.MINT, 0.3 * fade), 6.0, true)
		draw_multiline(segments, Color(Finish.CORE, fade), 1.65, true)
