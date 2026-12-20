extends SceneTree
## O171 (docs/opus/O171.md): a built Bot Fabricator on Tidewell, in the real game, before Mk VI.
## Boots the shipped boot scene on Tidewell (fresh: arrival kit), waits for the globe and the
## start tidy, then (unless --o171-control) pays the real Hub build BotFabricator.build(w) out of
## the kit plus a top-up equal to the build price, and records shared Parts, local money, the
## fleet and the line's status once per game minute. Lumi stands still; the kit crew earns.
##
## godot --headless --path . -s res://tools/opus/o171/probe.gd -- --fresh --orbit --no-intro \
##     --orbit-planet=tidewell --save-dir=o171t --time-scale=8 [--o171-min=20] [--o171-control]
## Lines: [o171] ...; final "[o171] RESULT ...".

var _so: Node = null
var _t0: int = 0
var _phase: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/boot.tscn")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _t0 > 1500 * 1000:
		print("[o171] TIMEOUT phase=%d" % _phase)
		quit(2)
		return true
	if _phase == 0:
		_so = _find_slice(root)
		if _so != null and _ready_world(_so):
			_phase = 1
			_run.call_deferred()
	return false


func _ready_world(so: Node) -> bool:
	var g: Variant = so.get("globe")
	if g == null or not is_instance_valid(g) or g.get("site_manager") == null or g.get("field") == null:
		return false
	if so.get("sites") == null:
		return false
	var tidy: Node = so.get_node_or_null("StartJunkTidy")
	if tidy and tidy.has_method("done") and not bool(tidy.call("done")):
		return false
	return true


func _find_slice(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc and sc.get_global_name() == &"SliceOrbit":
		return n
	for c: Node in n.get_children():
		var r: Node = _find_slice(c)
		if r:
			return r
	return null


func _gs() -> Node:
	return root.get_node("/root/GameState")


func _cur(id: String) -> float:
	return float(_gs().call("get_currency", id).call("to_float"))


func _run() -> void:
	for k: int in 60:
		await physics_frame
	var BF: Script = load("res://robots/fabricator/bot_fabricator.gd")
	var BigNum: Script = load("res://core/big_num.gd") if ResourceLoader.exists("res://core/big_num.gd") else null
	var w: Node = _so.get("w")
	var control := "--o171-control" in OS.get_cmdline_user_args()
	var minutes := 20.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o171-min="):
			minutes = float(a.split("=")[1])
	var pid: String = str(BF.call("planet_of", w))
	print("[o171] world up in %d ms planet=%s kit money=%.0f parts=%.0f control=%s unlocked=%s" % [
		Time.get_ticks_msec() - _t0, pid, _cur("cubes"), _cur("parts"), control, BF.call("unlocked", w)])
	var gs := _gs()
	# A direct --orbit-planet boot skips the rocket arrival. Apply the real arrival package
	# (Homeward.apply_arrival: kit money, Parts, research tier, robot tiers) and roll the kit
	# robots out of the start depot the way late_director._arrive_new_world does.
	var HW: Script = load("res://systems/homeward.gd")
	var k := int(HW.call("planet_index", pid))
	var kit: Dictionary = HW.call("apply_arrival", k)
	var fl: Object = w.get("fleet")
	var bots: Array = ((gs.get("flags") as Dictionary).get("late_start_robots", []) as Array).duplicate()
	(gs.get("flags") as Dictionary).erase("late_start_robots")
	var made := 0
	for i: int in bots.size():
		if fl and fl.has_method("spawn_kit") and not (fl.call("spawn_kit", str(bots[i]), "Kit-%d" % i) as Dictionary).is_empty():
			made += 1
	print("[o171] arrival k=%d kit=%s robots spawned %d, money=%.0f parts=%.0f" % [k, kit.keys(), made, _cur("cubes"), _cur("parts")])
	var cost: Dictionary = BF.call("cost", pid)
	# Top up exactly the build price so the post-build wallet equals the arrival kit.
	for id: String in cost:
		gs.call("add_currency", id, BigNum.call("from_float", float(cost[id])))
	print("[o171] after top-up money=%.0f parts=%.0f (build %s)" % [_cur("cubes"), _cur("parts"), cost])
	if not control:
		var ok := bool(BF.call("build", w))
		var fab: Node = BF.call("of", w)
		print("[o171] build=%s fab=%s paused=%s cap=%s status='%s'" % [ok, fab != null, fab.call("paused") if fab else "-", fab.get("cap") if fab else "-", fab.get("status") if fab else "-"])
	else:
		var spend_ok := bool(gs.call("settle_order", cost))
		print("[o171] control: paid the same price to nothing: %s" % spend_ok)
	# Optional: the drive already at Mk V and the drive's money already in the wallet (the
	# boundary of the O171.md diff): --o171-drive=5 --o171-salt=1250000.
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o171-drive="):
			(HW.call("state") as Dictionary)["drive"] = int(a.split("=")[1])
		if a.begins_with("--o171-salt="):
			gs.call("add_currency", "cubes", BigNum.call("from_float", float(a.split("=")[1]) - _cur("cubes")))
	print("[o171] next drive %s, money=%.0f parts=%.0f" % [(HW.call("next_drive") as Dictionary).get("name", "-"), _cur("cubes"), _cur("parts")])
	var crew: Object = (_so.get("crews") as Object).get("crew") if _so.get("crews") else null
	# Parts attribution: every rise of the shared Parts balance is booked to the first script
	# frame outside the wallet (get_stack needs a debug build; the editor binary is one).
	var bus: Object = root.get_node("/root/EventBus")
	_last_parts = _cur("parts")
	bus.connect("currency_changed", func(id: String, _v: Variant) -> void:
		if id != "parts":
			return
		var now := _cur("parts")
		var d := now - _last_parts
		_last_parts = now
		if d <= 0.0:
			return
		var src := "?"
		for fr: Dictionary in get_stack():
			var f := str(fr.get("source", ""))
			if f.contains("GameState") or f.contains("o171") or f.contains("currencies") or f.contains("big_num"):
				continue
			src = "%s:%s" % [f.get_file(), str(fr.get("function", ""))]
			break
		_sources[src] = float(_sources.get(src, 0.0)) + d)
	var tp0 := float((gs.get("stats") as Dictionary).get("time_played", 0.0))
	var game_s := 0.0
	var next_min := 0.0
	var min_parts := _cur("parts")
	var p_start := _cur("parts")
	while game_s < minutes * 60.0:
		await process_frame
		game_s = float((gs.get("stats") as Dictionary).get("time_played", 0.0)) - tp0
		min_parts = minf(min_parts, _cur("parts"))
		if game_s >= next_min * 60.0:
			var fab2: Node = BF.call("of", w)
			print("[o171] t=%.1f min money=%.0f parts=%.0f fleet=%d status='%s'" % [game_s / 60.0, _cur("cubes"), _cur("parts"),
				crew.call("robots").size() if crew else -1, fab2.get("status") if fab2 else "none"])
			next_min += 1.0
	var fab3: Node = BF.call("of", w)
	print("[o171] PARTS-IN %s" % JSON.stringify(_sources))
	print("[o171] RESULT control=%s minutes=%.1f parts %.0f -> %.0f (min %.0f) money %.0f fleet %d status '%s'" % [control, game_s / 60.0, p_start, _cur("parts"), min_parts, _cur("cubes"),
		crew.call("robots").size() if crew else -1, fab3.get("status") if fab3 else "none"])
	quit(0)


var _prev_ms := 0
var _last_parts := 0.0
var _sources: Dictionary = {}


func _last_delta() -> float:
	var now := Time.get_ticks_usec()
	if _prev_ms == 0:
		_prev_ms = now
		return 0.0
	var d := float(now - _prev_ms) / 1.0e6 * Engine.time_scale
	_prev_ms = now
	return d
