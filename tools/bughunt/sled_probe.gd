extends SceneTree
## Bug hunt probe: where the hover-sled stands after Continue.
##   D=/tmp/gf-sled-$RANDOM
##   XDG_DATA_HOME=$D godot --headless --path . -s tools/bughunt/sled_probe.gd -- --fresh --orbit --no-intro --save-dir=bh --orbit-sled=1 --bh=write
##   XDG_DATA_HOME=$D godot --headless --path . -s tools/bughunt/sled_probe.gd -- --orbit --no-intro --save-dir=bh --bh=read
## write: rides 190 m from the pad, gets off (--bh=write_mounted stays on), saves. read: prints the
## distance from Lumi to the sled after the load (1.6 m parked, 0 m ridden; it was 183 m: the start pad).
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

func _go(cs) -> void:
	var so = cs.get("orbit")
	var sites = so.sites
	var sled = sites.sled
	var patch = cs.get("patch")
	var g = so.globe
	var GS = root.get_node("GameState")
	var SM = root.get_node("SaveManager")
	if mode == "write" or mode == "write_mounted":
		print("[bh] mounted at start=", sled.mounted, " tier=", GS.upgrades.get("hover_sled", GS.upgrades))
		var d: Vector3 = g.terrain.local_to_dir(g.start_cell(), 150.0, -120.0)
		patch.place_on_sphere(g.terrain.ground(d), patch.forward())
		await create_timer(0.5).timeout
		if mode == "write":
			sled.dismount()
			await create_timer(0.3).timeout
		print("[bh] write: lumi-sled dist=%.1f mounted=%s lumi=%s" % [sled.global_position.distance_to(patch.global_position), sled.mounted, str(g.to_dirh(patch.global_position))])
		print("[bh] saved=", SM.save_game())
		SM.finish_write()
		quit(0)
	else:
		print("[bh] read: lumi-sled dist=%.1f mounted=%s lumi=%s prompt='%s' tier=%s" % [sled.global_position.distance_to(patch.global_position), sled.mounted, str(g.to_dirh(patch.global_position)), sled.prompt(), str(GS.upgrades)])
		quit(0)
