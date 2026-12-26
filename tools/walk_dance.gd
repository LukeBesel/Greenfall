class_name WalkDance
extends RefCounted
## [dance] Lumi's dances in the real game (player/lumi_dance.gd).
##   --walk-dance                headless: a real song, real keys. He starts by himself, a key ends it at
##                               once and still moves him, he starts again, no dance with the map open.
##                               [walk-dance] lines, exit 1 on a failure.
##   --dance-film=/abs/dir --dance-takes=song:second:length[:step+step],...    rendered, --fixed-fps 30:
##                               every take as numbered JPEGs from the play camera, on the song's own
##                               clock, so the recording can be laid under it afterwards.
##                               --dance-every=N only every Nth picture, --dance-first=N number of the first take,
##                               --dance-seed=N other steps, --dance-near=M camera distance, --dance-lens=DEG a longer lens (never with --no-hud)

const TAG := "[walk-dance]"
static var _fails := 0


static func _check(ok: bool, what: String) -> void:
	print("%s %s: %s" % [TAG, "ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


static func _ready_world(so: SliceOrbit) -> bool:
	WalkHome._bind(so)
	await WalkHome.tree.create_timer(6.0).timeout
	if not await WalkHome._wait_world():
		print("%s FAIL: no world" % TAG)
		WalkHome.tree.quit(1)
		return false
	WalkHome._base_state()
	for k: int in 240:
		if WalkHome.p.input.enabled:
			break
		await WalkHome.tree.create_timer(0.5).timeout
	return true


## Seconds until he dances (or -1).
static func _until_dancing(limit: float) -> float:
	var d := WalkHome.p.dance
	var t := 0.0
	while t < limit:
		if d.song != "":
			return t
		await WalkHome.tree.create_timer(0.25).timeout
		t += 0.25
		if t >= 20.0 and fmod(t, 10.0) == 0.0:  # WREN may be talking: he waits for that
			var p := WalkHome.p
			print("%s waiting: heard \"%s\", untouched %.1f, may %s, busy %s, idle %.1f, voice %s" % [TAG, d.heard(), d.untouched, LumiDance.may(p), LumiIdle.patch_busy(p), p._idle_time, Audio.voice_busy()])
	return -1.0


static func run_dev(so: SliceOrbit) -> void:
	if not await _ready_world(so):
		return
	var tree := WalkHome.tree
	var p: Patch = WalkHome.p
	var d := p.dance
	var cd := Tunes.first_cd_id()
	Tunes.st()["found"] = [cd]
	Tunes.st()["first_id"] = cd  # without it the save counts as one from before the first CD changed
	Tunes.st()["first_cd"] = true
	_check(Tunes.play(cd), "the first CD is on")
	d.untouched = 0.0
	var t := await _until_dancing(60.0)
	_check(t >= 10.0, "he starts by himself after %.1f s, to \"%s\"" % [t, d.song])
	await tree.create_timer(12.0).timeout
	_check(d.song != "" and d.weight == 1.0 and d.step != LumiDance.NOD, "he is in full swing: %s" % d.step)
	var a := d.beat
	var ta := float(Tunes.director().call("sounding_at"))
	await tree.create_timer(4.0).timeout
	var went := (d.beat - a) / LumiDance.bpm_of(d.song) * 60.0
	var sounded := float(Tunes.director().call("sounding_at")) - ta
	_check(absf(went - sounded) < 0.15, "he keeps to the recording: %.2f s of dance, %.2f s of song" % [went, sounded])
	var from := p.global_position
	WalkHome._send("move_forward", true)
	_check(d.song == "", "the key ends it in the same moment")
	await tree.create_timer(0.3).timeout
	_check(d.weight == 0.0, "the pose is gone 0.3 s later")
	await tree.create_timer(0.5).timeout
	var far := p.global_position.distance_to(from)
	WalkHome._send("move_forward", false)
	_check(far > 1.0, "and he walks off with that same press: %.1f m" % far)
	t = await _until_dancing(60.0)
	_check(t >= 10.0, "left alone again he starts again after %.1f s" % t)
	WalkHome._send("open_globe", true)
	await tree.create_timer(0.1).timeout
	WalkHome._send("open_globe", false)
	t = await _until_dancing(20.0)
	_check(t < 0.0, "with the map open he does not dance")
	print("%s %s" % [TAG, "PASS" if _fails == 0 else "FAIL (%d)" % _fails])
	tree.quit(0 if _fails == 0 else 1)


static func run_film(so: SliceOrbit) -> void:
	var dir := DevHooks.get_s("dance-film", "")
	DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled = false
	if not await _ready_world(so):
		return
	var tree := WalkHome.tree
	var p: Patch = WalkHome.p
	var d := p.dance
	for l: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false  # not --no-hud: _wait_world needs the HUD
	WalkHome.p.sphere_cam.set("distance", DevHooks.get_f("dance-near", 3.5))
	WalkHome.p.sphere_cam.set("pitch", DevHooks.get_f("dance-pitch", -0.16))
	var lens := DevHooks.get_f("dance-lens", 0.0)
	if lens > 0.0:  # a long lens from where the play camera stands
		await tree.create_timer(1.0).timeout
		var from := tree.root.get_camera_3d()
		var cam := Camera3D.new()
		from.get_parent().add_child(cam)
		cam.far = from.far
		cam.fov = lens
		cam.look_at_from_position(from.global_position, p.global_position + p.up() * 0.55, p.up())
		cam.make_current()
	d.rng.seed = int(DevHooks.get_f("dance-seed", 3.0))
	var every := maxi(1, int(DevHooks.get_f("dance-every", 1.0)))
	var first := int(DevHooks.get_f("dance-first", 0.0))
	var n := 0
	for take: String in DevHooks.get_s("dance-takes", "clean_sweep:30:6").split(","):
		var bits := take.split(":")
		var at := float(bits[1])
		while fposmod(LumiDance.beat_at(bits[0], at + LumiDance.LEAD_S), 12.0) > 0.05:
			at += 0.01  # from the start of a bar
		d.stop(0.05)
		d._dev_song = bits[0]
		d.start(bits[0], at - 3.0)
		d._phrases = 1  # past the nodding, he turns to the camera
		d.untouched = 99.0
		while d._clock < at:
			await tree.process_frame
		if bits.size() > 3:
			d._queue.assign(Array(bits[3].split("+")))
			d._last = ""
			d.step = d._queue.pop_front()
			d._from = roundf(d.beat)
			d._phrases = 1
		print("%s take %d %s from second %.3f (%s)" % [TAG, n + first, bits[0], d._clock, d.step])
		for i: int in int(float(bits[2]) * 30.0):
			if i % every != 0:
				await tree.process_frame
				continue
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			tree.root.get_texture().get_image().save_jpg("%s/t%d_%04d.jpg" % [dir, n + first, i], 0.93)
			RenderingServer.render_loop_enabled = every == 1
		RenderingServer.render_loop_enabled = false
		n += 1
	tree.quit(0)
