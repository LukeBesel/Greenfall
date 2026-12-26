class_name UIAuditRun
extends Node
## [v6screens] Dev: the layout audit of the round game's 2D screens, by numbers (headless, no
## render). Lays every screen out at the sizes and interface scales players use, in every language,
## and reports what is off-screen, cut, overlapping, covering Lumi, or lost to the gamepad.
##   In the game:   godot --headless --path . -- --fresh --orbit --no-intro --ui-audit
##   Title screen:  godot --headless --path . -- --menu --ui-audit
## Options:
##   --ui-audit-sizes=1280x720,1920x1080   (default SIZES)
##   --ui-audit-scales=0.8,1,1.5           (default SCALES)
##   --ui-audit-hud=1,1.5                  HUD sizes too (default: the one in use, so the run is no longer)
##   --ui-audit-text=1,1.3                 Text sizes too (the same)
##   --ui-audit-locales=en,de,pseudo       (default LOCALES: the six languages, English, pseudo)
##   --ui-audit-screens=pause,settings     (default: all; names in SCREENS / TITLE_SCREENS)
##   --ui-audit-pad-only=NAME,...         the screen "pad": only these of the one-by-one visits (tools/pad_pass.gd)
##   --ui-audit-tabs=goals,music           only these pages of a screen that has pages (juno, codex, keepsakes)
##   --ui-audit-verbose                    every issue in every configuration, not one per place
##   --ui-audit-bench=TAB:ROW[:CUBES[:PARTS[:LEVEL]]],...  chosen workbench rows in chosen states (_bench_picks)
##   --ui-audit-rows                       select all workbench and Bot Bay list items, including other categories
##   --ui-audit-locker-all[=paint,bots]    the Locker: every list of Lumi's builder and every other tab (or only these)
##   --ui-audit-locker-full                with it: robots, three pets and a hat are there to dress
##   --ui-audit-cards-all                  the objective card on every step of the planet, not five of them
##   --ui-audit-shots=/abs/dir             rendered run: a PNG of every screen at every size and scale
##   --ui-audit-flat                       with it: the world is drawn only behind the HUD (software rendering is slow)
##   --ui-audit-still[=/abs/picture.jpg]   with it: the world is never drawn at all, not even while loading;
##                                         the picture (or flat grey) stands behind the screens. By far the
##                                         fastest way to look at menus on a machine without a graphics card
##   --ui-audit-ring                       title screen: the focus ring shows, as with keys or a controller
##   --ui-audit-settle=S                   wait at least S seconds after opening a screen (3D views fade in slowly)
##   --ui-audit-hologram                   with --ui-audit-still: draw the world for the map after all, as in play (slow)
##   --ui-audit-stay                       no quit; the long line stays up (for a `--shot` render)
## Prints `[ui-audit]` lines and `[ui-audit] done: N issues` and quits (exit 1 on issues). An issue
## seen in several configurations is printed once with how many and the first few.
## The checks themselves are tools/ui_audit.gd (UIAudit). See docs/archive/QA_VERDANCE.md.
##
## Play pass: a long WREN line on the subtitle bar at the default camera, with the goal stack as
## it is and expanded. The bar must not touch Lumi's body (LumiScreen) or the goal stack, and where
## it covers the hotbar the hotbar must be dimmed.

const PadPass := preload("res://tools/pad_pass.gd")
## [v8ui] 1500x1000: a 3:2 laptop window (the owner's MacBook, item 76).
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1280, 800), Vector2i(1500, 1000)]
const SCALES: Array[float] = [0.8, 1.0, 1.25, 1.5]
const LOCALES: Array[String] = ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja", "pseudo"]
const YardScreens := preload("res://tools/ui_audit_yard.gd")  # the machines' screens
const SCREENS: Array[String] = ["play", "hud", "card", "prompts", "arrival", "pause", "settings", "workbench", "locker", "survey", "loading", "codex", "rockets", "system", "document", "photo", "glim", "garden", "command", "tbc", "pad", "juno", "numbers", "toasts", "fabricator", "stations", "requests", "launchpad", "ark", "keepsakes", "survey_far", "rockets_far", "system_far", "worlds", "telescope", "lens", "cdask", "playing", "cards"]
## title_first: a first launch. profiles: the Profiles page, empty, with one and three profiles, and its
## questions. choice: a question box (ui/choice_box.gd).
const TITLE_SCREENS: Array[String] = ["title", "title_first", "title_settings", "profiles", "choice", "pad"]
## A long line, about the longest chunk the bar shows (Subtitles.MAX_CHARS).
const LONG_LINE: String = "Bring every cube you scoop to the bench by the pod, and we can fix the old beacon"

var so: Node  # SliceOrbit (null on the title screen)
var title: bool = false
var issues: int = 0
var _seen: Dictionary = {}  # key -> {line, configs: Array[String]}
var _order: Array[String] = []


static func attach(p_so: Node) -> UIAuditRun:
	var r := UIAuditRun.new()
	r.name = "UIAuditRun"
	r.so = p_so
	p_so.add_child(r)
	return r


## On the title screen: the runner lives on the root so it survives reloading the menu per language.
static func attach_title(tree: SceneTree) -> void:
	if tree.root.has_node("UIAuditRun"):
		return
	var r := UIAuditRun.new()
	r.name = "UIAuditRun"
	r.title = true
	tree.root.add_child.call_deferred(r)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _wait_s(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _list(flag: String, all: Array) -> Array:
	var s: String = DevHooks.get_s(flag, "")
	if s == "":
		return all
	return Array(s.split(","))


func sizes() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for p: Variant in _list("ui-audit-sizes", []):
		var xy: PackedStringArray = str(p).split("x")
		if xy.size() == 2:
			out.append(Vector2i(int(xy[0]), int(xy[1])))
	return SIZES if out.is_empty() else out


func scales() -> Array[float]:
	var out: Array[float] = []
	for p: Variant in _list("ui-audit-scales", []):
		out.append(float(str(p)))
	return SCALES if out.is_empty() else out


## A list of sizes from a flag, else only the size in use.
func _more_scales(flag: String, now: float) -> Array[float]:
	var out: Array[float] = []
	for p: Variant in _list(flag, []):
		out.append(float(str(p)))
	if out.is_empty():
		out.append(now)
	return out


func _want(screen: String) -> bool:
	return screen in _list("ui-audit-screens", SCREENS + TITLE_SCREENS)


func _set_locale(loc: String) -> void:
	Settings.locale_override = loc
	Settings.apply_language()


## Calls `check(cfg)` at every size and interface scale (awaited), and at every HUD and Text size asked for.
func _each_size(name_: String, check: Callable) -> void:
	var root: Window = get_tree().root
	if DevHooks.has("ui-audit-flat") and not DevHooks.has("ui-audit-still"):
		root.disable_3d = name_.get_slice("/", 0) not in ["hud", "arrival", "photo", "toasts"]
	var hud0: float = Settings.hud_scale
	var text0: float = Settings.text_scale
	var huds: Array[float] = _more_scales("ui-audit-hud", hud0)
	var texts: Array[float] = _more_scales("ui-audit-text", text0)
	var asked: bool = huds.size() * texts.size() > 1 or huds[0] != hud0 or texts[0] != text0
	for sz: Vector2i in sizes():
		for sc: float in scales():
			root.size = sz
			Settings.ui_scale = sc
			for h: float in huds:
				for t: float in texts:
					Settings.hud_scale = h
					Settings.text_scale = t
					Settings.apply_ui_scale()
					var more: String = ""
					if asked:
						more = "_hud%.2f_text%.2f" % [h, t]
						Settings.changed.emit()
						await _frames(12)  # the HUD's boxes settle at their new size
					await _frames(3)
					await check.call("%s %s %dx%d@%.2f%s" % [name_, TranslationServer.get_locale(), sz.x, sz.y, sc, more])
					await _shot(name_ + more, sz, sc)
	if asked:
		Settings.hud_scale = hud0
		Settings.text_scale = text0
		Settings.changed.emit()


## --ui-audit-shots=/abs/dir (rendered run): a picture of every screen at every size and scale,
## DIR/<WxH>@<scale>/<screen>[.<language>].png, for the contact sheets (tools/screens_sheet.py).
func _shot(name_: String, sz: Vector2i, sc: float) -> void:
	var dir: String = DevHooks.get_s("ui-audit-shots", "")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await _frames(2)
	await RenderingServer.frame_post_draw
	var sub: String = "%s/%dx%d@%.2f" % [dir, sz.x, sz.y, sc]
	DirAccess.make_dir_recursive_absolute(sub)
	var img: Image = get_viewport().get_texture().get_image()
	var loc: String = TranslationServer.get_locale()
	img.save_png("%s/%s%s.png" % [sub, name_.replace("/", "_"), "" if loc == "en" else "." + loc])


## --ui-audit-still: a picture where the world would be.
func _backdrop() -> void:
	if not DevHooks.has("ui-audit-still"):
		return
	get_tree().root.disable_3d = true
	var cl := CanvasLayer.new()
	cl.layer = -100
	add_child(cl)
	_still = cl
	var img: Image = Image.load_from_file(DevHooks.get_s("ui-audit-still", "")) if FileAccess.file_exists(DevHooks.get_s("ui-audit-still", "")) else null
	if img == null:
		img = Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(0.42, 0.44, 0.42))
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(img)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(t)


func _run() -> void:
	_backdrop()
	await _frames(int(DevHooks.get_f("ui-audit-wait", 120.0)))
	var root: Window = get_tree().root
	var size0: Vector2i = root.size
	var scale0: float = Settings.ui_scale
	var loc0: String = Settings.locale_override
	if title:
		await _run_title()
	else:
		if _want("play"):
			_set_locale("en")
			await _each_size("play", _play_pass)
		for loc: Variant in _list("ui-audit-locales", LOCALES):
			_set_locale(str(loc))
			await _frames(2)
			await _screens_pass()
		if _want("pad"):
			_set_locale("en")
			await _pad_pass()
	root.size = size0
	Settings.ui_scale = scale0
	Settings.apply_ui_scale()
	_set_locale(loc0)
	_flush()
	print("[ui-audit] done: %d issues (%d places)" % [issues, _order.size()])
	if not DevHooks.has("ui-audit-stay"):
		get_tree().quit(1 if issues > 0 else 0)
		return
	while is_inside_tree():  # --ui-audit-stay: keep the long line up (for a --shot render)
		if Subtitles.current and Subtitles.current.current_text() == "":
			Subtitles.current.show_now(tr(LONG_LINE), "wren")
		await _frames(10)


# --- Reporting ---------------------------------------------------------------------------

func _report(cfg: String, kind: String, what: String, note: String) -> void:
	_add(cfg, "%s %s" % [kind.to_upper(), what], "[ui-audit] %s %s %s  %s" % [kind.to_upper(), cfg, what, note])


func _add(cfg: String, key: String, line: String) -> void:
	issues += 1
	if DevHooks.has("ui-audit-verbose"):
		print(line)
	if not _seen.has(key):
		_seen[key] = {"line": line, "configs": []}
		_order.append(key)
	(_seen[key]["configs"] as Array).append(cfg)


func _flush() -> void:
	for k: String in _order:
		var e: Dictionary = _seen[k]
		var cs: Array = e["configs"]
		var locs: Dictionary = {}
		for c: Variant in cs:
			var parts: PackedStringArray = str(c).split(" ")
			if parts.size() >= 2:
				locs[parts[1]] = true
		print("%s   [x%d; %s; e.g. %s]" % [e["line"], cs.size(), ",".join(PackedStringArray(locs.keys())), ", ".join(PackedStringArray(cs.slice(0, 3)))])


var _counted: Dictionary = {}


func _audit(cfg: String, screen: String, roots: Array, gamepad: bool = true, other_ways: Array = []) -> void:
	var view: Rect2 = get_viewport().get_visible_rect()
	var sname: String = cfg.split(" ")[0]
	if not _counted.has(sname):  # what was looked at, once per screen (a screen with 0 is not open)
		_counted[sname] = true
		print("[ui-audit] screen %s: %d texts/buttons, %d focusable" % [sname, UIAudit.content_of(roots).size(), UIAudit.focusables(roots).size()])
	if screen not in ON_THE_HUD and not sname in ["juno/robots", "juno/goals"]:
		for n: String in _hud_under():
			_report(cfg, "covers", "%s with %s still up" % [screen, n], "a full screen has the picture to itself")
	for d: Dictionary in UIAudit.layout(roots, view, _ok_overlap):
		_add(cfg, "%s %s %s %s" % [d["kind"], screen, d["node"], _note_kind(str(d["note"]))], UIAudit.line(screen, cfg, d))
	if gamepad:
		for d: Dictionary in UIAudit.focus(roots, get_viewport(), other_ways):
			_add(cfg, "%s %s %s" % [d["kind"], screen, d["node"]], UIAudit.line(screen, cfg, d))


## Audited while the game shows: they are the HUD, or lie on it.
const ON_THE_HUD: Array[String] = ["hud", "card", "prompts", "toasts", "cards", "arrival", "loading", "command", "lens", "playing", "garden"]


## What of the play HUD still draws: the HUD, the compass and markers, the message bar, the event card.
func _hud_under() -> PackedStringArray:
	var out := PackedStringArray()
	var w: Node = so.get("w") if so else null
	var hud: HUD = w.get("hud") as HUD if w else null
	if hud == null:
		return out
	if hud.visible and not hud.covered():
		out.append("the HUD")
	for g: Node in get_tree().get_nodes_in_group("guide_3d"):
		for c: Node in g.get_children():
			if c is CanvasLayer and (c as CanvasLayer).visible and hud.visible and "the compass" not in out:
				out.append("the compass")
	var bar := Subtitles.current
	if is_instance_valid(bar) and bar.pill().is_visible_in_tree() and not bar.hushed() and bar.pill().modulate.a > 0.05:
		out.append("the message bar")
	var ev: WorldEvents = w.get("events") as WorldEvents
	if ev and ev.hud and ev.hud.visible and ev.hud._root.visible:
		out.append("the event card")
	return out


## The part of a note that names the problem, without its numbers (for grouping).
static func _note_kind(note: String) -> String:
	var re := RegEx.create_from_string("[0-9]+")
	return re.sub(note, "#", true).left(40)


## Pairs that overlap on purpose: a label laid over its own button or bar, decorative glyphs.
static func _ok_overlap(a: Control, b: Control) -> bool:
	for c: Control in [a, b]:
		if c.has_meta("ui_audit_overlap_ok"):
			return true
	return false


# --- Play pass ---------------------------------------------------------------------------

func _play_pass(cfg: String) -> void:
	var w: Node = so.get("w")
	var hud: Node = w.get("hud") if w else null
	var cam: SphereCam = so.get("cam")
	var patch: Node3D = w.get("patch") as Node3D if w else null
	var subs: Subtitles = Subtitles.current
	if hud == null or cam == null or patch == null or subs == null:
		_report(cfg, "missing", "world", "hud=%s cam=%s patch=%s subs=%s" % [hud != null, cam != null, patch != null, subs != null])
		return
	var goals: GoalsPanel = hud.get("goals") as GoalsPanel
	for expand: bool in [false, true]:
		if goals:
			goals.expanded = expand
		var c2: String = cfg + (" goals+" if expand else "")
		hud.set("prompt_override", "E   " + TranslationServer.translate("E   open locker").substr(4))  # [v9d] a prompt and a line at once
		# The same synthetic line is sampled at every size. show_now
		# starts it synchronously. Keep these samples out of the live
		# radio window so later layouts get a real line to measure too.
		var starts := subs._starts
		subs._starts = []
		subs.show_now(tr(LONG_LINE), "wren")
		subs._starts = starts
		await _frames(40)
		_check_play(c2, hud, cam, patch, subs, goals)
		subs.clear()
		hud.set("prompt_override", "")
		await _frames(2)
	if goals:
		goals.expanded = false


func _check_play(cfg: String, hud: Node, cam: SphereCam, patch: Node3D, subs: Subtitles, goals: GoalsPanel) -> void:
	var view: Rect2 = get_viewport().get_visible_rect()
	var lr: Rect2 = LumiScreen.rect(patch, cam.camera)
	var pill: Rect2 = UIAudit.rect_of(subs.pill())
	var hb: Control = hud.get("hotbar") as Control
	var gr: Rect2 = UIAudit.rect_of(goals) if goals and goals.is_visible_in_tree() else Rect2()
	if hud.has_method("corner_rect"):  # [v7look] the goal stack and the base card under it
		gr = hud.call("corner_rect")
	if DevHooks.has("ui-audit-verbose"):
		print("[ui-audit] play %s view %dx%d lumi %s pill %s goals %s" % [cfg, roundi(view.size.x), roundi(view.size.y), _r(lr), _r(pill), _r(gr)])
	if lr.size.y < 1.0:
		_report(cfg, "missing", "Lumi", "not on screen")
	if not subs.pill().is_visible_in_tree() or subs.pill().modulate.a < 0.5 or subs.hushed() or subs.current_text().is_empty():
		_report(cfg, "hidden", "subtitle", "the line is not showing")
		return  # Its last rectangle belongs to a different viewport.
	if not view.encloses(pill):
		_report(cfg, "offscreen", "subtitle", _r(pill))
	if pill.intersects(lr):
		_report(cfg, "covers", "subtitle over Lumi", "pill %s lumi %s" % [_r(pill), _r(lr)])
	if gr.size.y > 0.0 and pill.intersects(gr):
		_report(cfg, "covers", "subtitle over the goal card", "goals %s" % _r(gr))
	var pl: Label = hud.get("_prompt") as Label  # [v9d] the key to press is never under the line
	if pl and pl.is_visible_in_tree() and pl.text.strip_edges() != "" and pill.intersects(pl.get_global_rect()):
		_report(cfg, "covers", "subtitle over the interact prompt", "prompt %s pill %s" % [_r(pl.get_global_rect()), _r(pill)])
	var kh: Control = hud.get("_hints") as Control  # [v7look] the key-hint pill: off the hotbar, never mid-screen
	if kh and kh.is_visible_in_tree() and kh.modulate.a > 0.05 and hb and hb.is_visible_in_tree():
		var kr: Rect2 = UIAudit.rect_of(kh)
		var slots: Rect2 = hb.get_global_rect().grow_side(SIDE_TOP, -14.0)
		var edge: float = -90.0 * ReadableUI.drawn()
		if kr.intersects(slots.grow_side(SIDE_LEFT, edge).grow_side(SIDE_RIGHT, edge)) and minf(kr.intersection(slots).size.x, kr.intersection(slots).size.y) >= UIAudit.OVERLAP_MIN:
			_report(cfg, "overlap", "key hints with the hotbar", "hints %s hotbar %s" % [_r(kr), _r(slots)])
		var hm: Control = hud.get("_hints_mc") as Control
		var giving: bool = float(hud.get("_hints_give")) < 0.95  # fading out (it takes 0.25 s)
		if subs.pill().visible and (hm == null or hm.modulate.a > 0.1) and not giving:
			_report(cfg, "covers", "key hints still up during a WREN line", "hints %s pill %s" % [_r(kr), _r(pill)])
		if kr.size.y > 60.0 * ReadableUI.drawn():
			_report(cfg, "offplace", "key hints wrap to more than one row", "hints %s" % _r(kr))
		if kr.position.y < view.size.y * 0.55:
			_report(cfg, "offplace", "key hints mid-screen", "hints %s view %dx%d" % [_r(kr), roundi(view.size.x), roundi(view.size.y)])
	if hb and hb.is_visible_in_tree():
		var ink: Rect2 = hb.get_global_rect().grow_side(SIDE_TOP, -14.0)
		if pill.intersects(ink) and hb.modulate.a * hb.self_modulate.a > 0.5:
			_report(cfg, "covers", "subtitle over the hotbar (not dimmed)", "hotbar %s" % _r(ink))


static func _r(r: Rect2) -> String:
	return "%d,%d %dx%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]


# --- Screens in the game -----------------------------------------------------------------

func _screens_pass() -> void:
	var w: Node = so.get("w")
	var hud: Node = w.get("hud")
	if _want("hud") and hud:
		await _each_size("hud", func(cfg: String) -> void: _audit(cfg, "hud", [hud], false))
	if _want("card") and hud:  # [v9d] the objective card on steps with a count, a price in two currencies, a long reason
		var ob: Objectives = w.get("objectives") as Objectives
		var tut: Variant = w.get("tutorial")
		if ob:
			var keep: int = ob.step
			if tut is Tutorial:
				(tut as Tutorial).step = Tutorial.STEPS.size()
				EventBus.tutorial_changed.emit("")
			ob.revealed = true
			var steps: Array = ["dump3", "bench2", "base2", "hub_wake_4", "robot", "home_drive_5"]
			if DevHooks.has("ui-audit-cards-all"):
				steps = ob.chain.map(func(d: Dictionary) -> String: return str(d.get("id", "")))
			for sid: String in steps:
				var k: int = ob.chain.map(func(d: Dictionary) -> String: return str(d.get("id", ""))).find(sid)
				if k < 0:
					continue
				ob.step = k
				ob.changed.emit(k)
				await _frames(4)
				await _each_size("card/" + sid, func(cfg: String) -> void: _audit(cfg, "card", [hud], false))
			ob.step = keep
			ob.changed.emit(keep)
	if _want("prompts") and hud:
		await _each_size("prompts", func(cfg: String) -> void: _check_prompts(cfg, hud))
	if _want("pause"):
		var pm := PauseMenu.new()  # fresh: its buttons are worded when it is built
		w.add_child(pm)
		await _frames(2)
		pm.open_menu()
		await _wait_s(0.4)
		await _each_size("pause", func(cfg: String) -> void: _audit(cfg, "pause", [pm]))
		if _want("rebind"):  # with keys or a controller: the focus ring on Resume, then on Settings
			UIFeel._inst.pointer = false
			await _wait_s(0.3)
			await _each_size("pause/Focus", func(cfg: String) -> void: _audit(cfg, "pause", [pm]))
			(pm.get("_settings_btn") as Button).grab_focus()
			await _wait_s(0.3)
			await _each_size("pause/Focus2", func(cfg: String) -> void: _audit(cfg, "pause", [pm]))
			UIFeel._inst.pointer = true
		if _want("settings"):
			pm.call("_open_settings")
			await _wait_s(0.4)
			var sp: SettingsPanel = pm.get("_settings")
			for i: int in SettingsPanel.TABS.size():
				sp.select_tab(i)
				var tabs: Array = sp.get("_tab_buttons")
				if i > 0:
					(tabs[i] as Control).grab_focus()  # as "More settings" and the bumpers do
				await _wait_s(0.1)
				await _each_size("settings/" + SettingsPanel.TABS[i], func(cfg: String) -> void: _audit(cfg, "settings", [sp], true, tabs))
			if _want("rebind"):  # a key box that waits, a key with two jobs
				sp.select_tab(3)
				sp.call("_begin_capture", "move_left", false)
				await _wait_s(0.1)
				await _each_size("settings/Rebind", func(cfg: String) -> void: _audit(cfg, "settings", [sp], true))
				sp.call("_end_capture")
				var was: InputEvent = Settings.binding("move_left", false)
				sp.apply_binding("move_left", Settings.binding("move_right", false))
				await _wait_s(0.1)
				await _each_size("settings/Clash", func(cfg: String) -> void: _audit(cfg, "settings", [sp], true))
				sp.apply_binding("move_left", was)
			sp.close_panel()
		if _want("rebind"):
			pm.call("_say_unsaved")  # the disk is full
			await _wait_s(0.1)
			await _each_size("pause/Unsaved", func(cfg: String) -> void: _audit(cfg, "pause", [pm]))
		pm.close_menu()
		await _frames(2)
		pm.queue_free()
		get_tree().paused = false
		await _frames(2)
	if _want("workbench"):
		await _bench_pass(w, "")
		if DevHooks.has("ui-audit-rows") or DevHooks.get_s("ui-audit-bench", "").contains("bots:"):
			await _bench_pass(w, "bots")
	if _want("locker"):
		var cl: CanvasLayer = LockerPanel.open_overlay(w)
		await _wait_s(0.6)
		await _each_size("locker", func(cfg: String) -> void: _audit(cfg, "locker", [cl]))
		if DevHooks.has("ui-audit-locker-all"):
			await _locker_pass(cl)
		for b: Node in cl.find_children("*", "Button", true, false):
			if (b as Button).text == TranslationServer.translate("Close"):
				(b as Button).pressed.emit()
				break
		await _wait_s(0.4)
		if is_instance_valid(cl):
			cl.queue_free()
		get_tree().paused = false
	if _want("survey"):
		var layers: Node = so.get("layers")
		var gv: GlobeView = layers.get("survey") as GlobeView if layers else null
		if gv:
			var hold: Node3D = _flat_map(gv)
			gv.open_view()
			await _wait_s(maxf(0.8, DevHooks.get_f("ui-audit-settle", 0.0)))
			await _each_size("survey", func(cfg: String) -> void: _audit(cfg, "survey", [gv]))
			gv.close_view()
			gv.holder = hold
			await _wait_s(0.5)
			so.call("set_input", true)
			get_tree().paused = false
	for e: Dictionary in _extra_screens():
		if not _want(str(e["name"])):
			continue
		await (e["open"] as Callable).call()
		await _wait_s(maxf(0.6, DevHooks.get_f("ui-audit-settle", 0.0)))
		var tabs: Array = (e["tabs"] as Callable).call() if e.has("tabs") else [""]
		if DevHooks.has("ui-audit-tabs"):
			var picked: Array = tabs.filter(func(t: Variant) -> bool: return str(t) in DevHooks.get_s("ui-audit-tabs", "").split(","))
			tabs = picked if not picked.is_empty() else tabs
		for t: Variant in tabs:
			if e.has("set_tab"):
				await (e["set_tab"] as Callable).call(t)
				await _wait_s(0.2)
			var nm: String = str(e["name"]) + ("/" + str(t) if str(t) != "" else "")
			var root: Node = (e["root"] as Callable).call()
			await _each_size(nm, func(cfg: String) -> void:
				_audit(cfg, str(e["name"]), [root], true, (e["other"] as Callable).call() if e.has("other") else [])
				if nm == "juno/robots":  # the crew card and its hints are drawn, not controls
					await _check_command(cfg, w.find_children("*", "CommandOverlay", true, false)[0] as CommandOverlay, hud))
		await (e["close"] as Callable).call()
		await _wait_s(0.4)
		get_tree().paused = false
	if _want("command"):
		await _command_pass()
	if _want("toasts") and hud:  # the longest things the message bar says; one at a time, as in play
		var lines: Array[String] = [TranslationServer.translate("%s is clean, so its robots ride to %s. From now on, finished crews go where trash is left.") % ["Lantern Court", "Garden Row"],
			TranslationServer.translate("%s counts as %d%% clean for now. The rest needs %s from %s. Trash you clear still counts later.") % ["Verdance", 25, tr("Signal Tower"), "Ochre"]]
		var bar := Subtitles.current
		for i: int in lines.size():
			await _each_size("toasts/%d" % i, func(cfg: String) -> void:
				bar._starts = []  # the bar's pace (three messages in half a minute) held them back until after the picture
				bar._queue.clear()
				bar.show_now("")
				EventBus.toast.emit(lines[i], "story")
				await _wait_s(0.5)
				if not bar.pill().is_visible_in_tree():
					_report(cfg, "missing", "toast", "the message bar is empty")
				_audit(cfg, "toasts", [hud, bar], false))
	if _want("cards") and hud:  # what comes up now and then: an event's banner, a new planet's card, a thought, the base card
		await _cards_pass(w, hud as HUD)
	if _want("arrival"):
		await _arrival_pass()
	if _want("loading"):
		var ld: CanvasLayer = get_tree().root.get_node_or_null("Loader") as CanvasLayer
		if ld:
			ld.set("_alpha", 1.0)  # its picture is faded out after a load
			ld.call("_apply_alpha")
			for stage: int in 4:
				(ld.get("_status") as Label).text = ld.call("_status_text", stage)
				ld.set("shown", [0.04, 0.35, 0.88, 1.0][stage])
				ld.call("_update_lumi", 0.0)
				(ld.get("_canvas") as Control).queue_redraw()
				await _each_size("loading/%d" % stage, func(cfg: String) -> void: _audit(cfg, "loading", [ld], false))
			ld.set("flight_destination", LoadingScreen.flight_name("slice.tscn", "ochre", true))  # the words of a flight (no ship)
			ld.set("first_orbit", true)
			(ld.get("_status") as Label).text = ld.call("_status_text", 2)
			ld.set("shown", 0.6)
			(ld.get("_canvas") as Control).queue_redraw()
			await _each_size("loading/flight", func(cfg: String) -> void: _audit(cfg, "loading", [ld], false))
			ld.set("flight_destination", "")
			ld.set("first_orbit", false)
			ld.set("_alpha", 0.0)
			ld.call("_apply_alpha")


## The map is a hologram in the world. Where the world is not drawn (--ui-audit-still) it opens in
## its own full-screen view instead, so the pictures show the globe. Returns the holder to put back.
func _flat_map(gv: GlobeView) -> Node3D:
	var hold: Node3D = gv.holder
	if DevHooks.has("ui-audit-hologram"):
		get_tree().root.disable_3d = false
		if _still:
			_still.visible = false
	elif DevHooks.has("ui-audit-still"):
		gv.holder = null
	return hold


## A later game for the map, the rocket's list and the planets: three bases awake, a fourth found,
## Ochre and Tidewell reached. In memory only; `_later(false)` puts the save back.
var _kept: Array = []
var _still: CanvasLayer


func _later(on: bool) -> void:
	if on:
		_kept = [GameState.orbit.duplicate(true), CradleMode.profile.duplicate(true), CradleMode.persist]
		CradleMode.persist = false
		var far: Array = HubPlan.entries("verdance").filter(func(d: Dictionary) -> bool: return HubPlan.is_main("verdance", int(d["site"])) and not HubPlan.is_home("verdance", int(d["site"])))
		for i: int in mini(3, far.size()):
			HubPlan.state(int(far[i]["site"]))["seen"] = true
			if i < 2:
				HubPlan.state(int(far[i]["site"]))["woken"] = true
		Homeward.state()["drive"] = 5
		(Homeward.state()["pct"] as Dictionary).merge({"verdance": 0.42, "ochre": 0.16, "tidewell": 0.0}, true)
	elif not _kept.is_empty():
		GameState.orbit = _kept[0]
		CradleMode.profile = _kept[1]
		CradleMode.persist = _kept[2]
		_kept = []


## Screens opened from the pause menu, the rocket and the map, and a found document:
## {name, open, close, is_open, root, [tabs, set_tab, other]} (callables; open/close may await).
func _extra_screens() -> Array[Dictionary]:
	var w: Node = so.get("w")
	var out: Array[Dictionary] = []
	var cx: CodexScreen = w.get("codex") as CodexScreen
	if cx:
		out.append({"name": "codex", "root": func() -> Node: return cx,
			"open": func() -> void:
				if DevHooks.has("museum-sample"):
					Museum.dev_sample()
				cx.open_screen("codex"),
			"close": func() -> void: cx.close_screen(),
			"is_open": func() -> bool: return cx.is_open,
			"tabs": func() -> Array: return CodexScreen.TABS.map(func(t: Dictionary) -> String: return str(t["id"])),
			"set_tab": func(t: Variant) -> void: cx.open_screen(str(t)),
			"other": func() -> Array: return _buttons_named(cx, "Tab")})
	var jh := JunoHub.of(w)  # Juno's pages with his bar of tabs over them
	if jh:
		out.append({"name": "juno", "root": func() -> Node: return {"music": w.get_node_or_null("TunesPicker"), "upgrades": w.get_node_or_null("GlimPanel"), "goals": jh._goals_page}.get(jh.page, w),
			"open": func() -> void: jh.open("robots"), "close": func() -> void: jh.close(), "is_open": func() -> bool: return jh.is_open,
			"tabs": func() -> Array: return ["robots", "goals", "music", "codex", "upgrades", "map"],
			"set_tab": func(t: Variant) -> void: jh.go(str(t)),
			"other": func() -> Array: return _buttons_named(get_tree().root, "Tab")})
	var ep := w.get_node_or_null("ExtrasPanel") as ExtrasPanel
	if ep:
		out.append({"name": "keepsakes", "root": func() -> Node: return ep,
			"open": func() -> void:
				_fill_keepsakes()
				if DevHooks.has("treasure-pictures"):
					await preload("res://tools/treasure_pictures.gd").bake(ep, DevHooks.get_s("treasure-pictures", ""))
				ep.open_panel("treasures"),
			"close": func() -> void: ep.close_panel(), "is_open": func() -> bool: return ep.is_open,
			"tabs": func() -> Array: return ExtrasPanel.open_tabs(),
			"set_tab": func(t: Variant) -> void: ep.open_panel(str(t)),
			"other": func() -> Array: return ep._tab_btns.values()})
	var numbers: Array[Node] = [null]  # the page of numbers after the ending's film
	out.append({"name": "numbers", "root": func() -> Node: return numbers[0],
		"open": func() -> void:
			get_tree().paused = true  # as the ending does (story/verdance_ending.gd): the HUD and WREN step away
			EventBus.ui_modal_changed.emit(true)
			(w.get("hud") as CanvasLayer).visible = false  # and the compass with it
			numbers[0] = EndingStats.open(w)
			(numbers[0] as EndingStats).closed.connect(func() -> void:  # and gives it all back
				get_tree().paused = false
				(w.get("hud") as CanvasLayer).visible = true
				EventBus.ui_modal_changed.emit(false)),
		"close": func() -> void:
			if is_instance_valid(numbers[0]):
				numbers[0].queue_free()
			get_tree().paused = false
			(w.get("hud") as CanvasLayer).visible = true
			EventBus.ui_modal_changed.emit(false),
		"is_open": func() -> bool: return is_instance_valid(numbers[0]) and not bool(numbers[0].get("_done"))})
	var sites: Node = so.get("sites")
	var pk: RocketPicker = sites.get("picker") as RocketPicker if sites else null
	if pk:
		out.append({"name": "rockets", "root": func() -> Node: return pk,
			"open": func() -> void: pk.open(), "close": func() -> void: pk.close(), "is_open": func() -> bool: return pk.is_open})
		out.append({"name": "rockets_far", "root": func() -> Node: return pk,
			"open": func() -> void:
				_later(true)
				pk.open(),
			"close": func() -> void:
				pk.close()
				_later(false),
			"is_open": func() -> bool: return pk.is_open})
	var layers: Node = so.get("layers")
	var sm: SystemMap = layers.get("system_map") as SystemMap if layers else null
	if sm:
		out.append({"name": "system", "root": func() -> Node: return sm,
			"open": func() -> void: sm.open_map(true), "close": func() -> void: sm.close_map(), "is_open": func() -> bool: return sm.is_open})
		out.append({"name": "system_far", "root": func() -> Node: return sm,
			"open": func() -> void:
				_later(true)
				sm.open_map(false, true),
			"close": func() -> void:
				sm.close_map()
				_later(false),
			"is_open": func() -> bool: return sm.is_open,
			"tabs": func() -> Array: return ["0", "1", "2"],
			"set_tab": func(t: Variant) -> void:
				sm.call("_select", int(str(t)))
				sm.call("_rebuild_cards")
				await _wait_s(DevHooks.get_f("ui-audit-settle", 0.0))})
	var gv: GlobeView = layers.get("survey") as GlobeView if layers else null
	if gv:
		var hold: Array = [null]
		out.append({"name": "survey_far", "root": func() -> Node: return gv,
			"open": func() -> void:
				_later(true)
				hold[0] = _flat_map(gv)
				gv.open_view(),
			"close": func() -> void:
				gv.close_view()
				gv.holder = hold[0]
				_later(false),
			"is_open": func() -> bool: return gv.is_open})
	var worlds: Array = [null]  # the title's list of planets with their own saves
	out.append({"name": "worlds", "root": func() -> Node: return worlds[0],
		"open": func() -> void:
			_kept = [GameState.orbit.duplicate(true), CradleMode.profile.duplicate(true), CradleMode.persist]
			CradleMode.persist = false
			WorldPicker.dev_sample(4)
			var wp := WorldPicker.new()
			wp.theme = UITheme.get_theme()
			var cl := CanvasLayer.new()
			cl.layer = 30
			w.add_child(cl)
			cl.add_child(wp)
			worlds[0] = wp
			wp.closed.connect(func() -> void:
				cl.queue_free()
				ProfileSlots.dev_summaries.clear()
				_later(false))
			wp.open_picker(),
		"close": func() -> void:
			(worlds[0] as Node).get_parent().queue_free()
			ProfileSlots.dev_summaries.clear()
			_later(false),
		"is_open": func() -> bool: return is_instance_valid(worlds[0]) and (worlds[0] as WorldPicker).visible})
	var tv: Array = [null]
	out.append({"name": "telescope", "root": func() -> Node: return tv[0],
		"open": func() -> void:
			var v := TelescopeView.new()
			w.add_child(v)
			tv[0] = v
			v.closed.connect(v.queue_free)
			v.open_view(),
		"close": func() -> void:
			(tv[0] as TelescopeView).close_view()
			(tv[0] as Node).queue_free(),
		"is_open": func() -> bool: return is_instance_valid(tv[0]) and (tv[0] as TelescopeView).is_open})
	var ph: PhotoMode = w.get("photo") as PhotoMode
	if ph:
		out.append({"name": "photo", "root": func() -> Node: return ph,
			"open": func() -> void: ph.open(), "close": func() -> void: ph.close(), "is_open": func() -> bool: return ph.is_open})
	var gp: GlimPanel = w.get_node_or_null("GlimPanel") as GlimPanel
	if gp:
		out.append({"name": "glim", "root": func() -> Node: return gp,
			"open": func() -> void: gp.open_panel(), "close": func() -> void: gp.close_panel(), "is_open": func() -> bool: return gp.is_open})
	var gpl: GardenPlacer = w.get_node_or_null("GardenPlacer") as GardenPlacer
	if gpl and Decor.unlocked():  # needs base level 5, the Cradle, or --garden
		out.append({"name": "garden", "root": func() -> Node: return gpl,
			"open": func() -> void: gpl.open(), "close": func() -> void: gpl.close(), "is_open": func() -> bool: return gpl.is_open})
	var hud: HUD = w.get("hud") as HUD
	if hud:  # the small music player on the HUD
		out.append({"name": "playing", "root": func() -> Node: return hud,
			"open": func() -> void:
				# By hand: without a sound device nothing is on the air.
				var row: Control = hud.now_playing
				row.set_process(false)
				row.song = "sunbaked"
				row._cover.texture = preload("res://ui/album_art.gd").sleeve(row.song)
				row._name.text = tr(Tunes.title(row.song))
				for b: Button in row.remote.buttons:  # as remote.sync() has them on the HUD
					b.focus_mode = Control.FOCUS_NONE
				var refit := func() -> void: row._fit((row.get_parent() as Control).size)
				refit.call()
				(row.get_parent() as Control).resized.connect(refit)
				row.show(),
			"close": func() -> void: hud.now_playing.set_process(true), "is_open": func() -> bool: return hud.now_playing.visible})
	var lens: Array[Node] = w.find_children("*", "LensOverlay", true, false)
	if not lens.is_empty():
		out.append({"name": "lens", "root": func() -> Node: return lens[0],
			"open": func() -> void: so.cam.lens_view = true, "close": func() -> void: so.cam.lens_view = false, "is_open": func() -> bool: return so.cam.lens_view})
	var cd := w.get_node_or_null("ScratchedCdUI") as ScratchedCdUI  # a scratched CD found: play it now or keep it
	if cd:
		out.append({"name": "cdask", "root": func() -> Node: return cd,
			"open": func() -> void: cd.ask("dune_caravan"), "close": func() -> void: cd.call("_answer", "keep"), "is_open": func() -> bool: return cd._ask.visible})
	var hd: HomewardDirector = HomewardDirector.of(w)  # [v7play] the "to be continued" card
	if hd and hd.tbc:
		var tc: ToBeContinued = hd.tbc
		out.append({"name": "tbc", "root": func() -> Node: return tc,
			"open": func() -> void: tc.open_card(), "close": func() -> void: tc.close_card(), "is_open": func() -> bool: return tc.is_open})
	var dv: Node = w.get("doc_view") as Node
	if dv:
		var doc: Dictionary = {}
		var f := FileAccess.open("res://data/shards.json", FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary and not ((d as Dictionary).get("shards", []) as Array).is_empty():
				doc = (d as Dictionary)["shards"][0]
		if not doc.is_empty():
			out.append({"name": "document", "root": func() -> Node: return dv,
				"open": func() -> void: dv.call("show_doc", doc), "close": func() -> void: dv.call("close_doc"),
				"is_open": func() -> bool: return bool(dv.get("is_open"))})
	out.append_array(YardScreens.screens(so))
	return out


## The Keepsakes panel has a tab for each thing the player has: a first treasure, the CD player, the
## nursery and an album with pictures (the still behind the screens stands in for them).
func _fill_keepsakes() -> void:
	if Treasures.found_ids().is_empty():
		GameState.flags["treasures"] = [str(Treasures.list(Treasures.planets()[0])[0]["id"])]
	YardBuilds.mark_built("radio")
	YardBuilds.mark_built("nursery")
	var still: String = DevHooks.get_s("ui-audit-still", "")
	if (PhotoAlbum.st()["photos"] as Array).is_empty() and FileAccess.file_exists(still):
		for hub: int in 2:
			var e: Dictionary = PhotoAlbum.entry(hub)
			e["name"] = HubPlan.hub_name("verdance", hub)
			e["before"] = still
			if hub == 0:
				e["m50"] = still
		for i: int in 3:
			(PhotoAlbum.st()["photos"] as Array).append({"src": still, "thumb": still, "unix": 1766000000.0 + i * 90000.0})


## Buttons a screen reaches by bumpers rather than the d-pad (its tab strip): every Button whose
## parent holds several toggle buttons.
static func _buttons_named(root: Node, _hint: String) -> Array:
	var out: Array = []
	for b: Node in root.find_children("*", "Button", true, false):
		if (b as Button).toggle_mode or (b as Button).button_group != null:
			out.append(b)
	return out


## The Command view's boxes are drawn, not Controls (robots/sphere/command_overlay.gd keeps
## their rects in `panels`): each must be on screen, and clear of the HUD's texts and each other.
func _command_pass() -> void:
	var cam: SphereCam = so.get("cam")
	var w: Node = so.get("w")
	var hud: Node = w.get("hud")
	# [v8bot] Owner: an event banner sat right on the Command view's hint. Raise an event so
	# its banner is up (it must step aside), and paint a zone so the card's "Robots here" row shows
	# (with --robots=scoopie:3 the crew has robots to count).
	var ev: WorldEvents = w.get("events") as WorldEvents
	if ev != null and ev.active.is_empty():
		ev.start_random()
	var crew_: SphereCrew = SphereCrew.active
	if crew_ != null and crew_.hub_cell >= 0:
		var around: PackedInt32Array = crew_.grid.cells_around(crew_.hub_cell, 2)
		for k: int in mini(2, around.size() - 8):
			crew_.set_zone_cell("clean", around[8 + k], true)
	cam.view = "command"
	so.get("crews").call("on_view", so)
	await _wait_s(2.5)
	var ov: CommandOverlay = null
	for n: Node in get_tree().root.find_children("*", "Control", true, false):
		if n is CommandOverlay:
			ov = n
	if ov == null:
		_report("command", "missing", "Command view overlay", "")
	else:
		# Long controller glyph names need their own pass. Keep the device
		# chosen by the player outside the staged Command audit.
		var was_pad := ov.cmd.using_pad
		var style := Settings.glyph_style
		ov.cmd.using_pad = false
		await _each_size("command", func(cfg: String) -> void: await _check_command(cfg, ov, hud))
		ov.cmd.using_pad = true
		Settings.glyph_style = PadGlyphs.Style.PLAYSTATION
		await _each_size("command-pad", func(cfg: String) -> void: await _check_command(cfg, ov, hud))
		ov.cmd.dispatch_hint = "Sprocket-99  ·  " + tr("On my way to work.")
		ov.cmd._hint_left = 60.0
		await _each_size("command-reply", func(cfg: String) -> void: await _check_command(cfg, ov, hud))
		ov.cmd.dispatch_hint = ""
		ov.cmd._hint_left = 0.0
		ov.cmd.using_pad = was_pad
		Settings.glyph_style = style
	cam.view = "follow"
	so.get("crews").call("on_view", so)
	await _wait_s(1.5)


func _check_command(cfg: String, ov: CommandOverlay, hud: Node) -> void:
	ov.queue_redraw()
	await _frames(2)
	var view: Rect2 = get_viewport().get_visible_rect()
	var ps: Array[Dictionary] = ov.panels.duplicate()
	if not _counted.has("command"):
		_counted["command"] = true
		print("[ui-audit] screen command: %d drawn boxes (%s)" % [ps.size(), ", ".join(PackedStringArray(ps.map(func(p: Dictionary) -> String: return str(p["name"]))))])
	var huds: Array[Control] = UIAudit.content_of([hud]) if hud else []
	var ev: WorldEvents = so.get("w").get("events") as WorldEvents  # [v8bot] the event banner too
	if ev != null and ev.hud != null:
		huds.append_array(UIAudit.content_of([ev.hud]))
		if not _counted.has("command_event"):
			_counted["command_event"] = true
			print("[ui-audit] command: event %s up" % str(ev.active.get("id", "none")))
	for i: int in ps.size():
		var r: Rect2 = ps[i]["rect"]
		var nm: String = str(ps[i]["name"])
		if not view.grow(1.5).encloses(r):
			_report(cfg, "offscreen", "command " + nm, "%s view %dx%d" % [_r(r), roundi(view.size.x), roundi(view.size.y)])
		for j: int in range(i + 1, ps.size()):
			var x: Rect2 = r.intersection(ps[j]["rect"])
			if minf(x.size.x, x.size.y) >= UIAudit.OVERLAP_MIN:
				_report(cfg, "overlap", "command %s with %s" % [nm, ps[j]["name"]], _r(x))
		for c: Control in huds:
			var x2: Rect2 = r.intersection(UIAudit.clip_rect(c, UIAudit.rect_of(c)))
			if minf(x2.size.x, x2.size.y) >= UIAudit.OVERLAP_MIN:
				_report(cfg, "overlap", "command %s with HUD %s" % [nm, UIAudit.short_path(c)], "\"%s\" %s" % [UIAudit.text_of(c).left(32), _r(x2)])


func _cards_pass(w: Node, hud: HUD) -> void:
	var ev: WorldEvents = w.get("events") as WorldEvents
	if ev:
		if not ev.active.is_empty():
			ev.active.clear()
		ev.start("supply_drop", true)
	var thought := ThoughtBubble.new()
	add_child(thought)
	thought.show_line(tr(LONG_LINE), "lumi", w.get("patch") as Node3D)
	await _wait_s(1.0)
	await _each_size("cards/thought", func(cfg: String) -> void: _audit(cfg, "cards", [thought], false))
	thought.queue_free()
	Subtitles.current._queue.clear()  # the banner waits for a free message bar
	Subtitles.current.show_now("")
	await _wait_s(0.6)
	var roots: Array = [hud] + ([ev.hud] if ev and ev.hud else [])
	await _each_size("cards/event", func(cfg: String) -> void: _audit(cfg, "cards", roots, false))
	var hp: HubPurpose = so.get("sites").get("purpose") as HubPurpose if so.get("sites") else null
	if hp:  # the base card, on its longest name
		var card: Control = hp.get("_card")
		hp.set_process(false)
		(hp.get("_card_title") as Label).text = HubPlan.hub_name(hp.planet, 2).to_upper()
		(hp.get("_card_body") as Label).text = tr("All %d bases are awake. Build the drive at the rocket.") % HubPlan.main_total(hp.planet)
		(hp.get("_card_body") as Label).show()  # off while the card only names the base
		card.show()
		await _each_size("cards/base", func(cfg: String) -> void: _audit(cfg, "cards", [card], false))
		card.hide()
		hp.set_process(true)
	DevHooks.args["banner-hold"] = "600"
	var b := WorldBanner.new()
	w.add_child(b)
	b._build(CradleMode.current_world())
	await _wait_s(2.2)
	await _each_size("cards/planet", func(cfg: String) -> void: _audit(cfg, "cards", [b], false))
	b.queue_free()
	DevHooks.args.erase("banner-hold")


## [v7look] A base's arrival title (hub_purpose.gd show_title), the hub with the longest words in this
## language, with a long WREN line up: it must fit the screen, wrap without cutting, and stay clear of
## the top-right cards (they step aside), the cube counter and the subtitle bar.
func _arrival_pass() -> void:
	var w: Node = so.get("w")
	var hud: HUD = w.get("hud") as HUD
	var sites: Node = so.get("sites")
	var hp: HubPurpose = sites.get("purpose") as HubPurpose if sites else null
	var subs: Subtitles = Subtitles.current
	if hp == null or hud == null or subs == null:
		_report("arrival", "missing", "arrival title", "purpose=%s hud=%s subs=%s" % [hp != null, hud != null, subs != null])
		return
	var best: int = -1
	var most: int = -1
	for i: int in range(1, HubPlan.main_total(hp.planet) + 1):
		var n: int = HubPlan.hub_name(hp.planet, i).length() * 3 + tr(HubPlan.reason(hp.planet, i)).length()
		if HubPlan.hub_name(hp.planet, i) != "" and n > most:
			most = n
			best = i
	if best < 0:
		_report("arrival", "missing", "arrival title", "no hub with a name")
		return
	print("[ui-audit] screen arrival: the title of hub %d (%s)" % [best, HubPlan.hub_name(hp.planet, best)])
	await _each_size("arrival", func(cfg: String) -> void:
		subs.show_now(tr(LONG_LINE), "wren")
		hp.show_title(best)
		await _wait_s(0.9)  # faded in, and the HUD faded out
		# A slow picture (software rendering) is only a few frames in by now, with the HUD still fading:
		# that read as "the hotbar still up". Both fades run on the game's clock, so wait for the title.
		for i: int in 120:
			var title_: Control = hp.title_node()
			if title_ == null or title_.modulate.a >= 0.99:
				break
			await _frames(1)
		_check_arrival(cfg, hp, hud, subs))
	var t: Control = hp.title_node()
	if t:
		t.queue_free()
	hud.hold_corner(0.0)
	subs.hush(0.0)
	subs.clear()
	await _frames(2)


func _check_arrival(cfg: String, hp: HubPurpose, hud: HUD, subs: Subtitles) -> void:
	var t: Control = hp.title_node()
	if t == null:
		_report(cfg, "missing", "arrival title", "not shown")
		return
	var view: Rect2 = get_viewport().get_visible_rect()
	var tr_: Rect2 = UIAudit.rect_of(t)
	if not view.grow(1.5).encloses(tr_):
		_report(cfg, "offscreen", "arrival title", "%s view %dx%d" % [_r(tr_), roundi(view.size.x), roundi(view.size.y)])
	for l: Node in t.get_children():
		if l is Label:
			var why: String = UIAudit.label_clipped(l as Label)
			if why != "":
				_report(cfg, "clipped", "arrival title", "\"%s\" %s" % [(l as Label).text.left(32), why])
	var others: Dictionary = {"the top-right cards": hud.corner_rect(), "the subtitle bar": UIAudit.rect_of(subs.pill()) if subs.pill().visible and not subs.hushed() else Rect2()}
	if not subs.hushed():
		_report(cfg, "covers", "arrival title with WREN's bar still up", "the bar should fade out while the title shows")
	var bottom: Control = hud.get("_bottom") as Control
	if bottom and bottom.is_visible_in_tree() and bottom.modulate.a > 0.05:
		_report(cfg, "covers", "arrival title with the hotbar still up", "alpha %.2f" % bottom.modulate.a)
	var tl: Control = hud.get("_top_left") as Control
	if tl and tl.is_visible_in_tree():
		for c: Control in UIAudit.content_of([tl]):
			others["the cube counter"] = UIAudit.rect_of(c) if not others.has("the cube counter") else (others["the cube counter"] as Rect2).merge(UIAudit.rect_of(c))
	if DevHooks.has("ui-audit-verbose"):
		print("[ui-audit] arrival %s title %s %s" % [cfg, _r(tr_), ", ".join(PackedStringArray(others.keys().map(func(k: String) -> String: return "%s %s" % [k, _r(others[k])])))])
	for k: String in others:
		var x: Rect2 = tr_.intersection(others[k])
		if minf(x.size.x, x.size.y) >= UIAudit.OVERLAP_MIN:
			_report(cfg, "overlap", "arrival title with " + k, "title %s other %s" % [_r(tr_), _r(others[k])])


## Every page of the Locker: each list of Lumi's builder (rows, swatches, saved looks), then the
## other tabs on the rail.
func _locker_pass(cl: CanvasLayer) -> void:
	var lp := cl.find_children("*", "LockerPanel", true, false)[0] as LockerPanel
	if DevHooks.has("ui-audit-locker-full"):  # a save further on: robots to dress, a few pets and hats
		for id: String in ["salvage_logic", "haul_rig"]:
			Research.unlock_story(id)
		GameState.flags["pet_friends"] = ["Biscuit", "Domino", "Mochi"]
		GameState.flags["trail_cat"] = 1
		Glim.st()["owned"] = [Glim.key_of("hats", "cap_red")]
		LumiStyle.save_look(0, LumiStyle.preset("aurora"), "Aurora")
		(lp._editor as LumiBuilder)._set_value("paint", Color("#48dcff"))
		(lp._editor as LumiBuilder)._set_value("head", "none")
		await _wait_s(1.3)
	var pages := DevHooks.get_s("ui-audit-locker-all", "1")
	var only: PackedStringArray = [] if pages == "1" else pages.split(",")
	for slot: String in (lp._editor as LumiBuilder)._order:
		if not only.is_empty() and slot not in only:
			continue
		(lp._editor as LumiBuilder)._select(slot)
		await _each_size("locker/" + slot, func(cfg: String) -> void: _audit(cfg, "locker", [cl]))
	for b: Button in lp._who_btns.duplicate():
		var who := str(b.get_meta("who"))
		if b.disabled or who == lp.editing() or (not only.is_empty() and who.trim_prefix("target:") not in only):
			continue
		lp.set_editing(who)
		await _wait_s(0.3)
		await _each_size("locker/" + who.trim_prefix("target:"), func(cfg: String) -> void: _audit(cfg, "locker", [cl]))


## Q13. Bot Bay is a stand-alone workbench. Open each machine once per
## locale, and leave the usual first-selection audit unchanged by default.
func _bench_pass(w: Node, solo: String) -> void:
	var up := UpgradesScreen.new()
	up.solo = solo
	up.fleet = w.get("fleet")
	up.hub = w.get("hub")
	w.add_child(up)
	await _frames(2)
	up.open_screen()
	await _wait_s(0.6)
	if solo.is_empty():
		for t: Dictionary in UpgradesScreen.TABS:
			var id: String = str(t["id"])
			if not UpgradesScreen.tab_visible(id, w):
				continue
			up.call("_set_tab", id)
			await _wait_s(0.2)
			await _bench_sizes(up, "workbench/" + id)
	else:
		await _bench_sizes(up, "botbay")
	await _bench_picks(up, solo)
	up.close_screen()
	await _wait_s(0.3)
	up.queue_free()
	get_tree().paused = false
	await _frames(2)


## --ui-audit-bench=TAB:ROW[:CUBES[:PARTS[:LEVEL]]],... looks at chosen rows in chosen states, one
## picture each: patch:compartment_size:0 (too dear), patch:baler:900:0:1 (bought out). The tab
## "bots" is the Bot Bay (it is opened as soon as one is listed).
func _bench_picks(up: UpgradesScreen, solo: String) -> void:
	var purse: Dictionary = GameState.currencies.duplicate()
	var levels: Dictionary = GameState.upgrades.duplicate()
	for spec: String in _list("ui-audit-bench", []):
		var bits := spec.split(":")
		if bits.size() < 2 or (bits[0] == "bots") != (solo == "bots"):
			continue
		if bits.size() > 2:
			GameState.currencies["cubes"] = BigNum.from_float(float(bits[2]))
		if bits.size() > 3:
			GameState.currencies["parts"] = BigNum.from_float(float(bits[3]))
		if bits.size() > 4:
			GameState.upgrades[bits[1]] = int(bits[4])
		up.call("_set_tab", bits[0])
		await _wait_s(0.2)
		var page := "%s/%s" % ["botbay" if solo == "bots" else "workbench", "_".join(bits.slice(1))]
		if not up._panel is ListDetail or not (up._panel as ListDetail).select_id(bits[1]):
			_report(page, "missing", bits[1], "could not select the listed item")
			continue
		await _each_size(page, func(cfg: String) -> void:
			await _check_detail(cfg, up)
			_audit(cfg, "workbench", [up]))
		GameState.currencies = purse.duplicate()
		GameState.upgrades = levels.duplicate()


func _bench_sizes(up: UpgradesScreen, page: String) -> void:
	var screen: String = "workbench" if up.solo.is_empty() else "botbay"
	await _each_size(page, func(cfg: String) -> void:
		_audit(cfg, screen, [up], true, _tab_buttons_of(up))
		await _check_detail(cfg, up)
		if DevHooks.has("ui-audit-rows"):
			await _bench_rows(cfg, screen, up))


func _bench_rows(cfg: String, screen: String, up: UpgradesScreen) -> void:
	# Contracts are a board, not a list. A missing expected list is
	# significant, otherwise a closed screen could report a perfect pass.
	var ld := up._panel as ListDetail
	if ld == null or not ld.is_visible_in_tree():
		if DevHooks.has("bench-all") and up._tab in ["patch", "research", "bots"]:
			_report(cfg, "missing", up._tab, "expected a visible item list")
		return
	var keep := ld._sel
	var ids := PackedStringArray()
	for item: Dictionary in ld._items:
		ids.append(str(item.get("id", "")))
	var checked := 0
	for id: String in ids:
		var row := "%s row %s" % [cfg, id]
		if id.is_empty() or not ld.select_id(id):
			_report(row, "missing", id, "could not select the listed item")
			continue
		await _frames(3)  # allow the list and selected category to resize
		await _check_detail(row, up)
		if ld._sel != id:
			_report(row, "changed", id, "selection moved to " + ld._sel)
			continue
		_audit(row, screen, [up], false)
		checked += 1
	print("[ui-audit] rows %s %d/%d" % [cfg, checked, ids.size()])
	if checked == 0:
		_report(cfg, "empty", up._tab, "no rows visited")
	if not keep.is_empty():
		ld.select_id(keep)
		await _frames(3)


## [g7] The detail pane of a list screen (ui/list_detail.gd) with the item's picture up: the
## name, sentence, stat line, price and button must all show without scrolling ("12 -> 17" was cut
## through under the picture at scale 1). The pane may scroll only when the picture has given way.
func _check_detail(cfg: String, screen: Node) -> void:
	await _wait_s(0.6)  # the pane refits on its refresh tick
	for n: Node in screen.find_children("*", "", true, false):
		if n is ListDetail and (n as ListDetail).is_visible_in_tree():
			var ld: ListDetail = n
			if ld.picture_shown() and not ld.detail_fits():
				_report(cfg, "clipped", "detail pane under the item picture", "the pane needs scrolling with the picture up")


func _tab_buttons_of(up: Node) -> Array:
	var out: Array = []
	var d: Variant = up.get("_tab_btns")
	if d is Dictionary:
		out.append_array((d as Dictionary).values())
	return out


## The prompts that sit over the hotbar (wake a far hub's landmark, the planet's BASES line) must
## fit the screen in every language. [hud2] As drawn: wrapped at the safe width, two lines at most.
func _check_prompts(cfg: String, hud: Node) -> void:
	var view: Rect2 = get_viewport().get_visible_rect()
	var prompt: Label = hud.get("_prompt") as Label
	var texts: Array[String] = []
	var sites: Node = so.get("sites")
	var hp: Object = sites.get("purpose") if sites else null
	if hp:
		var site0: int = int(hp.get("site"))
		for i: int in range(1, HubPlan.main_total(str(hp.get("planet"))) + 1):
			hp.set("site", i)
			var p: String = str(hp.call("landmark_prompt"))
			if p != "":
				texts.append(p)
			texts.append(tr("E   Wake the %s  (%s)") % [HubPlan.landmark_name(str(hp.get("planet")), i), Outposts.cost_text(HubPlan.wake_cost(str(hp.get("planet"))))])
		hp.set("site", site0)
	if prompt:
		# [hud2] Measured as the prompt lays it out (ui/world_prompt.gd wraps at the HUD's safe width):
		# its widest line must keep HudReadable.SAFE from both screen edges, in at most two lines.
		var safe_w: float = view.size.x - 2.0 * HudReadable.SAFE
		for t: String in texts:
			var m: Dictionary = (prompt as WorldPrompt).measure(t) if prompt is WorldPrompt else {"w": prompt.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, prompt.get_theme_font_size("font_size")).x, "lines": 1}
			if float(m["w"]) > safe_w:
				_report(cfg, "offscreen", "prompt", "\"%s\" wants %d px, safe width %d" % [t.left(48), roundi(float(m["w"])), roundi(safe_w)])
			if int(m["lines"]) > 2:
				_report(cfg, "clipped", "prompt", "\"%s\" takes %d lines" % [t.left(48), int(m["lines"])])
	var pl: Label = hud.get("_planet_label") as Label
	if pl and pl.is_visible_in_tree():
		var why: String = UIAudit.label_clipped(pl)
		var r: Rect2 = UIAudit.rect_of(pl)
		if why != "" or not view.grow(1.5).encloses(r):
			_report(cfg, "clipped", "planet line", "\"%s\" %s" % [pl.text, why if why != "" else _r(r)])


# --- Gamepad pass -------------------------------------------------------------------------
# [v6screens] Each screen driven by controller buttons only (real InputEventJoypadButton events,
# through the game's own input map): the focus is on a shown control of the screen when it opens
# and after every d-pad press, and B closes it (Settings: back to the menu it came from).

func _press(btn: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.device = 0
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(2)
	var r := InputEventJoypadButton.new()
	r.button_index = btn
	r.device = 0
	r.pressed = false
	Input.parse_input_event(r)
	await _frames(2)


func _pad_focus_ok(cfg: String, roots: Array, when: String) -> bool:
	var f: Control = get_viewport().gui_get_focus_owner()
	var ok: bool = f != null and f.is_visible_in_tree()
	if ok:
		ok = false
		for r: Variant in roots:
			if r != null and is_instance_valid(r) and (r as Node).is_ancestor_of(f):
				ok = true
	if not ok:
		_report(cfg, "pad", "focus lost " + when, "focus on %s" % (UIAudit.short_path(f) if f else "nothing"))
	return ok


## Walks the screen with the d-pad (down, then up) and reports where the focus gets lost.
func _pad_walk(cfg: String, roots: Array, downs: int = 14) -> int:
	if UIAudit.focusables(roots).is_empty():
		return 0  # nothing to focus (a page to read): B must still close it
	if not _pad_focus_ok(cfg, roots, "when it opens"):
		return 0
	var seen: Dictionary = {}
	for i: int in downs:
		await _press(JOY_BUTTON_DPAD_DOWN)
		if not _pad_focus_ok(cfg, roots, "after d-pad down x%d" % (i + 1)):
			return seen.size()
		seen[get_viewport().gui_get_focus_owner()] = true
	for i: int in 3:
		await _press(JOY_BUTTON_DPAD_UP)
		if not _pad_focus_ok(cfg, roots, "after d-pad up x%d" % (i + 1)):
			break
	return seen.size()


func _pad_pass() -> void:
	var w: Node = so.get("w")
	var cfg: String = "pad en 1280x720@1.00"
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.0
	Settings.apply_ui_scale()
	# Pause, then Settings from it.
	var pm: PauseMenu = w.get("pause_menu") as PauseMenu
	if pm:
		await _press(JOY_BUTTON_START)
		await _wait_s(0.4)
		if not pm.is_open:
			_report(cfg, "pad", "Start does not open the pause menu", "")
			pm.open_menu()
			await _wait_s(0.4)
		var n: int = await _pad_walk(cfg + " pause", [pm])
		print("[ui-audit] pad pause: %d controls reached" % n)
		var sp: SettingsPanel = pm.get("_settings")
		pm.call("_open_settings")
		await _wait_s(0.4)
		n = await _pad_walk(cfg + " settings", [sp], 10)
		print("[ui-audit] pad settings: %d controls reached" % n)
		await _press(JOY_BUTTON_B)
		await _wait_s(0.3)
		if sp.is_open:
			_report(cfg + " settings", "pad", "B does not close Settings", "")
		elif pm.is_open:
			_pad_focus_ok(cfg + " settings", [pm], "back on the pause menu")
		await _press(JOY_BUTTON_B)
		await _wait_s(0.4)
		if pm.is_open:
			_report(cfg + " pause", "pad", "B does not close the pause menu", "")
			pm.close_menu()
		get_tree().paused = false
		await _frames(4)
	var up: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	if up:
		up.open_screen()
		await _wait_s(0.6)
		var n2: int = await _pad_walk(cfg + " workbench", [up])
		print("[ui-audit] pad workbench: %d controls reached" % n2)
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		await _wait_s(0.3)
		_pad_focus_ok(cfg + " workbench", [up], "after RB (next tab)")
		await _press(JOY_BUTTON_B)
		await _wait_s(0.5)
		if up.is_open:
			_report(cfg + " workbench", "pad", "B does not close the workbench", "")
			up.close_screen()
		get_tree().paused = false
		await _frames(4)
	var cl: CanvasLayer = LockerPanel.open_overlay(w)
	await _wait_s(0.6)
	var n3: int = await _pad_walk(cfg + " locker", [cl], 6)
	print("[ui-audit] pad locker: %d controls reached" % n3)
	await _press(JOY_BUTTON_B)
	await _wait_s(0.6)
	if is_instance_valid(cl) and not cl.has_meta("closing") and cl.is_inside_tree():
		_report(cfg + " locker", "pad", "B does not close the locker", "")
		cl.queue_free()
	get_tree().paused = false
	await _frames(4)
	var layers: Node = so.get("layers")
	var gv: GlobeView = layers.get("survey") as GlobeView if layers else null
	if gv:
		await _press(JOY_BUTTON_BACK)  # Juno's button: the map is one of his pages
		await _wait_s(0.8)
		var jh := JunoHub.of(w)
		if not jh.is_open:
			_report(cfg + " survey", "pad", "View does not open Juno's pages", "")
			jh.open("map")
		else:
			jh.go("map")
		await _wait_s(0.8)
		await _press(JOY_BUTTON_B)
		await _wait_s(0.6)
		if gv.is_open:
			_report(cfg + " survey", "pad", "B does not close the survey map", "")
			gv.close_view()
			await _wait_s(0.5)
		else:
			print("[ui-audit] pad survey: View opens Juno's pages with the map, B closes it")
		so.call("set_input", true)
		get_tree().paused = false
	for e: Dictionary in _extra_screens():
		if str(e["name"]).ends_with("_far"):
			continue  # the same screens again, only fuller
		await (e["open"] as Callable).call()
		await _wait_s(0.6)
		var nm: String = cfg + " " + str(e["name"])
		var n4: int = await _pad_walk(nm, [(e["root"] as Callable).call()], 8)
		print("[ui-audit] pad %s: %d controls reached" % [e["name"], n4])
		await _press(JOY_BUTTON_B)
		await _wait_s(0.6)
		if bool((e["is_open"] as Callable).call()):
			_report(nm, "pad", "B does not close the " + str(e["name"]), "")
			await (e["close"] as Callable).call()
			await _wait_s(0.4)
		get_tree().paused = false
		await _frames(4)
	await PadPass.run(self)


func _pad_title(mm: Node) -> void:
	var cfg: String = "pad en 1280x720@1.00 title"
	get_tree().root.size = Vector2i(1280, 720)
	Settings.ui_scale = 1.0
	Settings.apply_ui_scale()
	await _frames(4)
	var ui: Control = mm.get("_ui") as Control
	var n: int = await _pad_walk(cfg, [ui], 6)
	print("[ui-audit] pad title: %d controls reached" % n)
	mm.call("_open_settings")
	await _wait_s(0.4)
	var sp: SettingsPanel = mm.get("_settings")
	await _pad_walk(cfg + " settings", [sp], 8)
	await _press(JOY_BUTTON_B)
	await _wait_s(0.4)
	if sp.is_open:
		_report(cfg + " settings", "pad", "B does not close Settings", "")
		sp.close_panel()
	else:
		_pad_focus_ok(cfg, [ui], "back on the title menu")
	await PadPass.run_title(self, mm)


# --- Title screen ------------------------------------------------------------------------

## The title built again (in the language set now), once it has faded in.
func _title_again() -> Node:
	get_tree().reload_current_scene()
	await _frames(3)
	var until: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until:
		var mm: Node = get_tree().current_scene
		if mm != null and mm.get("_main") != null and not bool(mm.get("building")) and int(mm.get("_intro_ms")) < 0 and not Loader.busy():
			await _wait_s(0.2)
			return mm
		await _frames(1)
	return null


## The Profiles page with none, one and three profiles played, and each of its questions. The slots
## are shown from made-up summaries (ProfileSlots.dev_summaries); no file is written.
func _profiles_pass(mm: Node) -> void:
	var pk: ProfilePicker = mm.get("_picker")
	var keep: Dictionary = ProfileSlots.dev_summaries.duplicate()
	var names: Array[String] = ["", "Mira", "Grandma's second try, 24"]
	for played: int in [0, 1, 3]:
		for n: int in range(1, SaveManager.PROFILES + 1):
			var on: bool = n <= played
			ProfileSlots.dev_summaries[n] = ProfileSlots.summary_from({"name": names[n - 1], "worlds": [{"name": "Verdance", "slot": 0}]},
				{"stats": {"time_played": 45540.0 / n}, "currencies": {"cubes": BigNum.from_float(999990.0 / n).serialize()},
				"flags": {"last_district": "Lantern Court"}}, n) if on else ProfileSlots.summary_from({}, {}, n)
		pk.call("_rebuild")
		if not pk.visible:
			mm.call("_open_profiles")
		else:
			pk.call("_focus", Vector2i(0, 0))
		await _wait_s(0.4)
		await _each_size("profiles/" + str(played), func(cfg: String) -> void: _audit(cfg, "profiles", [pk]))
	for q: Array in [["name", "_ask_name"], ["rename", "_rename"], ["delete", "_delete"], ["start_over", "_new"]]:
		pk.callv(str(q[1]), [3, false] if q[0] == "start_over" else [3])
		await _wait_s(0.3)
		await _each_size("profiles/" + str(q[0]), func(cfg: String) -> void: _audit(cfg, "profiles", [pk.get("_dialog")]))
		pk.call("_close_dialog")
		await _frames(2)
	ProfileSlots.dev_summaries = keep
	pk.close_picker()
	await _frames(2)


func _run_title() -> void:
	# [v8ui] Owner item 76: the audit used whatever save was on disk (or none, so no Continue button
	# at all), and a short line fit. Audit the title with the longest Continue line instead
	# ("Verdance · 12h 51m · 999.99K cubes · 28 Nov 19:30"); --ui-audit-real-save keeps the real one.
	if not DevHooks.has("ui-audit-real-save"):
		DevHooks.args["menu-long-save"] = "1"
	for loc: Variant in _list("ui-audit-locales", LOCALES):
		_set_locale(str(loc))
		if _want("title_first"):
			var long: bool = DevHooks.args.erase("menu-long-save")
			DevHooks.args["menu-nosave"] = "1"
			var first: Node = await _title_again()
			if first:
				await _each_size("title_first", func(cfg: String) -> void: _audit(cfg, "title_first", [first.get("_ui")]))
			DevHooks.args.erase("menu-nosave")
			if long:
				DevHooks.args["menu-long-save"] = "1"
		var mm: Node = await _title_again()
		if mm == null:
			_report("title " + str(loc), "missing", "title", "no scene")
			continue
		var ui: Control = mm.get("_ui") as Control
		if _want("title"):
			if DevHooks.has("ui-audit-ring") and UIFeel.get_feel():
				UIFeel.get_feel().pointer = false  # as with keys or a controller: the focus shows
			await _each_size("title", func(cfg: String) -> void: _audit(cfg, "title", [ui]))
		if _want("profiles"):
			await _profiles_pass(mm)
		if _want("choice"):
			var box := ChoiceBox.ask(tr("Graphics"),
				tr("Graphics are set to {now}, which is heavy for this computer. {low} runs smoother. You can change this in Settings.").format({"now": tr("High"), "low": tr("Low")}),
				[tr("Keep {preset}").format({"preset": tr("High")}), tr("Use {preset}").format({"preset": tr("Low")})], false)
			await _wait_s(0.3)
			await _each_size("choice", func(cfg: String) -> void: _audit(cfg, "choice", [box]))
			box.answer(0)
			await _frames(2)
		if _want("title_settings"):
			mm.call("_open_settings")
			await _wait_s(0.4)
			var sp: SettingsPanel = mm.get("_settings")
			for i: int in SettingsPanel.TABS.size():
				sp.select_tab(i)
				var tabs: Array = sp.get("_tab_buttons")
				if i > 0:
					(tabs[i] as Control).grab_focus()  # as "More settings" and the bumpers do
				await _wait_s(0.1)
				await _each_size("title_settings/" + SettingsPanel.TABS[i], func(cfg: String) -> void: _audit(cfg, "settings", [sp], true, tabs))
			sp.close_panel()
	if _want("pad"):
		_set_locale("en")
		get_tree().reload_current_scene()
		await _wait_s(1.5)
		await _pad_title(get_tree().current_scene)
