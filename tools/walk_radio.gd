class_name WalkRadio
extends RefCounted
## [v10snd] Owner, 2026-11-15 (item 108): "the first song should play when you find a cd in the
## rubble close by at the start. It should play sun baked and tell you when you find cds you can
## play at will ... first song is after CD and player can play sun baked whenever they want."
## A new game played with real keys and mouse clicks (the reloads are tools/walk_home.gd's: the
## pause key, Quit and the title's Continue; then the autosave, a kill and Continue):
##   0. the radio on the landing deck plays the main theme, the one CD left in it (E), and Stop ends it;
##   1. no song before the CD, even with the shuffle's wait run out; the radio key opens nothing;
##      no CD lies there yet;
##   2. quit and Continue: still no song, and the minutes until the CD (first_cd.after_s) run on;
##   3. once they are over, the next trash Lumi scoops (move key, scoop held) has the CD under it and
##      it flies to him: Dune Caravan is the playing song at once, it is in the collection, and the
##      message names the radio key;
##   4. the radio key opens the radio; Stop stops the song; picking Dune Caravan plays it again;
##   5. kill and Continue: the CD stays found, the radio is still on Dune Caravan and it plays;
##   7. the first base upgrade stands the radio beside the workbench, and it plays there;
##   6. "Random songs": a song comes up by itself once the wait is over, never the one just heard.
## --walk-radio-old: instead of 2-7, a save from before 24 Dec, whose CD lies in a hex by the bin: it
## still lies there after Continue, and Lumi drives into it.
## --walk-radio-clean: the same save, but the hex comes clean without Lumi (a robot, the 95% sweep):
## the CD is given all the same.
## --walk-radio-noscoop: nobody scoops anything (an old save with its base all clean): it is given.
## --walk-radio-shots=/abs/dir (rendered) saves frames: the CD lying, the card, the radio open.
## --walk-radio[=S] (after S s, default 8): prints [walk-radio] lines, exit 1 on a failure.
## tools/check_exit.sh runs it.

static var _fails: Array[String] = []
static var _toasts: Array[String] = []
static var _live: bool = false


static func run_dev(p_so: SliceOrbit) -> void:
	if _live:  # a reload built a new world: the running walk picks it up (WalkHome._reload)
		WalkHome._reborn = p_so
		return
	_live = true
	WalkHome._bind(p_so)
	var tree: SceneTree = WalkHome.tree
	await tree.create_timer(DevHooks.get_f("walk-radio", 8.0)).timeout
	if not await WalkHome._wait_world():
		print("[walk-radio] FAIL: no objectives / Lumi")
		tree.quit(1)
		return
	EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(t))
	for k: int in 1200:  # WREN's brief reveals the card (the reload compares the card)
		if WalkHome.ob.revealed:
			break
		await tree.create_timer(0.25).timeout
	await tree.create_timer(1.0).timeout
	var song: String = Tunes.first_cd_id()
	_check(song == "dune_caravan", "the first CD is Dune Caravan and its file is there (%s)" % song)

	# 1. Before the CD.
	_check(not (await _disc(2)).is_finite() and CdFinds.first_s() > 0.0, "no CD lies there yet (%.0f s of play)" % CdFinds.first_s())
	await _no_song("before the CD")
	await WalkHome._tap(JunoHub.ask("music"))
	_check(not _picker().is_open, "before the CD the radio key opens nothing")
	await _landing_radio()

	if DevHooks.has("walk-radio-noscoop"):
		Tunes.st()["first_s"] = 2.0 * float(Tunes.first_cd_cfg()["after_s"]) - 1.0
		await tree.create_timer(3.0).timeout
		_check(Tunes.first_cd_found() and Tunes.now_playing() == song, "no trash scooped for as long again: the CD is given ('%s' plays)" % Tunes.now_playing())
		_done()
		return
	if DevHooks.has("walk-radio-clean") or DevHooks.has("walk-radio-old"):
		await _old_save(song)
		return

	# 2. Quit and Continue.
	var before: float = CdFinds.first_s()
	if not await WalkHome._reload("radio before the CD", func() -> Dictionary: return _state()):
		return
	_check(not (await _disc(2)).is_finite() and CdFinds.first_s() >= before, "after Continue the minutes until the CD run on (%.0f s, then %.0f s)" % [before, CdFinds.first_s()])
	await _no_song("after Continue, before the CD")

	# 3. The next trash after its minutes of play.
	Tunes.st()["first_s"] = float(Tunes.first_cd_cfg()["after_s"])
	_check(not (await _disc(2)).is_finite(), "its time alone does not bring it out")
	_toasts.clear()
	var junk: Vector3 = _old_spot()
	WalkHome._stand(junk + (junk - (WalkHome.w.depot as Node3D).global_position).normalized() * 5.0, junk)
	await WalkHome._frames(6)
	await _drive_to(junk, 25.0)
	_check(Tunes.first_cd_found(), "scooping trash turns the CD up, and it flies to him")
	await _shot("cd_flying")
	await _shot("cd_card")
	_check(Tunes.now_playing() == song, "Dune Caravan is the playing song at once (playing: '%s')" % Tunes.now_playing())
	_check(Tunes.is_found(song) and song in Tunes.found(), "Dune Caravan is in the collection")
	var key: String = Settings.glyph(JunoHub.ACTION)
	var cdf: Node = WalkHome.w.find_child("CdFinds", true, false)
	var said: String = str(cdf.get("first_card_text"))
	var card: Node = cdf.get_node_or_null("FirstCdCard")
	_check(card != null and said != "" and key in said and TranslationServer.translate(Tunes.title(song)) in said and ("Juno" in said) == Glim.is_found(),
		"a card with a CD picture names the song, the radio key %s, and Juno once he is found: \"%s\"" % [key, said])
	_check(not (await _disc(1)).is_finite(), "the CD is gone from the ground")

	# 4. The radio: stop, play again.
	await _radio_pick(Tunes.OFF)
	await tree.create_timer(2.5).timeout
	_check(Tunes.radio_mode() == Tunes.OFF and Tunes.now_playing() == "", "the radio's Stop stops the song (mode %s, playing '%s')" % [Tunes.radio_mode(), Tunes.now_playing()])
	var d: Node = Tunes.director()
	d.set("gap_left", 0.0)
	await tree.create_timer(2.0).timeout
	_check(Tunes.now_playing() == "", "stopped stays stopped: no song comes by itself")
	await _radio_pick(song)
	await tree.create_timer(0.5).timeout
	_check(Tunes.radio_mode() == song and Tunes.now_playing() == song, "picking Dune Caravan on the radio plays it (mode %s, playing '%s')" % [Tunes.radio_mode(), Tunes.now_playing()])

	# 5. Kill and Continue.
	if not await WalkHome._reload("radio on Dune Caravan", func() -> Dictionary: return _state()):
		return
	await tree.create_timer(2.0).timeout
	_check(Tunes.first_cd_found() and Tunes.is_found(song), "after Continue the CD stays found")
	_check(Radio.playing() == song and Tunes.now_playing() == song, "after Continue the radio is still on Dune Caravan and it plays (radio %s, playing '%s')" % [Radio.playing(), Tunes.now_playing()])
	_check(not (await _disc(1)).is_finite(), "after Continue no second CD lies there")

	# 6. Back to random songs.
	await _radio_pick("")
	await tree.create_timer(2.5).timeout
	_check(Tunes.radio_mode() == "" and Tunes.now_playing() == "", "\"Random songs\" hands the music back: quiet first (mode '%s', playing '%s')" % [Tunes.radio_mode(), Tunes.now_playing()])
	d = Tunes.director()
	d.set("gap_left", 0.0)
	var got: String = ""
	for k: int in 80:
		got = Tunes.now_playing()
		if got != "":
			break
		await tree.create_timer(0.25).timeout
	_check(got != "" and got != song and Tunes.has_file(got), "when the wait is over a song comes by itself, not the one just heard ('%s')" % got)
	var gap: Array = Tunes.rule("gap_s", SolarSystem.current_id(), [0, 0])
	_check(float(gap[0]) >= 120.0 and float(gap[1]) <= 480.0, "the quiet between songs is 2-8 min (%s s)" % str(gap))
	await _tidy_radio()
	_done()


## The hex by the bin where the first CD lay from the start in saves made before 24 Dec.
const OLD_HEX: int = 99759


static func _old_spot() -> Vector3:
	return (WalkHome.w.find_child("CdFinds", true, false) as CdFinds).spot(OLD_HEX)


static func _old_save(song: String) -> void:
	CdFinds.pending()[CdFinds.FIRST_KEY + "sunbaked"] = {"hub": 0, "hex": OLD_HEX, "planet": "verdance", "first": true}
	Tunes.st().erase("first_s")
	if not await WalkHome._reload("an earlier save, its CD by the bin", func() -> Dictionary: return _state()):
		return
	var spot: Vector3 = await _disc()
	_check(spot.is_finite() and spot.distance_to(_old_spot()) < 1.0, "an earlier save: the CD still lies by the bin")
	if not spot.is_finite():
		_done()
		return
	await _no_song("an earlier save, before the CD")
	var cdf: CdFinds = WalkHome.w.find_child("CdFinds", true, false) as CdFinds
	if DevHooks.has("walk-radio-clean"):
		var far: float = WalkHome.p.global_position.distance_to(spot)
		EventBus.hex_cleaned.emit(OLD_HEX, WalkHome.w.field.hex_center(OLD_HEX), BigNum.new(0.0))
		await WalkHome.tree.create_timer(2.0).timeout
		_check(Tunes.first_cd_found(), "its hex comes clean with Lumi %.0f m away: the CD flies to him" % far)
	else:
		await _drive_in(spot)
		_check(Tunes.first_cd_found(), "driving into the CD picks it up")
	_check(Tunes.now_playing() == song, "and Dune Caravan plays ('%s')" % Tunes.now_playing())
	_check(cdf.get_node_or_null("FirstCdCard") != null and ("Juno" in cdf.first_card_text) == Glim.is_found(), "and the card shows, with Juno once he is found")
	_check(not (await _disc(1)).is_finite() and not CdFinds.pending().keys().any(func(k: Variant) -> bool: return str(k).begins_with(CdFinds.FIRST_KEY)), "no CD is left behind")
	_done()


## From 5 m out into the CD; a player who is blocked comes at it from another side.
static func _drive_in(spot: Vector3) -> void:
	var up: Vector3 = spot.normalized()
	var away: Vector3 = spot - (WalkHome.w.depot as Node3D).global_position
	away = (away - up * away.dot(up)).normalized()
	var side: Vector3 = up.cross(away).normalized()
	var tries: Array[Vector3] = [away, side, -side, -away]
	for k: int in tries.size():
		WalkHome._stand(spot + tries[k] * 5.0, spot)
		await WalkHome._frames(6)
		if k == 0:
			_check(not Tunes.first_cd_found(), "standing 5 m away does not pick it up")
		await _drive_to(spot, 25.0)
		if Tunes.first_cd_found():
			return


static func _deck() -> Radio:
	return ExtrasDirector.of(WalkHome.w).radio


## Lumi on the open side of the radio, `m` metres from its E spot, facing it.
static func _at_radio(m: float = 0.5) -> void:
	var reach: Vector3 = (_deck().get("_anchor") as Node3D).global_position
	WalkHome._stand(reach + _deck().global_basis.x * m, _deck().global_position)
	await WalkHome._frames(20)


## Lucas, 22 Dec: "the radio at the start should be able to play music but just one song that a cd was
## left in": E at the radio on the deck plays it and opens the player, Stop ends it.
static func _landing_radio() -> void:
	var left: String = Tunes.radio_disc()
	var r: Radio = _deck()
	_check(r.visible and r.on_floor() and left != "", "a radio with a CD in it (%s) lies on the deck" % left)
	await _at_radio()
	await _shot("radio_on_deck", 3.0)
	var ia: Interactables = WalkHome.w.get("interactables")
	print("[walk-radio] prompt: %s" % ia.prompt(WalkHome.p.global_position))
	await WalkHome._tap("interact")
	await WalkHome._pframes(6)
	await WalkHome.tree.create_timer(2.0).timeout
	var pk: TunesPicker = _picker()
	_check(pk.is_open, "E at the radio opens the music player")
	_check(Tunes.now_playing() == left and Tunes.director().on_air(), "and plays its CD (playing '%s')" % Tunes.now_playing())
	_check(pk._list.get_child_count() == 1, "with just that one song in it (%d)" % pk._list.get_child_count())
	await _shot("radio_player")
	if pk.is_open:
		await WalkHome._click(pk.row(Tunes.OFF))
		await WalkHome.tree.create_timer(2.5).timeout
	_check(not pk.is_open and Tunes.now_playing() == "", "Stop ends the song and closes the player")
	_check(not Tunes.first_cd_found() and not Tunes.radio_open(), "the CD stays the radio's: nothing was collected")


## The first base upgrade moves the radio beside the workbench. It works there too.
static func _tidy_radio() -> void:
	var r: Radio = _deck()
	var hub: Hub = WalkHome.w.get("hub")
	var from: Vector3 = r.global_position
	for c: String in (hub.level_def(2).get("cost", {}) as Dictionary):
		GameState.add_currency(c, BigNum.from_float(1.0e6))
	_check(hub.level >= 2 or hub.upgrade(), "the base goes to level 2")
	await WalkHome.tree.create_timer(1.5).timeout
	_check(r.is_tidy() and r.global_position.distance_to(from) > 3.0, "the radio moved %.1f m" % r.global_position.distance_to(from))
	_check(r.global_position.distance_to(WalkHome.w.call("bench_pos")) < 4.0, "and stands beside the workbench")
	await _at_radio(0.4)
	await _shot("radio_by_bench", 3.0)
	await WalkHome._tap("interact")
	await WalkHome._pframes(6)
	var pk: TunesPicker = _picker()
	_check(pk.is_open and pk.row(Tunes.first_cd_id()) != null and pk.row(Tunes.radio_disc()) != null, "E there opens the player with the found CDs and its own")
	await _shot("radio_player_later")
	if pk.is_open:
		await WalkHome._click(pk.row(Tunes.radio_disc()))
		await WalkHome.tree.create_timer(1.0).timeout
	_check(Tunes.now_playing() == Tunes.radio_disc(), "and its own CD still plays ('%s')" % Tunes.now_playing())


static func _done() -> void:
	_fails.append_array(WalkHome._fails)
	print("[walk-radio] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	WalkHome.tree.quit(0 if _fails.is_empty() else 1)


## What must be the same after a reload.
static func _state() -> Dictionary:
	return {"first_cd": Tunes.first_cd_found(), "radio": Radio.playing(), "found": ",".join(Tunes.found())}


static func _picker() -> TunesPicker:
	return WalkHome.w.find_child("TunesPicker", true, false) as TunesPicker


## Where the first CD lies (waits up to `secs` for it to be put out); Vector3.INF when it is not out.
static func _disc(secs: int = 30) -> Vector3:
	for k: int in secs * 4:
		var cdf: Node = WalkHome.w.find_child("CdFinds", true, false)
		if cdf != null:
			var at: Vector3 = cdf.call("first_spot")
			if at.is_finite():
				return at - at.normalized() * 0.55  # its ground point
		await WalkHome.tree.create_timer(0.25).timeout
	return Vector3.INF


## No song now, and none starts when the shuffle's wait has run out.
static func _no_song(tag: String) -> void:
	var d: Node = Tunes.director()
	_check(not Tunes.first_cd_found() and Tunes.now_playing() == "", "%s: no song plays" % tag)
	d.set("gap_left", 0.0)
	await WalkHome.tree.create_timer(3.0).timeout
	_check(Tunes.now_playing() == "" and str(d.call("current")) == "", "%s: still no song when the shuffle's wait is over" % tag)
	_check(Audio.is_tunes_hushed(), "%s: the built-in score stays quiet too" % tag)


## Drives Lumi toward a spot with the move keys (as the camera sees it) and the scoop held, until
## the first CD is found or `secs` are up.
static func _drive_to(to: Vector3, secs: float) -> void:
	var tree: SceneTree = WalkHome.tree
	var held: Dictionary = {}
	var set_key: Callable = func(action: String, on: bool) -> void:
		if bool(held.get(action, false)) != on:
			held[action] = on
			WalkHome._send(action, on)
	set_key.call("scoop", true)
	for j: int in int(secs * 10.0):
		if Tunes.first_cd_found():
			break
		var cam: Camera3D = WalkHome.w.get_viewport().get_camera_3d()
		var up: Vector3 = WalkHome.p.global_position.normalized()
		var d: Vector3 = to - WalkHome.p.global_position
		d = (d - up * d.dot(up)).normalized()
		var fwd: Vector3 = -cam.global_transform.basis.z if cam else d
		fwd = (fwd - up * fwd.dot(up)).normalized()
		var right: Vector3 = fwd.cross(up).normalized()
		var z: float = d.dot(fwd)
		var x: float = d.dot(right)
		set_key.call("move_forward", z > 0.35)
		set_key.call("move_back", z < -0.35)
		set_key.call("move_right", x > 0.35)
		set_key.call("move_left", x < -0.35)
		await tree.create_timer(0.1).timeout
	for a: String in held:
		if bool(held[a]):
			WalkHome._send(a, false)
	await WalkHome._frames(4)


## The radio key, then a click on a row: "" (Random songs), Tunes.OFF (Stop) or a song id.
static func _radio_pick(id: String) -> void:
	var pk: TunesPicker = _picker()
	await WalkHome._tap(JunoHub.ask("music"))
	await WalkHome._pframes(4)
	_check(pk != null and pk.is_open, "the radio key opens the radio")
	if pk == null or not pk.is_open:
		return
	await _shot("radio_" + (id if id != "" else "random"))
	var b: Button = pk.row(id)
	_check(b != null, "the radio lists %s" % (id if id != "" else "Random songs"))
	if b == null:
		return
	await WalkHome._click(b)
	await WalkHome._pframes(4)
	_check(not pk.is_open, "a pick closes the radio")


## --walk-radio-shots=/abs/dir (rendered runs): a frame of what the player sees now.
static var _shot_n: int = 0
static func _shot(name: String, wait_s: float = 0.6) -> void:
	var dir: String = DevHooks.get_s("walk-radio-shots", "")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await WalkHome.tree.create_timer(wait_s, true).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = "%s/%02d_%s.png" % [dir, _shot_n, name]
	_shot_n += 1
	WalkHome.tree.root.get_texture().get_image().save_png(path)
	print("[walk-radio] shot %s" % path)


static func _check(ok: bool, what: String) -> void:
	print("[walk-radio] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
