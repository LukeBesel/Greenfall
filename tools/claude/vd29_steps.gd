extends RefCounted
## VD29 (issue #98). --vd29=save: on a fresh game, the land hex nearest Lumi (not the yard, not
## water, junk on it, 10-28 m away) is cleaned through the game's own slice API
## (SliceOrbit.collect_piece for every piece: FORCED cleanup, the same calls Lumi's scoop ends in),
## (a hex with soil: streets and pads never green; Lumi is put 6 m from it), then the game is saved before the hex greens (level 1 Clean, no plant yet). --vd29=load: the save
## is loaded, Lumi stays where he was saved, and the run watches until the hex reaches level 2
## (its first greenery) or --vd29-watch game seconds pass (Engine.time_scale 8), logging every
## hex_level_changed for it, every toast, the rewards and Lumi's XP; --vd29-save-after saves at the end.
## Every run prints [vd29] STATE lines: the hex, its level, plants on it, cubes, parts, stats, XP.

const TAG: String = "[vd29]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var events: Array[String] = []
var t_game: float = 0.0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	EventBus.hex_level_changed.connect(func(h: int, lv: int) -> void:
		events.append("t %.1f hex_level_changed %d -> %d" % [t_game, h, lv]))
	EventBus.toast.connect(func(msg: String, kind: String = "") -> void:
		events.append("t %.1f toast [%s] %s" % [t_game, kind, msg.replace("\n", " / ").left(90)]))
	EventBus.currency_changed.connect(func(cur: String, v: Variant) -> void:
		if cur == "cubes":
			events.append("t %.1f cubes now %.2f" % [t_game, (v as BigNum).to_float() if v is BigNum else float(v)]))
	tree.process_frame.connect(func() -> void: t_game += tree.root.get_process_delta_time())
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	var mode: String = str(args.get("vd29", "save"))
	if mode == "save":
		await tree.create_timer(4.0).timeout
		await _save_run()
	else:
		_state("loaded, first check (t %.1f)" % t_game)
		await _load_run()
	tree.quit(0)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _hex() -> int:
	return int(GameState.flags.get("vd29_hex", -1))


func _plants(hid: int) -> int:
	var g: Garden = w.get("garden") as Garden
	if g == null or not g.hex_slots.has(hid):
		return 0
	var n: int = 0
	for sl: int in g.hex_slots[hid]:
		if g.slot_species[sl] >= 0:
			n += 1
	return n


func _state(what: String) -> void:
	var hl: HexLevels = w.get("hex_levels") as HexLevels
	var hid: int = _hex()
	var st: Dictionary = GameState.stats
	var lu: Dictionary = LumiLevel.state()
	var f: SphereField = so.globe.field
	print("%s STATE %s: hex %d level %d clean %s plants %d | cubes %.2f parts %.2f | hexes_cleaned %d hex_lvl_1 %d hex_lvl_2 %d hex_level_ups %d plants_sprouted %d | Lumi level %d xp total %d | lumi at %.1f m from the hex" % [TAG, what, hid,
		hl.level_of(hid) if hid >= 0 else -1, str(f.is_clean(hid)) if hid >= 0 else "?", _plants(hid) if hid >= 0 else -1,
		(GameState.currencies.get("cubes", BigNum.from_float(0)) as BigNum).to_float(), (GameState.currencies.get("parts", BigNum.from_float(0)) as BigNum).to_float(),
		int(st.get("hexes_cleaned", 0)), int(st.get("hex_lvl_1", 0)), int(st.get("hex_lvl_2", 0)), int(st.get("hex_level_ups", 0)), int(st.get("plants_sprouted", 0)),
		int(lu.get("level", 0)), int(lu.get("total", 0)), (w.get("patch") as Node3D).global_position.distance_to(f.hex_center(hid)) if hid >= 0 else -1.0])


func _save_run() -> void:
	var p: Node3D = w.get("patch") as Node3D
	var f: SphereField = so.globe.field
	var best: int = -1
	var best_d: float = INF
	var g: Garden = w.get("garden") as Garden
	var tried: int = 0
	for h: int in f.hexes_near(p.global_position, 8):
		if h < 0 or f.is_water(h) or f.is_clean(h) or f.hex_hub[h] != 0 or f.pieces_in(h).is_empty():
			continue
		var d: float = p.global_position.distance_to(f.hex_center(h))
		if d < 10.0:
			continue
		g.ensure_hex(h)
		tried += 1
		if g.soil_count(h) < 4:  # streets and pads: no soil, nothing can green there
			continue
		if d < best_d:
			best_d = d
			best = h
	if best < 0:
		print("%s FAIL no dirty land hex with soil near Lumi (%d tried)" % [TAG, tried])
		return
	print("%s hex %d: %d soil slots, %.1f m from Lumi; Lumi moved to 6 m from its centre (forced)" % [TAG, best, g.soil_count(best), best_d])
	var c: Vector3 = f.hex_center(best)
	var u: Vector3 = c.normalized()
	var side: Vector3 = (p.global_position - c - u * (p.global_position - c).dot(u)).normalized()
	var at: Vector3 = so.globe.terrain.ground((c + side * 6.0).normalized())
	(p as Patch).place_on_sphere(at, -side)
	await tree.create_timer(1.0).timeout
	GameState.flags["vd29_hex"] = best  # the probe's own note (lets the load runs find the hex)
	_state("before cleanup")
	var pids: PackedInt32Array = f.pieces_in(best)
	for pid: int in pids:
		so.collect_piece(pid)
	if not f.is_clean(best):
		f.force_clean(best)
		so.on_hex_clean(best)
		print("%s the hex needed force_clean after its %d pieces" % [TAG, pids.size()])
	await tree.create_timer(3.0).timeout
	_state("cleaned, %d pieces taken" % pids.size())
	var hl: HexLevels = w.get("hex_levels") as HexLevels
	if hl.level_of(best) != 1 or _plants(best) > 0:
		print("%s FAIL the hex is not at 'clean, no greenery' (level %d, plants %d)" % [TAG, hl.level_of(best), _plants(best)])
		return
	if args.has("vd29-control"):  # control: no save, no reload; the same watch in this session
		for e: String in events:
			print("%s   event %s" % [TAG, e])
		events.clear()
		await _load_run()
		return
	var ok: bool = SaveManager.save_game(true, false)
	await tree.create_timer(2.0).timeout
	print("%s saved between cleanup and first greenery: %s (dir %s)" % [TAG, str(ok), ProjectSettings.globalize_path(SaveManager.slot_path())])
	for e: String in events:
		print("%s   event %s" % [TAG, e])


func _load_run() -> void:
	var hid: int = _hex()
	if hid < 0:
		print("%s FAIL the save has no vd29 hex" % TAG)
		return
	var hl: HexLevels = w.get("hex_levels") as HexLevels
	var watch: float = float(args.get("vd29-watch", "600"))
	Engine.time_scale = float(args.get("vd29-scale", "8"))
	var t0: float = t_game
	var lv0: int = hl.level_of(hid)
	var t_green: float = -1.0
	while t_game - t0 < watch:
		await tree.create_timer(0.5).timeout
		if hl.level_of(hid) >= 2 and t_green < 0.0:
			t_green = t_game - t0
			_state("first greenery at +%.1f game s" % t_green)
			if not args.has("vd29-hold"):
				watch = minf(watch, t_game - t0 + 20.0)
	Engine.time_scale = 1.0
	_state("end of watch (+%.1f game s, level at load %d)" % [t_game - t0, lv0])
	var mine: Array[String] = []
	for e: String in events:
		if e.contains("hex_level_changed %d " % hid):
			mine.append(e)
	print("%s level changes of hex %d this run: %d %s" % [TAG, hid, mine.size(), str(mine)])
	for e: String in events:
		print("%s   event %s" % [TAG, e])
	if args.has("vd29-save-after"):
		var ok: bool = SaveManager.save_game(true, false)
		await tree.create_timer(2.0).timeout
		print("%s saved after the watch: %s" % [TAG, str(ok)])
