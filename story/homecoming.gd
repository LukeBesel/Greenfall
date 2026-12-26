class_name Homecoming
extends Node
## [home] The true ending, "Homecoming" (docs/DECISIONS.md, Homeward). Every planet of the Verdance
## system is restored; Lumi planted the last seed at the Homeward complex (Cradle Returns) and the
## Mk VII Homeward rocket has lifted off (automation/rocket.gd hands over at HOME). Letterboxed:
##   1. the rocket climbs out of a green Verdance (_climb);
##   2. the way home past the five worlds, each as it was and as it is (_worlds, homecoming_worlds.gd);
##   3. the Cradle wakes, green lights to the bay and then the Settlers' windows, and takes the rocket in (_dock);
##   4. the seed vault: Lumi sets the seedling tray back on its planter table (the tray he climbed
##      into a pod to save in the opening film) (_tray);
##   5. what he brought from the worlds stands on the sill under the glass; he adds the last thing (_shelf);
##   6. Lumi and Juno at the window where the opening began. Then he looked for one green patch (_window);
##   7. the title (ui/credits_roll.gd) and free play at the launch site.
## A profile that launched before all five were green keeps its own approach (_dock from the start) and lines.
## Nothing is marked done before the last picture is over: a quit in the middle leaves the ending to replay.
## Dev: --homecoming[=S] plays it S seconds after the district loads; tools/homecoming_preview.tscn without a globe.

static var playing: bool = false
const CREDITS_DUE := "homecoming_credits_due"  # profile beat: the roll has not run to its end yet

# l10n:begin
const CLIMB_LINES: Array[Array] = [
	["Clear of the air. Look back, {name}. Look at it.", 4.5],
	["No hurry today. Take the long way home, past all five.", 4.5],
]
## One for each world on the way, in the order of data/homecoming.json.
const WORLD_LINES: Array[String] = [
	"The towns have their lamps lit again.",
	"Ochre has a river. It runs all year now.",
	"Tidewell's harbours left a light on.",
	"Rime is warm underneath. Look at its sky.",
	"And from Anvil you can see the stars.",
]
const DOCK_LINES: Array[Array] = [
	["CRADLE:  SYSTEM SURVEY: FIVE WORLDS.  FIVE ALIVE.", 4.5],
	["I've opened the bay, Lumi. Follow the lights. Steady now.", 5.0],
	["See the windows, {name}? The Settlers are waking up.", 4.5],
]
## Older profiles could launch with full fuel and power while work was
## still underway. Keep their original approach until all five are green.
const SPACE_LINES_AWAKE: Array[Array] = [
	["Clear of the air. Look back, {name}. Look at it.", 4.5],
	["Five worlds awake. Not all green yet, but crews are working on every one.", 5.5],
	["CRADLE:  FUEL FULL.  POWER FULL.  OPENING BAY ONE.", 5.0],
	["I've opened the bay, Lumi. Follow the lights. Steady now.", 5.0],
]
const TRAY_LINES: Array[Array] = [
	["You climbed into a pod to save that tray. Wait till the children see their garden.", 6.0],  # [v11film] it said "three hundred years later": the fall is in the game's own time (the opening film)
	["See that light above your bench, {name}? I left it on.", 4.5],
]
## Over the sill: Nell's six things are all there, some treasures are, or only the worlds' own gifts.
const SHELF_NELL := "Nell can have her things back in the morning."
const SHELF_SOME := "You kept their things safe. They'll be glad."
const SHELF_GIFTS := "A little of every world you mended."
const WINDOW_LINES: Array[Array] = [
	["We used to stand here and look for one green patch. Look out the window now.", 4.5],
	["Listen. Five crews checking in. Welcome home, {name}.", 4.5],
]
# l10n:end

var world: Node
var only_part: String = ""  # dev: just this picture (tools/homecoming_preview.gd)
var _c: Cine
var _way: HomecomingWorlds
var _shelf_set: HomecomingShelf
var _juno: GlimBot
var _outside: Array[Node3D] = []  # the five worlds outside the vault's glass, in the order of the journey
var _twinkles: Array[ShaderMaterial] = []
var _vault_ready: bool = false


static func play_now(world: Node) -> Homecoming:
	var h := Homecoming.new()
	h.world = world
	world.add_child(h)
	h.play()
	return h

var _mine: bool = false  # this node set `playing`


func mark_playing() -> void:
	playing = true
	_mine = true


## `playing` is static and outlives the scene: a quit to the title mid-play left it set, and after
## Continue nothing that waits on it ran again (tests/test_story_flags_reset.gd).
func _exit_tree() -> void:
	if _mine:
		_mine = false
		playing = false


func play() -> void:
	if playing:
		return
	mark_playing()
	# A second play on a finished profile (a replay, a dev --homecoming) rolls no second credits.
	# Keyed on Homeward done, not credits_seen: a save that saw the old ark finale already has
	# credits_seen and must still get the true ending's roll the first time.
	var credits_due: bool = not Homeward.done()
	print("[home] homecoming: the rocket rises to the Cradle")
	Homeward.state()["launched"] = true
	Homeward.save()
	if Audio.has_method("set_music_mood"):  # [home] the sound pass's "homecoming" mood (docs/AUDIO.md)
		Audio.call("set_music_mood", "homecoming")
	_c = Cine.new()
	_c.world = world
	add_child(_c)
	_c.begin()
	_c.fade_to(1.0, 0.3)
	if is_instance_valid(Subtitles.current):
		Subtitles.current.clear()  # a line from the yard still waiting its turn would hold up the film's own
	_c.prepare_stage()  # the ark and its sky in the dark, the vault while the rocket docks
	await StoryScene.wait(self, 0.35)
	if not await _c.stage_built("space"):
		await _pictures(Homeward.all_restored())
	# Cine.end restores controls and fades back to the play camera. Have
	# Lumi in place before either that fade or the credits fade reveals him.
	_land_lumi()
	await _c.end(not credits_due)  # straight into the title: the yard and its HUD flashed up in between
	var black: Cine = _c if credits_due else null
	_c = null
	# Only now, with the last picture over: a quit during any of them leaves the ending to replay.
	if credits_due and not Homeward.beat_done(CREDITS_DUE):
		(Homeward.state()["beats"] as Array).append(CREDITS_DUE)  # with "done": the way back to the yard takes a second
	Homeward.state()["done"] = true
	CradleMode.profile["unlocked"] = true
	Homeward.mirror_stats()  # sets stats.homecoming to 1 now that done is set (no inc_stat on top)
	Codex.unlock("homeward:homecoming")
	# Keep the orbital reunion as the ending. The separate one-planet
	# release still uses BloomFinale. Mark the milestone before free play.
	GameState.flags["bloom_finale_seen"] = true
	GameState.flags["credits_seen"] = true
	# Homeward.save persists the profile only. After the launch lock clears,
	# checkpoint the world's last seed and ending flags before the roll, and
	# only then the profile's "done": a quit between the two writes must
	# leave the ending to replay, never "done" with no finale or credits.
	SaveManager.save_game()
	Homeward.save()
	Audio.music_sting("level_up")
	if credits_due:
		await roll_credits(world, black)
	playing = false
	queue_free()


static func _spoken(line: Array) -> String:
	return str(TranslationServer.translate(str(line[0]))).format({"name": str(GameState.flags.get("patch_name", "Lumi"))})


## The roll, and that it is still owed until it has run or was skipped: a game closed while it
## rolls shows it on the next load (HomewardDirector._owed_words).
static func roll_credits(w: Node, black: Node = null) -> void:
	var roll: CreditsRoll = CreditsRoll.play(w, black != null)
	if black != null:
		black.queue_free()
	await roll.finished
	if Homeward.beat_done(CREDITS_DUE):
		(Homeward.state()["beats"] as Array).erase(CREDITS_DUE)
		Homeward.save()



const FIRST_LINE_AT := 0.6
## A line may still be up this long after its picture's planned end; the picture waits for it, no longer.
const LATE_MAX_S := 10.0


## When each line starts, and last the second after the final one, in the language in use. A line gets the time
## the subtitle bar needs to show it, never less than the script gives it: the bar says one line at a time, so
## with shorter slots every line came later, and the last ones over 16 s of black.
static func line_times(lines: Array) -> Array[float]:
	var out: Array[float] = [FIRST_LINE_AT]
	for l: Array in lines:
		out.append(out[-1] + maxf(float(l[1]), Subtitles.total_time(_spoken(l), Subtitles.hold_now()) + 0.1))
	return out


## The lines of each picture, in order.
static func film_lines(full: bool) -> Array:
	if not full:
		return [SPACE_LINES_AWAKE, TRAY_LINES, [[shelf_line(), SHELF_S]], WINDOW_LINES]
	var out: Array = [CLIMB_LINES]
	for i: int in WORLD_LINES.size():
		out.append(_world_line(i))
	return out + [DOCK_LINES, TRAY_LINES, [[SHELF_NELL, SHELF_S]], WINDOW_LINES]


static func _world_line(i: int) -> Array:
	return [[WORLD_LINES[i], float(HomecomingWorlds.cfg()["world_s"]) - FIRST_LINE_AT]]


## Seconds from the first picture to the title, in the language in use, black included.
static func film_length() -> float:
	var s: float = DOCK_REST_S + 0.65 + WINDOW_QUIET_S + 1.65
	for lines: Array in film_lines(true):
		s += line_times(lines)[-1]
	return s


func _talking() -> bool:
	return is_instance_valid(Subtitles.current) and Subtitles.current.is_busy()


## Plays a line list while f(t) runs each frame, then `extra` seconds more. Returns true if skipped.
func _run(lines: Array, f: Callable, extra: float = 0.0) -> bool:
	var at: Array[float] = line_times(lines)
	var total: float = at[-1] + extra
	if DevHooks.has("hc-log"):
		print("[hc] picture of %.1f s: %s" % [total, lines[0][0]])
	var t: float = 0.0
	var li: int = 0
	while t < total or (t < total + LATE_MAX_S and _talking()):
		if _c.skipped:
			return true
		if get_tree().paused:
			await _c.frame
			continue
		var dt: float = get_process_delta_time()
		t += dt
		HomewardDirector.shot_tick(dt)
		if li < lines.size() and t >= at[li]:
			_c.wren(_spoken(lines[li]), 2)
			li += 1
		f.call(t, total, dt)
		await _c.frame
	return false


const SHIP_SCALE := 0.55
const TRAY_DOWN_S := 7.0
const TABLE_TOP := 0.81  # SpaceStage's 7 cm planter lid is centred at 0.775 m.
# Ochre through Anvil, beyond Verdance's limb in both camera setups.
# WREN points them out at 5–10 s, before the camera tilts up to the ark.
const SURVEY_GLOBES := {
	"ochre": Vector4(-239, -72, -196, 10),
	"tidewell": Vector4(-235, -75, -321, 16),
	"rime": Vector4(-73, -81, -486, 13),
	"anvil": Vector4(38, -99, -585, 14)
}


## The nose cap in build_shuttle.py is ahead of the Mk VII mid-section.
## The model origin is under the belly, where the landing gear meets the pad.
static func dock_nose() -> Vector3:
	return Vector3(0.0, 1.02, 3.18 + ShipModel.front_shift(7))


## Follow the curve tangent all the way in. The last segment is vertical,
## so use the ark's aft view as the roll reference throughout the manoeuvre.
static func dock_pose(start: Vector3, contact: Vector3, progress: float) -> Transform3D:
	var scale_v := Vector3.ONE * SHIP_SCALE
	var upright := Basis.looking_at(Vector3.UP, Vector3.BACK, true)
	var finish := contact - upright * (dock_nose() * SHIP_SCALE)
	var bend := start.lerp(finish, 0.3) + Vector3.RIGHT * 6.0
	var align := finish.lerp(Vector3(finish.x, start.y, finish.z), 0.32)
	var k := smoothstep(0.0, 1.0, progress)
	var dir := start.bezier_derivative(bend, align, finish, k).normalized()
	return Transform3D(Basis.looking_at(dir, Vector3.BACK, true).scaled(scale_v),
		start.bezier_interpolate(bend, align, finish, k))


## The camera on the way home, [eye, look-at], `u` 0..1 through the shot. It starts under the climbing
## rocket and pulls back until the whole ark, its bay and green Verdance below are in one picture.
## It still moves a little when the rocket has docked, up to the fade.
static func space_view(u: float, rocket: Vector3) -> Array[Vector3]:
	var e := smoothstep(0.1, 0.8, u)
	var eye := Vector3(24, -30, 40).lerp(Vector3(30, 20, 56), e) + Vector3(-5, 1, 3) * smoothstep(0.6, 1.3, u)
	return [eye, rocket.lerp(Vector3(3, 2.5, 0), e * e)]


const ARK_FILL_DIR := Vector3(-0.3, 0.42, -0.85)
## The ark's lights come on over this share of the shot, once the ark is in the picture. They reach
## the bay as WREN says to follow them.
const WAKE_FROM := 0.49
const WAKE_SHARE := 0.28
## The climb and the docking are one flight with the way home cut in: how far along it the rocket and the
## camera are when the first ends and the second begins.
const CLIMB_SHARE := 0.34
const CLIMB_VIEW := 0.4
const DOCK_SHARE := 0.45
const DOCK_VIEW := 0.44
const DOCK_REST_S := 1.4
const DOCK_BY := 0.66  # the rocket is home at this share of the docking picture
const WINDOWS_FROM := 0.6
const VERDANCE_TURN := Vector3(250, 0, 90)  # a green continent below the ark (degrees), not the salt or the pole
const VERDANCE_BRIGHT := 1.7  # the sun only grazes the side the camera sees
var _space_sun := SpaceStage.SUN_DIR


## The pictures in their order. `full`: all five worlds are green.
func _pictures(full: bool) -> void:
	_c.open_stage()
	_dress_space(full)
	_dress_vault(full)  # goes on by itself while the first pictures run
	if full:
		await _raise_way()
		if _wants("climb") and await _climb():
			return
		if _wants("worlds") and await _worlds():
			return
	if _wants("dock") and await _dock(full):
		return
	while not _vault_ready and not _c.skipped:
		await _c.frame
	if not _c.skipped and _wants("vault") and await _tray():
		return
	if not _c.skipped and _wants("shelf") and await _shelf():
		return
	if not _c.skipped and _wants("window"):
		await _window()


func _wants(part: String) -> bool:
	return only_part == "" or part in only_part.split(",")


# --- Space -----------------------------------------------------------------------------

## A globe for the far-off or the huge: the system map's own, turning slowly.
func _globe(parent: Node3D, pid: String, at: Vector3, radius: float, detail: int, green: float, to_sun: Vector3, bright: float = 1.0) -> PlanetGlobe:
	var g := PlanetGlobe.new()
	g.position = at
	g.radius = radius
	g.lod_fixed = mini(detail, 2 if Settings.quality >= Settings.Quality.MEDIUM else 1)
	g.spin_scale = 0.0  # its green side must still face the picture a minute from now; _window lets them turn
	parent.add_child(g)
	g.setup(pid, green)
	g.set_sun_dirs(to_sun, to_sun.rotated(Vector3.UP, 0.24))
	var light: Dictionary = PlanetGlobe.sun_light(pid)
	g.set_sun_colors(light["a"] * bright, light["b"] * bright)
	return g


static func _green(pid: String, full: bool) -> float:
	return 1.0 if full or pid == "verdance" else maxf(Homeward.stored_pct(Homeward.planet_index(pid)), 0.35)


var _rocket: RocketModel
var _windows: HomecomingWindows
var _dock_at: Vector3
var _climb_from := Vector3(10, -46, 16)


func _dress_space(full: bool) -> void:
	var st: SpaceStage = _c.stage
	st.show_set("space")
	var root: Node3D = st.root_of("space")
	# The opening's painted planet is a wreck by design and stays blurred when it is tinted green: the real
	# globe takes its place, the same size.
	st.planet.visible = false
	_globe(root, "verdance", st.planet.position, SpaceStage.PLANET_R, 2, 1.0, st.sun.global_basis.z, VERDANCE_BRIGHT).rotation_degrees = VERDANCE_TURN
	for pid: String in SURVEY_GLOBES:
		var at: Vector4 = SURVEY_GLOBES[pid]
		_globe(root, pid, Vector3(at.x, at.y, at.z), at.w, 0, _green(pid, full), st.sun.global_basis.z)
	var ark: CradleShip = st.ark
	ark.rotation = Vector3(0, -PI * 0.5, 0)
	ark.position = Vector3(0, 8, 0)
	ark.thrust = 0.25
	_rocket = SystemProps.add_rocket(st, _climb_from)
	# dock_world is the approach marker 1.2 m below the belly. The
	# illuminated collar projects 0.62 m below the skin (CradleShip).
	_dock_at = ark.dock_world() + ark.global_basis.y * 0.58
	if full:
		_windows = HomecomingWindows.on(ark, space_view(1.0, _dock_at)[0])
	_light_space()


## Verdance lights the ark: its green and blue come up from below, on the side the camera sees.
func _light_space() -> void:
	var st: SpaceStage = _c.stage
	st.show_set("space")
	st.set_sun(_space_sun)
	st.set_fill(ARK_FILL_DIR)
	st.fill.light_color = Color(0.62, 0.88, 0.78)
	st.fill.light_energy = 2.0
	st.env.ambient_light_color = Color(0.36, 0.5, 0.52)
	st.env.ambient_light_energy = 0.45  # the deck facing away from both lights; show_set puts it back


## The five worlds of the way home, each drawn once under the black: their first frame is slow.
func _raise_way() -> void:
	var st: SpaceStage = _c.stage
	_space_sun = -st.sun.global_basis.z
	_way = HomecomingWorlds.on(st)
	await _way.raise(_c.frame)
	st.show_set(HomecomingWorlds.SET)
	for i: int in HomecomingWorlds.list().size():
		if _c.skipped:
			return
		_way.pose(i, 0.0, 1.0)
		await _c.frame
	_light_space()


## Out of the air, with all of Verdance behind. True if skipped.
func _climb() -> bool:
	var st: SpaceStage = _c.stage
	if Settings.reduced_motion:
		st.aim(Vector3(24, -30, 40), _climb_from + Vector3(0, 8, 0), 46.0)
	await _c.settle()
	_c.fade_to(0.0, 1.4)
	Audio.film_cue("fanfare", 0.8, -8.0)
	Audio.film_cue("roar", 0.75, -12.0)
	return await _run(CLIMB_LINES, func(t: float, total: float, _dt: float) -> void:
		var q: float = t / total
		_rocket.transform = dock_pose(_climb_from, _dock_at, CLIMB_SHARE * q)
		if not Settings.reduced_motion:
			var view := space_view(CLIMB_VIEW * q, _rocket.position)
			st.aim(view[0], view[1], 46.0))


## Past the five worlds. True if skipped.
func _worlds() -> bool:
	var st: SpaceStage = _c.stage
	if only_part != "":
		_c.fade_to(0.0, 0.3)
	_rocket.reparent(_way, false)
	_way.ship = _rocket
	if _rocket.plume:
		_rocket.plume.power = 0.45
	for i: int in HomecomingWorlds.list().size():
		_dissolve()
		st.show_set(HomecomingWorlds.SET)
		st.env.ambient_light_energy = 0.3
		_way.pose(i, 0.0, 1.0)
		if await _run(_world_line(i), func(t: float, total: float, _dt: float) -> void: _way.pose(i, t, total)):
			return true
	_rocket.reparent(st.root_of("space"), false)
	return false


## The Cradle wakes and takes the rocket in. After the way home (`full`) it picks the climb up again near the
## ark. True if skipped.
func _dock(full: bool) -> bool:
	var st: SpaceStage = _c.stage
	var ark: CradleShip = st.ark
	if full:
		_dissolve()
	_light_space()
	if Settings.reduced_motion:
		# Keep both ends of the approach inside the fixed letterbox.
		st.aim(Vector3(40, -22, 109), _climb_from.lerp(_dock_at, 0.5), 46.0)
	if not full or only_part != "":
		await _c.settle()
		_c.fade_to(0.0, 1.2)
	if not full:
		Audio.film_cue("fanfare", 0.8, -8.0)
		Audio.film_cue("roar", 0.75, -12.0)
	var from: float = DOCK_VIEW if full else 0.0
	var skipped: bool = await _run(DOCK_LINES if full else SPACE_LINES_AWAKE, func(t: float, total: float, _dt: float) -> void:
		var q: float = t / total
		var u: float = lerpf(from, 1.0, q)
		var k: float = clampf(lerpf(DOCK_SHARE, 1.0, q / DOCK_BY), 0.0, 1.0) if full else clampf(t / (total - 3.0), 0.0, 1.0)
		_rocket.transform = dock_pose(_climb_from, _dock_at, k)
		if not Settings.reduced_motion:
			var view := space_view(u, _rocket.position)
			st.aim(view[0], view[1], lerpf(46.0, 42.0, smoothstep(0.1, 0.8, u)))
		if _rocket.plume:
			_rocket.plume.power = 1.0 - smoothstep(0.36, 0.98, k)
		SystemProps.wake_ark(ark, clampf((u - WAKE_FROM) / WAKE_SHARE, 0.0, 1.0), 0.0 if Settings.reduced_motion else t)
		if _windows:
			_windows.wake(clampf((q - WINDOWS_FROM) / (0.97 - WINDOWS_FROM), 0.0, 1.0))
		if k >= 1.0 and not _rocket.has_meta("docked"):
			_rocket.set_meta("docked", true)
			Audio.play("bay_release", 0.9, -13.0)  # it stood 10 dB over everything else
			st.blast(_dock_at, 0.4, Color(0.6, 1.0, 0.7)), DOCK_REST_S)
	if skipped:
		return true
	_c.fade_to(1.0, 0.6)
	return await _c.hold(0.65)


## The picture on screen stays for a moment over the next one and melts into it.
func _dissolve() -> void:
	if DisplayServer.get_name() == "headless":
		return  # nothing is drawn there
	var img: Image = _c.stage.vp.get_texture().get_image()
	if img == null or img.is_empty() or only_part != "":
		return
	var layer := CanvasLayer.new()
	layer.layer = 3  # over the stage, under the bars and the captions
	add_child(layer)
	var old := TextureRect.new()
	old.texture = ImageTexture.create_from_image(img)
	old.set_anchors_preset(Control.PRESET_FULL_RECT)
	old.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	old.stretch_mode = TextureRect.STRETCH_SCALE
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(old)
	var tw := old.create_tween()
	tw.tween_property(old, "modulate:a", 0.0, float(HomecomingWorlds.cfg()["dissolve_s"])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(layer.queue_free)


# --- The vault -------------------------------------------------------------------------

## Walk in from the window side of the planter, just as in the opening.
## The model faces -Z locally. Here the table and camera are ahead at +Z.
static func vault_pose(t: float) -> Transform3D:
	# Lift the tray over the near rim before moving it across the planter.
	var lift := smoothstep(3.2, 5.0, t) - smoothstep(6.5, 8.5, t)
	var at := Vector3(0.36, 0.15 + 0.38 * lift, lerpf(-2.65, -0.9, smoothstep(0.0, 5.8, t)))
	var yaw := PI + 0.32 * smoothstep(TRAY_DOWN_S + 1.5, TRAY_DOWN_S + 3.5, t)
	return Transform3D(Basis(Vector3.UP, yaw), at)


static func tray_position(hand: Vector3, table: Vector3, t: float) -> Vector3:
	var u := smoothstep(5.65, TRAY_DOWN_S, t)
	return hand.lerp(table, u) + Vector3.UP * (0.09 * sin(PI * u))


## The five worlds outside the glass, seen from the window: [direction as (azimuth, height) in degrees, how
## large (radius in degrees)]. Verdance fills the lower half of the window and is placed by hand.
const OUTSIDE := {  # one in each pane over the crossbar, as the last view frames them
	"ochre": Vector3(-39.5, 12.0, 2.5),
	"tidewell": Vector3(-23.5, 13.2, 2.8),
	"rime": Vector3(-5.8, 12.4, 2.3),
	"anvil": Vector3(7.0, 11.6, 2.5),
}
const OUTSIDE_FAR := 1500.0
const VERDANCE_OUTSIDE := Vector3(-130, -383, -690)
const OUTSIDE_TURN := Vector3(240, 0, 90)
const WINDOW_SPOT := Vector3(0.1, 0.15, -3.7)  # where he stood in the opening (Intro.WINDOW_SPOT)


## The vault as he left it, but green outside, his finds on the sill and Juno with him.
func _dress_vault(full: bool) -> void:
	while not _c.stage.has_set("vault") and not _c.skipped:
		await _c.frame
	if _c.skipped:
		return
	var st: SpaceStage = _c.stage
	var root: Node3D = st.root_of("vault")
	st.vault_planet.visible = false
	st.vault_pod.visible = false  # it lies in the yard, down there
	var to_sun := Vector3(-0.55, 0.62, 0.35).normalized()
	_outside.clear()
	_outside.append(_globe(root, "verdance", VERDANCE_OUTSIDE, SpaceStage.PLANET_R, 2, 1.0, to_sun, 1.3))
	_outside[0].rotation_degrees = OUTSIDE_TURN
	await _c.frame
	for pid: String in OUTSIDE:
		var o: Vector3 = OUTSIDE[pid]
		var dir := Vector3(sin(deg_to_rad(o.x)) * cos(deg_to_rad(o.y)), sin(deg_to_rad(o.y)), -cos(deg_to_rad(o.x)) * cos(deg_to_rad(o.y)))
		_outside.append(_globe(root, pid, dir * OUTSIDE_FAR, OUTSIDE_FAR * tan(deg_to_rad(o.z)), 1, _green(pid, full), to_sun))
		await _c.frame
	_shelf_set = HomecomingShelf.new()
	root.add_child(_shelf_set)
	await _shelf_set.raise(func() -> void: await _c.frame)
	if Glim.is_found():
		_juno = GlimBot.new()
		root.add_child(_juno)
		_juno.visible = false
	_vault_ready = true


func _tray() -> bool:
	var st: SpaceStage = _c.stage
	st.show_set("vault")
	var v: Vector3 = SpaceStage.VAULT_AT
	var lumi: PatchModel = st.lumi
	lumi.transform = vault_pose(0.0)
	lumi.holding = true
	lumi.set_happy(1.0)
	if not _shelf_set.last.is_empty():
		(_shelf_set.last["node"] as Node3D).visible = false  # he still has it
	var tray: Node3D = st.tray
	var table := tray.global_position
	table.y = v.y + TABLE_TOP
	var at: Array[float] = line_times(TRAY_LINES)
	if Settings.reduced_motion:
		st.aim(v + Vector3(2.1, 1.7, 3.0), v + Vector3(0.15, 0.95, -0.9), 44.0)
	else:
		st.shot(v + Vector3(2.6, 1.9, 3.2), v + Vector3(0.2, 0.95, -1.3),
			v + Vector3(1.55, 1.45, 2.0), v + Vector3(0.18, 0.95, -0.55), at[-1] * 0.8, 46.0, 40.0)
	await _c.settle()
	_c.fade_to(0.0, 1.0)
	var placed: Array[bool] = [false]
	return await _run(TRAY_LINES, func(t: float, _total: float, dt: float) -> void:
		lumi.transform = vault_pose(t)
		lumi.look_toward(table + Vector3.UP * 0.2 if t < TRAY_DOWN_S + 2.0 else st.cam.global_position)
		_juno_at(Vector3(1.0, 1.5, lerpf(-3.0, -1.35, smoothstep(0.6, 6.4, t))), v + Vector3(0, 0.95, 0) if t < TRAY_DOWN_S + 2.4 else st.cam.global_position)
		if not placed[0]:
			tray.global_position = tray_position(lumi.claw_point() + Vector3.UP * 0.02, table, t)
		if t >= TRAY_DOWN_S and not placed[0]:
			placed[0] = true
			lumi.holding = false
			if not Settings.calm_light(): lumi.flash()
			Audio.film_cue("chime", 1.0, -6.0)
			st.soft_glow(table + Vector3.UP * 0.18, 0.75, Color(0.45, 0.95, 0.5), 0 if Settings.reduced_motion else 9)
		if t >= TRAY_DOWN_S + 1.0 and t - dt < TRAY_DOWN_S + 1.0:
			lumi.sing_to_seeds()
		var lit := smoothstep(TRAY_DOWN_S, TRAY_DOWN_S + 2.5, t)
		st.vault_power = lerpf(0.45, 1.0, lit)
		st.env.ambient_light_energy = lerpf(0.4, 0.9, lit))


## Puts Juno somewhere in the vault (its own space), looking at a point of the stage.
func _juno_at(at: Vector3, look: Vector3) -> void:
	if _juno == null:
		return
	_juno.visible = true
	_juno.position = at
	var flat: Vector3 = look - _juno.global_position
	_juno.rotation = Vector3(0, atan2(-flat.x, -flat.z), 0)


const SHELF_S := 8.2
const LAST_DOWN_S := 5.4  # he sets the last thing on the sill


static func shelf_line() -> String:
	if Treasures.set_done("verdance"):
		return SHELF_NELL
	return SHELF_SOME if not Treasures.found_ids().is_empty() else SHELF_GIFTS


## Along the sill, past everything he brought, to where he adds the last of it. Nothing found: no such picture.
func _shelf() -> bool:
	if _shelf_set.things.is_empty():
		return false
	var st: SpaceStage = _c.stage
	var v: Vector3 = SpaceStage.VAULT_AT
	_dissolve()
	st.show_set("vault")
	st.vault_power = 1.0
	st.env.ambient_light_energy = 0.75
	if only_part != "":
		_c.fade_to(0.0, 0.3)
	var lumi: PatchModel = st.lumi
	_calm_glass()
	var last: Node3D = _shelf_set.last["node"]
	var home: Vector3 = _shelf_set.last["pos"]
	var deg: float = _shelf_set.last["at"]
	var first_deg: float = _shelf_set.things[0]["at"]
	last.visible = true
	lumi.holding = true
	lumi.look_toward(v + home)
	lumi.set_happy(0.8)
	# He stands past the end of the row and turns back to it, so the camera coming along the sill sees his face.
	var stand: Vector3 = HomecomingShelf.spot(deg + 11.0, 4.15, 0.3)
	var facing := Basis(Vector3.UP, atan2(stand.x - home.x, stand.z - home.z))
	var beside: Vector3 = HomecomingShelf.spot(deg + 28.6, 3.93, 1.5)
	lumi.transform = Transform3D(facing, stand)
	return await _run([[shelf_line(), SHELF_S]], func(t: float, total: float, dt: float) -> void:
		var q: float = 0.6 if Settings.reduced_motion else smoothstep(0.0, 1.0, clampf(t / (total - 0.8), 0.0, 1.0))
		var from: float = clampf(first_deg - 7.0, -27.0, deg - 32.0)
		var a: float = lerpf(from, deg - 27.0, q)
		# Close along the things first; it draws back as he comes into the picture.
		var e: float = smoothstep(0.35, 1.0, q)
		st.aim(v + HomecomingShelf.spot(a, lerpf(3.72, 3.1, e), 1.5), v + HomecomingShelf.spot(a + lerpf(17.0, 29.5, e), lerpf(4.8, 4.19, e), lerpf(1.17, 1.2, e)), 44.0)
		# He leans in to set it down, then stands back to see the whole row.
		var lean: float = 0.42 * (smoothstep(LAST_DOWN_S - 2.8, LAST_DOWN_S - 1.0, t) - smoothstep(LAST_DOWN_S + 0.3, LAST_DOWN_S + 1.9, t))
		var at: Vector3 = stand.lerp(Vector3(home.x, stand.y, home.z), lean)
		lumi.transform = Transform3D(facing, at + Vector3(0, 0.012 * sin(t * 1.3), 0))
		var hand: Vector3 = lumi.claw_point() - v
		var u: float = smoothstep(LAST_DOWN_S - 0.9, LAST_DOWN_S, t)
		last.position = hand.lerp(home, u) + Vector3.UP * 0.05 * sin(PI * u)
		if t >= LAST_DOWN_S and t - dt < LAST_DOWN_S:
			lumi.holding = false
			Audio.film_cue("chime", 1.25, -12.0)
		lumi.look_toward(v + home if t < LAST_DOWN_S + 0.7 else v + HomecomingShelf.spot(deg - 22.0, 3.6, 1.1))
		_juno_at(beside, v + home if t < LAST_DOWN_S + 0.7 else lumi.global_position + Vector3(0, 0.9, 0)))


## The blue lamp by the bench no longer shines on the glass: mirrored in it, it hung among the worlds like a
## smudge. `matt`: nor does any other (the things on the sill are small by then and miss nothing).
func _calm_glass(matt: bool = false) -> void:
	var root: Node3D = _c.stage.root_of("vault")
	LiveLayers.put(root.get_node("Glass") as VisualInstance3D, GLASS_LAYER)
	for l: OmniLight3D in root.find_children("*", "OmniLight3D", true, false):
		if l.light_color.b > l.light_color.r * 2.0:
			LiveLayers.shine_on(l, l.light_cull_mask & ~GLASS_LAYER)
		if matt:
			l.light_specular = 0.0


const GLASS_LAYER := 1 << 6


## Where the opening began: at the glass, with one small robot looking for something green. True if skipped.
func _window() -> bool:
	var st: SpaceStage = _c.stage
	var v: Vector3 = SpaceStage.VAULT_AT
	_dissolve()
	st.show_set("vault")
	st.vault_power = 0.8
	st.env.ambient_light_energy = 0.6
	if only_part != "":
		_c.fade_to(0.0, 0.3)
	var lumi: PatchModel = st.lumi
	lumi.holding = false
	lumi.set_happy(1.0)
	lumi.transform = Transform3D(Basis(), WINDOW_SPOT)
	lumi.look_toward(v + Vector3(-6, 1, -30))
	_calm_glass(true)
	for g: PlanetGlobe in _outside:
		g.spin_scale = 0.0 if Settings.reduced_motion else 0.1
	var reply: float = line_times(WINDOW_LINES)[1] + 0.9
	var sung: Array[bool] = [false]
	var skipped: bool = await _run(WINDOW_LINES, func(t: float, total: float, dt: float) -> void:
		# The opening's own move, the other way round: from close behind him back into the room.
		var q: float = 0.5 if Settings.reduced_motion else smoothstep(0.0, 1.0, clampf(t / total, 0.0, 1.0))
		st.aim(v + Vector3(1.05, 1.6, -0.5).lerp(Vector3(1.5, 1.95, 1.0), q), v + Vector3(-0.1, 1.72, -5.0).lerp(Vector3(-0.2, 1.75, -5.0), q), lerpf(40.0, 46.0, q))
		lumi.position.y = WINDOW_SPOT.y + sin(t * 1.1) * 0.012
		# Juno comes up beside him; for a moment they look at each other, then both look out.
		var come: float = smoothstep(0.3, 3.2, t)
		var glance: bool = _juno != null and t > 4.0 and t < 6.2
		_juno_at(Vector3(1.15, 1.35, -2.9).lerp(Vector3(0.78, 1.28, -3.75), come), lumi.global_position + Vector3(0, 0.9, 0) if glance else v + Vector3(-4, 1.5, -40))
		if _juno:
			lumi.look_toward(_juno.global_position if glance else v + Vector3(-6, 1, -30))
		if not sung[0] and t >= reply - 1.9:
			sung[0] = true
			lumi.sing_to_seeds(false)  # two notes: the tune he never could finish alone
		# The five crews finish it, one from every world, in the order of the journey.
		for i: int in 5:
			var at := reply + i * 0.88
			if t >= at and t - dt < at:
				Audio.play("beep", 0.8 + i * 0.08, -6.0, 0.0)
			_twinkle(i, t - at), WINDOW_QUIET_S)
	if skipped:
		return true
	_c.fade_to(1.0, 1.6)
	return await _c.hold(1.65)


const WINDOW_QUIET_S := 3.0


## A small warm light on world `i` as its crew answers, `t` seconds after its note.
func _twinkle(i: int, t: float) -> void:
	if _twinkles.is_empty():
		for g: Node3D in _outside:
			var r: float = (g as PlanetGlobe).radius
			var ball := MeshInstance3D.new()
			ball.mesh = ProcMesh.sphere(1.0, 20, 12)
			var m: ShaderMaterial = SpaceStage.glow_mat(Color(1.0, 0.86, 0.6), 2.6, 0.0)
			ball.material_override = m
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var near: Vector3 = (Vector3(0, 1.6, 0) - g.position).normalized()
			if i == 0 and _twinkles.is_empty():  # Verdance is under the window: a town near its edge
				near = (near + Vector3(-0.05, 0.62, -0.05)).normalized()
				ball.scale = Vector3.ONE * r * 0.045
			else:
				ball.scale = Vector3.ONE * r * 0.36
			ball.position = near * r * 1.02
			g.add_child(ball)
			_twinkles.append(m)
	var k: float = smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.35, 2.4, t)) if t > 0.0 else 0.0
	_twinkles[i].set_shader_parameter("strength", 0.9 * k)


## Restore the player for post-credits free play in the local surface frame.
func _land_lumi() -> void:
	var p: Node3D = world.get("patch") as Node3D
	if p == null:
		return
	p.visible = true
	p.scale = Vector3.ONE
	p.set_physics_process(true)
	var r: Node = world.get("rocket")
	if r != null and r is Node3D:
		p.global_position = (r as Node3D).to_global(Vector3(4.0, 0.3, 6.0))
		(r as Node3D).visible = true
