extends RefCounted
## O037 driver (loaded at runtime by tools/opus/o037/probe.gd). Leaves exactly ONE counted cell
## dirty, far from Lumi and outside Juno's signal, using the crews' own write (OrbitCrews.work_cell
## + SliceOrbit.on_hex_clean, the LifeDev.clean_cells path), then asks every in-game locator where
## the last cell is, through the production functions:
##   L1 HUD/planet %        SiteManager.live_counts() + HUD.fmt_small_pct
##   L2 map progress rows   OrbitLayers.map_areas()/map_survey() via GlobeView.survey_progress()
##   L3 survey hologram     SphereShell share of the big hex holding the cell (SphereMapMesh)
##   L4 command view        SphereCommand.refresh_signal()/in_signal() (F056 network + F051 mask)
##   L5 guide beam / card   Objectives.waypoint_target() (hex_beam / trash_beam), target_hex
##   L6 crews               SphereCrew.claim_dirty() from the region's hub (who would take it)

var so: Node
var g: Node
var sm: Node
var cells: Object
var grid: Object
var field: Object
var w: Node
var patch: Node3D
var ob: Node
var cmd: Node
var fails: int = 0


func _init(p_so: Node) -> void:
	so = p_so
	g = so.get("globe")
	sm = g.get("site_manager")
	cells = g.get("cells")
	grid = g.get("grid")
	field = g.get("field")
	w = so.get("w")
	patch = w.get("patch")
	ob = w.get("objectives")
	cmd = w.get_node_or_null("SphereCommand")


func _site_cell(i: int) -> int:
	return int(sm.sites[i]["cell"])


func _dist(a: int, b: int) -> float:
	return grid.great_circle_m(grid.centers[a], grid.centers[b])


func _plan_kind(i: int) -> String:
	var pid: String = sm.planet_id
	if not HubPlan.has_plan(pid):
		return "noplan"
	if HubPlan.entry(pid, i).is_empty():
		return "unplanned"
	if HubPlan.is_home(pid, i):
		return "home"
	return "main" if HubPlan.is_main(pid, i) else "side"


func census() -> Array:
	var all_regions: bool = sm.all_regions_count()
	var counted: Array = []
	var per: Dictionary = {}
	for c: int in cells.n:
		if sm.counts_for_pct(c, all_regions):
			counted.append(c)
			var o := int(sm.region_at(c))
			per[o] = int(per.get(o, 0)) + 1
	print("[o037] census planet=%s all_regions=%s sites=%d counted=%d live=%s" % [sm.planet_id, str(all_regions), sm.sites.size(), counted.size(), str(sm.live_counts())])
	for i: int in sm.sites.size():
		print("[o037]   site %d kind=%s built=%d level=%d cell=%d d_home=%.0fm counted_owned=%d name=%s" % [i, _plan_kind(i), sm.built[i], sm.levels[i],
			_site_cell(i), _dist(_site_cell(0), _site_cell(i)), int(per.get(i, 0)), HubPlan.hub_name(sm.planet_id, i) if HubPlan.has_plan(sm.planet_id) else ""])
	return counted


func pick(counted: Array, klass: String) -> int:
	var best := -1
	var bd := -1.0
	var home := _site_cell(0)
	for c: int in counted:
		if cells.state[c] == 5 or field.hex_water[c] != 0 or field.hex_hub[c] != 0:
			continue
		var o := int(sm.region_at(c))
		var k := _plan_kind(o)
		var ok := false
		match klass:
			"home": ok = o == 0
			"main_far": ok = k == "main"
			"side": ok = k == "side" or k == "unplanned"
		if not ok:
			continue
		# prefer the region's edge: far from both the home pad and the region's own hub
		var d := _dist(home, c) + _dist(_site_cell(o), c)
		if d > bd:
			bd = d
			best = c
	return best


func clean_all_but(counted: Array, keep: int, tree: SceneTree) -> int:
	var crews: Node = so.get("crews")
	var t0 := Time.get_ticks_msec()
	var n := 0
	for c: int in counted:
		if c == keep or not cells.is_dirty(c):
			continue
		crews.work_cell(c, 0.0)
		so.call("on_hex_clean", c, true)
		n += 1
		if n % 2000 == 0:
			await tree.process_frame
	if not cells.is_dirty(keep):  # the start tidy may have cleared it: give it back its junk
		cells.set_junk(keep, 1.0)
		cells.set_state(keep, 0)
	cells.flush()
	print("[o037] cleaned %d cells in %d ms; keep cell %d dirty=%s junk=%.2f" % [n, Time.get_ticks_msec() - t0, keep, str(cells.is_dirty(keep)), cells.junk[keep]])
	return n


func place_lumi(dir: Vector3) -> void:
	dir = dir.normalized()
	patch.global_position = g.get("terrain").ground(dir) + dir * 0.3


## A point `m` metres from cell `to` along the great circle towards cell `from`.
func toward(to: int, from: int, m: float) -> Vector3:
	var a: Vector3 = grid.centers[to].normalized()
	var b: Vector3 = grid.centers[from].normalized()
	var ang := a.angle_to(b)
	if ang < 1e-9:
		return a
	var t := clampf(m / (ang * grid.radius_m), 0.0, 1.0)
	return a.slerp(b, t)


func signal_at(keep: int) -> bool:
	if cmd == null:
		return false
	cmd.set("_relay_wait", 0.0)
	cmd.set("_last_signal", [])
	cmd.call("refresh_signal", 1.0)
	return bool(cmd.call("in_signal", keep))


func guide_at(keep: int) -> Dictionary:
	ob.set("_far_t", -100000)
	ob.set("_far_h", -1)
	ob.set("_trash_t", -100000)
	ob.set("_trash_h", -1)
	var def: Dictionary = ob.call("current")
	var st: Dictionary = ob.call("step_target", def)
	var wp: Variant = ob.call("waypoint_target")
	var out := {"survey_cell": int(def.get("_survey_cell", -2)), "survey_stop": str(def.get("_survey_stop", "")), "goal": str(def.get("id", "")), "to": str(st.get("to", "")), "wp": "null", "wp_cell": -1, "wp_d": -1.0, "hits": false}
	if wp is Vector3:
		var wc := int(grid.cell_at((wp as Vector3).normalized()))
		out["wp_cell"] = wc
		out["wp_d"] = grid.great_circle_m((wp as Vector3).normalized(), grid.centers[keep])
		out["hits"] = wc == keep or float(out["wp_d"]) < 12.0
		out["wp"] = "cell %d" % wc
	return out


static func _arg_s(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.split("=")[1]
	return d


func run(tree: SceneTree, klass: String) -> int:
	var st := sm.get_node_or_null("SiteStreamer")
	sm.set_process(false)  # the distance streamer can free far towns mid-run
	if st:
		st.set_process(false)
	var tut: Node = w.get("tutorial")
	if tut and _arg_s("o037-tutorial", "done") == "done":
		tut.set("step", (tut.get("STEPS") as Array).size())
	var lvl := int(_arg_s("o037-endgame", "0"))
	if lvl > 0:  # endgame fixture: every base restored and woken at this level
		for i: int in range(1, sm.sites.size()):
			sm.call("set_built", i, true)
			sm.levels[i] = lvl
			HubPlan.wake(sm.planet_id, i)
			HubPlan.state(i)["seen"] = true
		GameState.orbit["rocket_owned"] = true
		GameState.orbit["rocket_site"] = 0
		print("[o037] endgame fixture: %d bases built+woken at level %d" % [sm.sites.size() - 1, lvl])
	var counted := census()
	var keep := -1
	if klass == "nosignal":
		place_lumi(grid.centers[_site_cell(0)])
		for k: int in 3:
			await tree.process_frame
		var t_save := int(GameState.flags.get("signal_tower", 0))
		GameState.flags["signal_tower"] = 0
		signal_at(-1)
		var bd := -1.0
		for c: int in counted:
			if cells.state[c] == 5 or field.hex_water[c] != 0 or field.hex_hub[c] != 0 or bool(cmd.call("in_signal", c)):
				continue
			var d := _dist(_site_cell(int(sm.region_at(c))), c)
			if d > bd:
				bd = d
				keep = c
		GameState.flags["signal_tower"] = t_save
	else:
		keep = pick(counted, klass)
	if keep < 0:
		print("[o037] no candidate for class %s" % klass)
		return 1
	var o := int(sm.region_at(keep))
	place_lumi(grid.centers[_site_cell(0)])
	for k: int in 3:
		await tree.process_frame
	var tier0 := int(GameState.flags.get("signal_tower", 0))
	for t: int in [0, 2, 4]:
		GameState.flags["signal_tower"] = t
		signal_at(keep)
		var outside := 0
		for c: int in counted:
			if not bool(cmd.call("in_signal", c)):
				outside += 1
		print("[o037] coverage lumi@home tier%d: counted cells outside signal %d of %d" % [t, outside, counted.size()])
	GameState.flags["signal_tower"] = tier0
	print("[o037] keep cell %d class=%s region=%d (%s) d_home=%.0fm d_region_hub=%.0fm ring_from_hub~%.1f" % [keep, klass, o, _plan_kind(o),
		_dist(_site_cell(0), keep), _dist(_site_cell(o), keep), _dist(_site_cell(o), keep) / 17.35])
	await clean_all_but(counted, keep, tree)
	for k: int in 20:
		await tree.process_frame
	var goal_id := _arg_s("o037-goal", "")
	if goal_id != "":
		var chain: Array = ob.get("chain")
		var gi := -1
		for i: int in chain.size():
			if str((chain[i] as Dictionary).get("id", "")) == goal_id:
				gi = i
		print("[o037] goal %s at chain index %d of %d (was step %d revealed=%s)" % [goal_id, gi, chain.size(), int(ob.get("step")), str(ob.get("revealed"))])
		if gi >= 0:
			ob.set("revealed", true)
			ob.set("step", gi)
			ob.call("_refresh")
			for k: int in 10:
				await tree.process_frame
			var cur: Dictionary = ob.call("current")
			print("[o037] card now id=%s text=%s value=%.6f target=%.3f" % [str(cur.get("id")), str(cur.get("text")), Goals.planet_pct(w), float(ob.call("target_of", cur))])
	var lc: Vector2i = sm.live_counts()
	# L1
	var pct_txt: String = HUD.fmt_small_pct(100.0 * float(lc.x) / maxf(1.0, float(lc.y)))
	print("[o037] L1 HUD planet counts=%s shown=%s%% (exactly one left: %s)" % [str(lc), pct_txt, str(lc.y - lc.x == 1)])
	if lc.y - lc.x != 1:
		fails += 1
		print("[o037] FAIL expected exactly one dirty counted cell")
	# L2: the map card's rows (the real GlobeView feeding functions)
	var layers: Node = so.get("layers")
	var survey: Node = layers.get("survey")
	var pr: Dictionary = survey.call("survey_progress")
	var row_hit := ""
	var undone := 0
	for a: Dictionary in pr["rows"] + (layers.call("map_survey") as Dictionary).get("side_areas", []):
		var done := bool(GlobeView._area_done(a))
		var shown := "?" if str(a.get("kind")) == "locked" else HUD.fmt_area_pct(float(a.get("ok", 0)) / maxf(1.0, float(a.get("n", 0))))
		print("[o037] L2 row name=%s kind=%s ok/n=%d/%d shows=%s%% tick=%s" % [str(a.get("name")), str(a.get("kind")), int(a.get("ok", 0)), int(a.get("n", 0)), shown, str(done)])
		if not done:
			undone += 1
	# which rows (by site) include the keep cell
	for i: int in sm.sites.size():
		if keep in sm.regions[i]:
			row_hit += "%d(%s,%s) " % [i, _plan_kind(i), "row" if _plan_kind(i) in ["home", "main"] else "side-row-only-if-all-main-awake"]
	print("[o037] L2 summary pct=%d frac=%.6f done=%d/%d undone_rows=%d keep_in_regions=%s" % [int(pr["pct"]), float(pr["frac"]), int(pr["done"]), int(pr["total"]), undone, row_hit])
	# L3: the survey hologram's big hex
	var shell: Object = g.get("streamer").get("shell")
	shell.call("update", 1000.0)
	var img: Image = SphereMapMesh.snapshot(shell)
	var bc := int(shell.call("owner_of", keep))
	var s: Color = SphereMapMesh.shares(img, bc)
	var col: Color = SphereMapMesh.survey_color(s)
	var clean_col: Color = SphereMapMesh.survey_color(Color(0, s.r + s.g, s.b, s.a))
	var dcol := Vector3(col.r - clean_col.r, col.g - clean_col.g, col.b - clean_col.b).length()
	print("[o037] L3 hologram big hex %d shares junk=%.4f clean=%.4f green=%.4f water=%.4f colour delta vs all-clean=%.4f (8-bit steps %.1f)" % [bc, s.r, s.g, s.b, s.a, dcol, dcol * 255.0])
	# L4 / L5 at several Lumi spots
	var spots: Array = [["home_pad", grid.centers[_site_cell(0)]], ["region_hub", grid.centers[_site_cell(o)]]]
	for m: float in [400.0, 300.0, 242.0, 200.0, 120.0, 60.0, 20.0, 0.0]:
		spots.append(["%dm_from_cell" % int(m), toward(keep, _site_cell(o), m)])
	var located_any := false
	var guide_miss := 0
	var goal_full := goal_id != "" and float((ob.call("current") as Dictionary).get("target", 0.0)) >= 1.0
	var purpose: Object = (so.get("sites") as Object).get("purpose")
	for sp: Array in spots:
		var at_site := 0 if sp[0] == "home_pad" else o
		if lvl > 0:  # fixture: the rocket landed at that base (OrbitSites rocket_site + HubPurpose.site)
			GameState.orbit["rocket_site"] = at_site
			purpose.set("site", at_site)
		place_lumi(sp[1])
		for k: int in 3:
			await tree.process_frame
		var sig: Array[String] = []
		for t: int in [0, 1, 2, 3, 4]:
			GameState.flags["signal_tower"] = t
			sig.append("t%d=%s" % [t, "Y" if signal_at(keep) else "n"])
		GameState.flags["signal_tower"] = tier0
		signal_at(keep)
		if lvl > 0:  # the slice can reset HubPurpose.site while frames run: re-assert the fixture's landing
			purpose.set("site", at_site)
		var hs_before := int(purpose.call("hud_site"))
		var gd := guide_at(keep)
		var d_m: float = grid.great_circle_m((sp[1] as Vector3).normalized(), grid.centers[keep])
		print("[o037] L4/L5 lumi@%s d=%.0fm signal[%s] goal=%s survey_cell=%d stop=%s to=%s waypoint=%s wp_d=%.0fm beam_on_cell=%s target_hex=%d hud_site=%d->%d" % [sp[0], d_m, ",".join(sig),
			gd["goal"], int(gd["survey_cell"]), str(gd["survey_stop"]), gd["to"], gd["wp"], float(gd["wp_d"]), str(gd["hits"]), int(ob.get("target_hex")), hs_before, int(purpose.call("hud_site"))])
		if gd["hits"]:
			located_any = true
		elif goal_full and sp[0] in ["region_hub", "400m_from_cell", "300m_from_cell"] and not (gd["wp"] != "null"):
			guide_miss += 1
		# L5b: the planet-wide survey marker (story/survey_route.gd), as Verdance's home_restore uses it
		if goal_full:
			continue  # the card's own route is under test: keep its state untouched
		var sr: Object = ob.get("_survey_route")
		var probe_def := {"id": "home_restore", "type": "planet_pct", "target": 1.0, "_home_route": true, "text": "o037"}
		var r: Dictionary = sr.call("task", probe_def, w)
		print("[o037] L5b survey_route.task(home_restore,1.0) @%s -> survey_cell=%d stop=%s (hits=%s)" % [sp[0], int(r.get("_survey_cell", -2)), str(r.get("_survey_stop", "")), str(int(r.get("_survey_cell", -2)) == keep)])
	# L6: would a crew of the owning hub claim it?
	var fleet: Node = w.get("fleet")
	var crew: Object = fleet.get("crew") if fleet else null
	if crew:
		var hub_cell := _site_cell(o)
		var c := int(crew.call("claim_dirty", hub_cell, hub_cell, -1, "clean", "o037probe"))
		print("[o037] L6 crew claim_dirty(from=hub %d) -> %d (keep=%d, rings=%d) %s" % [o, c, keep, int(crew.get("rings")), "TAKES IT" if c == keep else "no"])
		if c >= 0:
			crew.call("release", c)
	if guide_miss > 0:
		fails += 1
		print("[o037] FAIL the card asks to finish the planet but shows no marker at %d of 3 spots 300-%.0f m from the last cell (at or near its base)" % [guide_miss, _dist(_site_cell(o), keep)])
	print("[o037] VERDICT keep=%d guide_beam_reaches=%s guide_miss=%d" % [keep, str(located_any), guide_miss])
	return fails
