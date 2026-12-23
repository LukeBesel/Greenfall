extends SceneTree
## Bug hunt probe (boost and calling the hover-sled), in the real game:
##   D=/tmp/gf-boost-$RANDOM
##   XDG_DATA_HOME=$D godot --headless --path . -s tools/bughunt/boost_probe.gd -- --fresh --orbit --no-intro --save-dir=bh --bh=write
##   XDG_DATA_HOME=$D godot --headless --path . -s tools/bughunt/boost_probe.gd -- --orbit --no-intro --save-dir=bh --bh=read
## write: a call saved in mid-flight, a call from an islet, the Sled Post built, the double tap with
## real key events; saves. read: where the sled and the post are after Continue.
var t := 0.0
var done := false
var mode := "read"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bh="):
			mode = a.get_slice("=", 1)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))

func _process(delta: float) -> bool:
	if done:
		return false
	var l = root.get_node_or_null("Loader")
	var cs = current_scene
	if cs == null or cs.get("orbit") == null or (l != null and l.get("active")):
		t = 0.0
		return false
	t += delta
	if t < 3.0:
		return false
	done = true
	_go(cs)
	return false

func _secs(s: float) -> void:
	await create_timer(s, false, true).timeout

func _key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _alt(so, p: Vector3) -> float:
	return p.length() - so.globe.terrain.ground(p.normalized()).length()

func _go(cs) -> void:
	var so = cs.get("orbit")
	var sites = so.sites
	var sled = sites.sled
	var patch = cs.get("patch")
	var g = so.globe
	var GS = root.get_node("GameState")
	var SM = root.get_node("SaveManager")
	var caller = sites.get_node_or_null("SledCall")
	var post = null
	for n in root.find_children("SledPost", "", true, false):
		post = n
	for k in 120:
		if patch.input.get("enabled") == true:
			break
		await _secs(0.5)
	print("[bh] input enabled=", patch.input.get("enabled"))
	if mode == "read":
		print("[bh] read: post visible=%s built=%s sled alt=%.2f lumi-sled=%.1f prompt='%s' boost_cell=%s secs=%.1f charge=%.2f" % [
			post.visible, post.is_built(), _alt(so, sled.global_position), sled.global_position.distance_to(patch.global_position), sled.prompt(),
			str(GS.upgrades.get("boost_cell")), patch.stat("boost_seconds"), patch.boost_charge.charge])
		quit(0)
		return
	# --- the double tap with real key events -------------------------------------------------
	if mode == "keys":
		_key(KEY_W, true); await _secs(0.08)
		_key(KEY_W, false); await _secs(0.08)
		_key(KEY_W, true); await _secs(1.5)
		print("[bh] keys: double tap held: boost_held=%s speed=%.1f charge=%.2f" % [patch.input.boost_held(), patch.sphere_motor.hv.length(), patch.boost_charge.charge])
		await _secs(6.0)
		print("[bh] keys: after 7.5 s held: speed=%.1f charge=%.2f dry=%s" % [patch.sphere_motor.hv.length(), patch.boost_charge.charge, patch.boost_charge.dry])
		_key(KEY_W, false); await _secs(0.3)
		# echo events (OS key repeat) while held once: must not count as taps
		_key(KEY_W, true)
		for i in 20:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = true; e.echo = true
			Input.parse_input_event(e)
			await _secs(0.03)
		print("[bh] keys: one press with 20 repeats: boost_held=%s" % patch.input.boost_held())
		_key(KEY_W, false); await _secs(8.0)
		if mode == "keys":
			quit(0)
			return
	GS.upgrades["hover_sled"] = 1
	await _secs(1.2)
	# --- a call saved in mid-flight ----------------------------------------------------------
	var d: Vector3 = g.terrain.local_to_dir(g.start_cell(), 150.0, -120.0)
	patch.place_on_sphere(g.terrain.ground(d), patch.forward())
	await _secs(2.0)
	print("[bh] call: reason='%s' ok=%s" % [caller.reason(), caller.call_to_lumi()])
	await _secs(0.25)
	var st: Dictionary = sites.save_state().duplicate(true)
	print("[bh] call: saved in flight: sled_at h=%.2f flying=%s" % [float(st["sled_at"][3]), caller.flying])
	await _secs(3.0)
	print("[bh] call: landed alt=%.2f lumi-sled=%.1f" % [_alt(so, sled.global_position), sled.global_position.distance_to(patch.global_position)])
	sites.load_state(st)
	print("[bh] call: after loading the in-flight save: sled alt=%.2f lumi-sled=%.1f" % [_alt(so, sled.global_position), sled.global_position.distance_to(patch.global_position)])
	await _secs(1.5)
	print("[bh] call: 1.5 s later: sled alt=%.2f lumi-sled=%.1f prompt='%s' reason='%s'" % [_alt(so, sled.global_position), sled.global_position.distance_to(patch.global_position), sled.prompt(), caller.reason()])
	# --- a call from an islet close to the mainland --------------------------------------------
	var field = g.field
	var grid = field.grid
	var R: float = g.terrain.R
	var here: Vector3 = patch.global_position.normalized()
	var seen_all: Dictionary = {}
	var best: Array = []
	var best_gap: float = INF
	for c in grid.cells_within(here, 2500.0):
		if seen_all.has(c) or field.is_water(c):
			continue
		var comp: Array = [c]
		var seen: Dictionary = {c: true}
		var qi: int = 0
		while qi < comp.size() and comp.size() <= 40:
			for nb in grid.neighbors(comp[qi]):
				if seen.has(nb) or field.is_water(nb):
					continue
				seen[nb] = true
				comp.append(nb)
			qi += 1
		for k in comp:
			seen_all[k] = true
		if comp.size() > 40 or sites.stranded_land(g.terrain.ground(grid.center(c))) <= 0:
			continue
		for k in comp:
			for m in grid.cells_within(grid.center(k), 60.0):
				if field.is_water(m) or seen.has(m):
					continue
				var gap: float = grid.center(k).angle_to(grid.center(m)) * R
				if gap < best_gap:
					best_gap = gap
					best = [k, m, comp.size()]
	if best.is_empty():
		print("[bh] islet: none within 60 m of other land")
	else:
		var land: Vector3 = grid.center(int(best[0]))
		patch.place_on_sphere(g.terrain.ground(land), patch.forward())
		await _secs(7.0)
		var TR = load("res://planet/sites/target_reach.gd")
		var reach = TR.for_world(cs, true, patch)
		var want: Vector3 = patch.global_position + patch.global_basis.x * 2.6
		var spot: Vector3 = reach.open_spot(want)
		print("[bh] islet: %d cells, %.0f m from other land (stranded there=%d), Lumi stranded=%d; open_spot is %.1f m from him, escapes(want)=%s why='%s'" % [int(best[2]), best_gap, sites.stranded_land(g.terrain.ground(grid.center(int(best[1])))), sites.stranded_land(patch.global_position), spot.distance_to(patch.global_position), reach.escapes(want.normalized()), reach.why(want.normalized())])
		await _secs(6.0)
		var ok: bool = caller.call_to_lumi()
		await _secs(3.2)
		print("[bh] islet: called=%s: sled lands %.1f m from Lumi, over water=%s, on his islet=%s, ride prompt='%s'" % [ok, sled.global_position.distance_to(patch.global_position), patch._water_at(sled.global_position), sites.stranded_land(sled.global_position) > 0, sled.prompt()])
	# --- the Sled Post -----------------------------------------------------------------------
	var YB = load("res://systems/camp/yard_builds.gd")
	YB.mark_built("sled_post")
	GS.upgrades["boost_cell"] = 3
	patch.place_on_sphere(g.terrain.ground(d), patch.forward())
	await _secs(7.0)
	print("[bh] last: call ok=%s (%s)" % [caller.call_to_lumi(), caller.reason()])
	await _secs(0.25)
	print("[bh] saved in mid-call=", SM.save_game(), " sled alt=%.2f" % _alt(so, sled.global_position))
	SM.finish_write()
	quit(0)
