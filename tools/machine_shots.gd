class_name MachineShots
extends Node
## Dev: renders a PNG of every machine screen (what Lumi opens with E at a machine), for the
## machine-screen redesign. Rendered runs only (a headless run has no pixels to save):
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##     --rendering-driver opengl3 --resolution 1280x720 -- --fresh --orbit --no-intro --quality=0 \
##     --give=48 --machine-shots=/abs/outdir [--machine-shots-list=workbench,botbay,locker] \
##     [--machine-shots-scale=1.5] [--machine-shots-wait=1.5] [--machine-shots-timeout=900]
## Waits for the world (loader done), gives currencies and unlocks what the screens need
## (--bench-all, Bot Bay, Fabricator, Glim, CDs, radio, nursery, Requests), then for each screen:
## opens it, waits --machine-shots-wait wall seconds, saves OUTDIR/NAME.png, and for list screens
## a second shot NAME_row2.png with the second row selected; closes it. Quits with exit 0
## (1 when nothing was saved or the timeout hit). Prints `[machine-shots] saved PATH` and
## `[machine-shots] skip NAME: reason`. A list name picks NAME and every NAME_* screen
## (`workbench` = all the workbench tabs). Default list: SCREENS; EXTRA screens only when named.
## Contact sheet: python3 tools/contact_sheet.py OUTDIR SHEET.jpg

## Machine screens, in order (each also has its NAME_row2 shot when it is a list).
const SCREENS: Array[String] = [
	"workbench_upgrades", "workbench_rocket", "workbench_build", "workbench_research", "workbench_requests",
	"workbench_stations", "workbench_telescope",
	"botbay", "botbay_fleet", "fabricator", "locker", "locker_lumi", "glim", "rockets", "telescope",
	"tunes", "scratched_cd", "extras_radio", "extras_album", "extras_nursery", "document",
]
## Not machines; only when named in --machine-shots-list.
const EXTRA: Array[String] = ["botbay_tiers", "codex", "system", "survey", "ark", "panel_build", "panel_upgrades", "panel_hub", "hub_card"]
const TAG: String = "[machine-shots]"

var so: Node  # SliceOrbit
var w: Node  # the slice (world)
var out_dir: String = ""
var saved: int = 0
var skipped: Array[String] = []
var _t0: int = 0


static func attach(p_so: Node) -> MachineShots:
	var r := MachineShots.new()
	r.name = "MachineShots"
	r.so = p_so
	p_so.add_child(r)
	return r


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t0 = Time.get_ticks_msec()
	out_dir = DevHooks.get_s("machine-shots", "")
	if out_dir == "" or out_dir == "1":
		out_dir = ProjectSettings.globalize_path("res://screenshots/machine_shots")
	if not out_dir.begins_with("/"):
		out_dir = ProjectSettings.globalize_path("res://" + out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var limit: float = DevHooks.get_f("machine-shots-timeout", 900.0)
	get_tree().create_timer(limit, true, false, true).timeout.connect(_on_timeout)
	_run.call_deferred()


func _on_timeout() -> void:
	print("%s TIMEOUT after %.0f s (saved %d)" % [TAG, (Time.get_ticks_msec() - _t0) / 1000.0, saved])
	get_tree().quit(1)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Wall-clock wait: game timers crawl on software GL.
func _wait(s: float) -> void:
	await DevHooks.wait_wall_for(s)


func _wanted() -> Array[String]:
	var req: String = DevHooks.get_s("machine-shots-list", "")
	if req == "" or req == "1":
		return SCREENS.duplicate()
	var out: Array[String] = []
	for r: String in req.split(",", false):
		var n: String = r.strip_edges()
		for s: String in SCREENS + EXTRA:
			if (s == n or s.begins_with(n + "_")) and not (s in out):
				out.append(s)
		if not (n in SCREENS + EXTRA) and not (SCREENS + EXTRA).any(func(s: String) -> bool: return s.begins_with(n + "_")):
			_skip(n, "unknown screen name (known: %s)" % ", ".join(PackedStringArray(SCREENS + EXTRA)))
	return out


func _run() -> void:
	w = so.get("w")
	# The world is up: the loader gone and the slice no longer building.
	var ld: Node = get_tree().root.get_node_or_null("Loader")
	while (ld != null and ld.has_method("busy") and bool(ld.call("busy"))) or (w != null and bool(w.get("building"))) or w == null or w.get("patch") == null:
		await _frames(5)
		if w == null:
			w = so.get("w")
	await _wait(DevHooks.get_f("machine-shots-settle", 3.0))
	print("%s world ready %.0f s into the run, saving to %s" % [TAG, Time.get_ticks_msec() / 1000.0, out_dir])
	if DevHooks.has("machine-shots-scale"):
		Settings.ui_scale = DevHooks.get_f("machine-shots-scale", 1.0)
		Settings.apply_ui_scale()
	_prepare()
	await _frames(3)
	for n: String in _wanted():
		var t: int = Time.get_ticks_msec()
		await _shoot(n)
		get_tree().paused = false
		if so.has_method("set_input"):
			so.call("set_input", true)
		await _frames(2)
		if DevHooks.has("machine-shots-verbose"):
			print("%s %s took %.1f s" % [TAG, n, (Time.get_ticks_msec() - t) / 1000.0])
	print("%s done: %d saved, %d skipped (%s) in %.0f s" % [TAG, saved, skipped.size(), ", ".join(PackedStringArray(skipped)), (Time.get_ticks_msec() - _t0) / 1000.0])
	get_tree().quit(0 if saved > 0 else 1)


## Plausible mid-game content: currencies, the bench's tabs, Requests, Glim, a few CDs, the radio
## and the nursery built (the Keepsakes tabs need them).
func _prepare() -> void:
	DevHooks.args["bench-all"] = "1"  # every workbench tab (UpgradesScreen.tab_visible)
	var give: Dictionary = {"cubes": 25000.0, "parts": 600.0, "seeds": 40.0}
	for pair: String in DevHooks.get_s("machine-shots-give", "").split(",", false):
		var kv: PackedStringArray = pair.split(":")
		if kv.size() == 2:
			give[kv[0]] = float(kv[1])
	for cur: String in give:
		if Currencies.is_currency(cur):
			GameState.add_currency(cur, BigNum.from_float(float(give[cur])))
	GameState.flags["requests_unlocked"] = true
	Glim.set_found(true)
	for id: String in ["radio", "nursery"]:
		if not YardBuilds.built(id):
			YardBuilds.mark_built(id)
	Tunes.find_first_cd()  # the CD player opens from the first CD on (Tunes.radio_open)
	var songs: Array = Tunes.songs()
	for i: int in mini(5, songs.size()):
		Tunes.grant(str((songs[i] as Dictionary).get("id", "")), true)
	var crew: SphereCrew = SphereCrew.active  # a few robots: the Bot Bay's Tiers and Fleet rows
	if crew != null and crew.hub_cell >= 0 and crew.robots().is_empty() and not DevHooks.has("machine-shots-no-robots"):
		var around: PackedInt32Array = crew.grid.cells_around(crew.hub_cell, 2)
		for k: int in mini(3, around.size() - 1):
			crew.spawn("scoopie", 0, around[k + 1], crew.hub_cell, "Shot-%d" % k)
	if Subtitles.current:  # no WREN line over the screens
		Subtitles.current.hush(3600.0)


func _skip(n: String, why: String) -> void:
	skipped.append(n)
	print("%s skip %s: %s" % [TAG, n, why])


func _save(n: String) -> void:
	if DisplayServer.get_name() == "headless":  # a dry run: the screens open and close, no pixels
		saved += 1
		print("%s saved %s (headless: no file)" % [TAG, n])
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_skip(n, "empty viewport image (headless run? needs a rendered run)")
		return
	var path: String = out_dir.path_join(n + ".png")
	var err: Error = img.save_png(path)
	if err != OK:
		_skip(n, "save failed: %s" % error_string(err))
		return
	saved += 1
	print("%s saved %s" % [TAG, path])


## Opens screen `n`, saves it (and its second row), closes it.
func _shoot(n: String) -> void:
	var settle: float = DevHooks.get_f("machine-shots-wait", 1.5)
	var r: Dictionary = await _open(n)
	if r.has("skip"):
		_skip(n, str(r["skip"]))
		if r.has("close"):
			await (r["close"] as Callable).call()
		return
	await _wait(settle + float(r.get("extra_wait", 0.0)))
	await _save(n)
	var ldv: Variant = r.get("list")
	var lst: ListDetail = ldv as ListDetail if ldv is ListDetail and is_instance_valid(ldv) else null
	if lst:
		var rows: Array = lst._cat_items()
		var cur: String = str(lst.get("_sel"))
		var other: String = ""
		for it: Dictionary in rows:
			if str(it.get("id", "")) != cur:
				other = str(it.get("id", ""))
				break
		if other != "" and lst.select_id(other):
			await _wait(0.5)
			await _save(n + "_row2")
	elif r.has("second"):
		await (r["second"] as Callable).call()
		await _wait(0.6)
		await _save(n + "_row2")
	if r.has("close"):
		await (r["close"] as Callable).call()
	await _wait(0.4)


# --- Opening each screen --------------------------------------------------------------------
# _open returns {close: Callable, [list: ListDetail], [second: Callable], [extra_wait]} or {skip}.

func _open(n: String) -> Dictionary:
	match n:
		"workbench_upgrades": return await _bench("patch", "")
		"workbench_rocket": return await _bench("patch", "rocket")
		"workbench_build": return await _bench("build", "")
		"workbench_research": return await _bench("research", "")
		"workbench_requests": return await _bench("contracts", "")
		"workbench_stations": return await _bench_machine("stations_ctl")
		"workbench_telescope": return await _bench_machine("telescope_ctl")
		"botbay": return await _bay("")
		"botbay_fleet": return await _bay("fleet")
		"botbay_tiers": return await _bay("tiers")
		"fabricator": return await _fabricator()
		"locker": return await _locker("bots")
		"locker_lumi": return await _locker("target:lumi")
		"glim": return _glim()
		"rockets": return _rockets()
		"telescope": return _telescope()
		"tunes": return _tunes()
		"scratched_cd": return _scratched()
		"extras_radio": return _extras("radio")
		"extras_album": return _extras("album")
		"extras_nursery": return _extras("nursery")
		"document": return _document()
		"codex": return _codex()
		"panel_build", "panel_upgrades", "panel_hub": return await _panel(n)
		"hub_card": return await _hub_card()
		"system": return _system()
		"survey": return _survey()
		"ark": return _ark()
	return {"skip": "no opener"}


func _modal_closed() -> void:
	get_tree().paused = false
	if so.has_method("on_modal_closed"):
		so.call("on_modal_closed")


## The workbench on tab `tab` (and list category `cat`).
func _bench(tab: String, cat: String) -> Dictionary:
	var up: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	if up == null:
		return {"skip": "no workbench (w.upgrades)"}
	if not up.is_open:
		up.open_screen()
		if so.has_method("set_input"):
			so.call("set_input", false)
	up.call("_set_tab", tab)  # after open_screen: it jumps to the objective's tab
	await _frames(3)
	var close := func() -> void: up.close_screen()
	if str(up.get("_tab")) != tab:
		return {"skip": "tab %s did not open" % tab, "close": close}
	var lv: Variant = up.get("_panel")
	var lst: ListDetail = lv as ListDetail if lv is ListDetail else null
	if cat != "":
		if lst == null or not lst.categories.any(func(c: Array) -> bool: return str(c[0]) == cat):
			return {"skip": "no %s category on tab %s" % [cat, tab], "close": close}
		lst.set_category(cat)
		await _frames(2)
		if str(lst.get("_cat")) != cat:
			return {"skip": "category %s has no rows" % cat, "close": close}
	return {"close": close, "list": lst}


## [machines2] The workbench Build tab's Machines row `row_id` (the bale stations' or the
## telescope's controls, ui/stations_panel.gd / ui/telescope_panel.gd): the machines are stood up
## for the shot (as the --stations dev hook does, no reveal camera), then the row is selected.
func _bench_machine(row_id: String) -> Dictionary:
	if row_id == "stations_ctl":
		var st: Stations = Stations.of(w)
		if st == null:
			return {"skip": "no Stations in this world"}
		var sd: Dictionary = st.state()
		if st.conveyor == null:
			sd["conveyor"] = true
			st._spawn_conveyor()
		if st.recycler == null:
			sd["recycler"] = true
			st._spawn_recycler()
		if st.baler == null:
			st._spawn_baler(st.frontier_pos(), false)
			sd["baler"] = st.baler.to_dict()
		st.route_n = 2
	else:
		var t: Telescope = Telescope.of(w)
		if t == null:
			return {"skip": "no Telescope in this world"}
		t.state()["built"] = true
	var r: Dictionary = await _bench("build", "machines")
	if r.has("skip"):
		return r
	var lst: ListDetail = r.get("list") as ListDetail
	r.erase("list")  # one row: no second shot
	if lst == null or not lst.select_id(row_id):
		return {"skip": "no %s row in the Build tab's Machines" % row_id, "close": r["close"]}
	await _frames(3)
	return r


## The Bot Bay's own screen (built for the shot), on list category `cat`.
func _bay(cat: String) -> Dictionary:
	var bay: BotBay = BotBay.of(w, BotBay.HOME)
	if bay == null:
		return {"skip": "no Bot Bay in this world"}
	if not BotBay.built(BotBay.HOME):
		BotBay.mark_built(BotBay.HOME)
	Research.grant("salvage_logic")  # as BenchTiers.buy: the Scoopie can be built
	bay.open()
	await _frames(3)
	if not bay.is_open():
		return {"skip": "Bot Bay screen did not open"}
	var close := func() -> void: bay.screen.close_screen()
	var lv: Variant = bay.screen.get("_panel")
	var lst: ListDetail = lv as ListDetail if lv is ListDetail else null
	if cat != "":
		if lst == null:
			return {"skip": "Bot Bay has no list", "close": close}
		lst.set_category(cat)
		await _frames(2)
		if str(lst.get("_cat")) != cat:
			return {"skip": "Bot Bay category %s has no rows (add --robots=scoopie:3)" % cat, "close": close}
	return {"close": close, "list": lst}


## The Bot Fabricator (Tidewell's machine): built here for the shot; its panel is the Bot Bay's
## Fabricator category.
func _fabricator() -> Dictionary:
	GameState.flags["fabricator_unlocked"] = true
	BotFabricator.state(BotFabricator.planet_of(w))["built"] = true
	if BotFabricator.attach(w) == null:
		return {"skip": "BotFabricator.attach failed"}
	await _frames(2)
	var r: Dictionary = await _bay("fabricator")
	r.erase("list")  # one row: no second shot
	return r


func _locker(section: String) -> Dictionary:
	var lk: LockerCabinet = w.get_node_or_null("LockerCabinet") as LockerCabinet
	if lk == null:
		return {"skip": "no LockerCabinet in this world"}
	if not YardBuilds.built("locker"):
		YardBuilds.mark_built("locker")
	lk.open()
	await _frames(3)
	var ov: Variant = lk.get("_overlay")
	if ov == null or not is_instance_valid(ov):
		return {"skip": "Locker overlay did not open"}
	var cl: CanvasLayer = ov as CanvasLayer
	for nd: Node in cl.find_children("*", "", true, false):
		if nd is LockerPanel:
			(nd as LockerPanel).set_editing(section)
			break
	return {"close": func() -> void:
		if is_instance_valid(cl) and cl.has_meta("shut"):
			(cl.get_meta("shut") as Callable).call()
		await _wait(0.5)}


func _glim() -> Dictionary:
	var gp: GlimPanel = w.get_node_or_null("GlimPanel") as GlimPanel
	if gp == null:
		return {"skip": "no GlimPanel in this world"}
	gp.open_panel()
	if not gp.is_open:
		return {"skip": "Glim panel did not open"}
	return {"close": func() -> void:
		gp.close_panel()
		_modal_closed()}


func _rockets() -> Dictionary:
	var sites: Node = so.get("sites")
	var pk: RocketPicker = sites.get("picker") as RocketPicker if sites else null
	if pk == null:
		return {"skip": "no rocket picker (so.sites.picker)"}
	if sites.has_method("open_rocket"):
		sites.call("open_rocket")
	if not pk.is_open:
		pk.open()
	if not pk.is_open:
		return {"skip": "rocket picker did not open"}
	return {"close": func() -> void:
		pk.close()
		if Subtitles.current:
			Subtitles.current.hush(3600.0)
		_modal_closed()}


func _telescope() -> Dictionary:
	var sc: Node = w.get_node_or_null("Telescope")
	if sc == null:
		return {"skip": "no Telescope in this world"}
	# The view itself, not Telescope.open_view: that opens it on a 0.7 game-second timer, which on
	# software GL fires after the shot is closed and leaves the view over every later screen.
	var tv: TelescopeView = sc.get("view") as TelescopeView
	if tv != null and not tv.is_open:
		tv.open_view()
	if tv == null or not tv.is_open:
		return {"skip": "telescope view did not open"}
	return {"extra_wait": 1.5, "close": func() -> void:
		tv.close_view()
		await _wait(0.8)
		_modal_closed()}


func _tunes() -> Dictionary:
	var pk: TunesPicker = w.get_node_or_null("TunesPicker") as TunesPicker
	if pk == null:
		return {"skip": "no TunesPicker in this world"}
	pk.open()
	if not pk.is_open:
		return {"skip": "CD picker did not open (Tunes.radio_open() is %s)" % str(Tunes.radio_open())}
	return {"close": func() -> void:
		pk.close()
		_modal_closed()}


## The pick-up question for a scratched CD.
func _scratched() -> Dictionary:
	var sc: ScratchedCdUI = w.get_node_or_null("ScratchedCdUI") as ScratchedCdUI
	if sc == null:
		return {"skip": "no ScratchedCdUI in this world"}
	var songs: Array = Tunes.songs()
	if songs.is_empty():
		return {"skip": "no songs in data/songs.json"}
	sc.ask(str((songs[songs.size() - 1] as Dictionary).get("id", "")))
	return {"close": func() -> void:
		var ask: Control = sc.get("_ask") as Control
		if ask:
			ask.visible = false
		sc.set("_ask_id", "")
		EventBus.ui_modal_changed.emit(false)
		_modal_closed()}


func _extras(tab: String) -> Dictionary:
	var ep: ExtrasPanel = w.get_node_or_null("ExtrasPanel") as ExtrasPanel
	if ep == null:
		return {"skip": "no ExtrasPanel in this world"}
	if not ExtrasPanel.tab_open(tab):
		return {"skip": "Keepsakes tab %s not open (needs its thing to exist)" % tab}
	ep.open_panel(tab)
	if not ep.is_open:
		return {"skip": "Keepsakes panel did not open"}
	return {"close": func() -> void:
		ep.close_panel()
		_modal_closed()}


func _document() -> Dictionary:
	var dv: Node = w.get("doc_view") as Node
	if dv == null:
		return {"skip": "no doc_view"}
	var d: Dictionary = Economy.read_json("res://data/shards.json")
	var docs: Array = d.get("shards", [])
	if docs.is_empty():
		return {"skip": "no shards in data/shards.json"}
	dv.call("show_doc", docs[0])
	if not bool(dv.get("is_open")):
		return {"skip": "document view did not open"}
	return {"close": func() -> void:
		dv.call("close_doc")
		_modal_closed()}


func _codex() -> Dictionary:
	var cx: CodexScreen = w.get("codex") as CodexScreen
	if cx == null:
		return {"skip": "no codex"}
	cx.open_screen("codex")
	return {"close": func() -> void:
		cx.close_screen()
		_modal_closed()}


func _system() -> Dictionary:
	var layers: Node = so.get("layers")
	var sm: SystemMap = layers.get("system_map") as SystemMap if layers else null
	if sm == null:
		return {"skip": "no system map"}
	sm.open_map(true)
	return {"extra_wait": 1.0, "close": func() -> void:
		sm.close_map()
		_modal_closed()}


func _survey() -> Dictionary:
	var layers: Node = so.get("layers")
	var gv: GlobeView = layers.get("survey") as GlobeView if layers else null
	if gv == null:
		return {"skip": "no survey map"}
	gv.open_view()
	return {"extra_wait": 1.0, "close": func() -> void:
		gv.close_view()
		await _wait(0.5)
		_modal_closed()}


func _ark() -> Dictionary:
	var br: ArkBridge = w.get_node_or_null("ArkBridge") as ArkBridge
	if br == null:
		return {"skip": "no ArkBridge in this world"}
	br.open_bridge()
	return {"close": func() -> void:
		br.close_bridge()
		_modal_closed()}


## [machines2] The workbench's older tab bodies that no machine opens in play any more (BuildPanel,
## UpgradesPanel with its Base level card and Glim rows, the full HubPanel), on a MachineKit plate
## at the workbench's size, so their look can still be checked (EXTRA: only when named).
func _panel(n: String) -> Dictionary:
	var hub: Hub = w.get("hub") as Hub
	var layer := CanvasLayer.new()
	layer.layer = 40
	w.add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	layer.add_child(root)
	root.add_child(MachineKit.backdrop())
	var pc: PanelContainer = MachineKit.panel(18)
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)  # the workbench's margins, at any UI scale
	pc.offset_left = 80
	pc.offset_right = -80
	pc.offset_top = 40
	pc.offset_bottom = -40
	root.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pc.add_child(sc)
	var body: Control
	match n:
		"panel_build":
			var bp := BuildPanel.new()
			bp.world = w
			body = bp
		"panel_upgrades":
			var up := UpgradesPanel.new()
			up.world = w
			up.hub = hub
			body = up
		_:
			if hub == null:
				layer.queue_free()
				return {"skip": "no hub in this world"}
			var hp := HubPanel.new()
			hp.hub = hub
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 12)
			v.add_child(MachineKit.header("Base", "Raise the base a level; build what stands beside it.", "workbench"))
			v.add_child(hp)
			body = v
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(body)
	await _frames(4)
	return {"close": func() -> void:
		layer.queue_free()
		await _frames(2)}


## [machines2] The outpost step card (planet/sites/hub_purpose.gd, top centre while Lumi is at a
## base that still has a step): a copy of it on its own layer (the real one follows the step every
## frame), with sample text.
func _hub_card() -> Dictionary:
	var hp: Node = null
	for c: Node in w.find_children("*", "", true, false):
		if c.get("_card") is PanelContainer and c.has_method("show_title"):
			hp = c
			break
	if hp == null:
		return {"skip": "no hub card (HubPurpose) in this world"}
	var src: PanelContainer = hp.get("_card")
	var layer := CanvasLayer.new()
	layer.layer = 40
	w.add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	layer.add_child(root)
	var card: PanelContainer = src.duplicate() as PanelContainer
	root.add_child(card)
	var labels: Array[Node] = card.find_children("*", "Label", true, false)
	if labels.size() >= 2:
		(labels[0] as Label).text = "GARDEN ROW"
		(labels[1] as Label).text = tr("Restored. Next: take the rocket to %s.") % "Brightwater"
	card.visible = true
	await _frames(3)
	return {"close": func() -> void:
		layer.queue_free()
		await _frames(1)}
