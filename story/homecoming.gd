class_name Homecoming
extends Node
## [home] The true ending, "Homecoming" (docs/DECISIONS.md, Homeward). Every planet of the Verdance
## system is restored; Lumi planted the last seed at the Homeward complex (Cradle Returns) and the
## Mk VII Homeward rocket has lifted off (automation/rocket.gd hands over at HOME). Letterboxed:
##   1. space: the rocket climbs out of a green Verdance; the four restored worlds glow far off;
##   2. the Cradle, holding orbit, wakes (green running lights) and takes the rocket into its bay;
##   3. the seed vault: Lumi sets the seedling tray back on its planter table (the tray it climbed
##      into a pod to save in the opening film); the drawers light up; WREN welcomes the crew home;
##   4. roll credits and resume free play at the launch site.
## Dev: --homecoming[=S] plays it S seconds after the district loads.

static var playing: bool = false
const CREDITS_DUE := "homecoming_credits_due"  # profile beat: the roll has not run to its end yet

# l10n:begin
const SPACE_LINES: Array[Array] = [
	["Clear of the air. Look back, {name}. Look at it.", 4.5],
	["Five worlds, green. They were left as trash. You left them as gardens.", 5.5],
	["CRADLE:  SYSTEM SURVEY: FIVE WORLDS.  FIVE ALIVE.", 4.5],
	["CRADLE:  HOMEWARD SIGNAL LOCKED.  OPENING BAY ONE.", 5.0],
	["I've opened the bay, Lumi. Follow the lights. Steady now.", 5.0],
]
## Older profiles could launch with full fuel and power while work was
## still underway. Keep their original approach until all five are green.
const SPACE_LINES_AWAKE: Array[Array] = [
	["Clear of the air. Look back, {name}. Look at it.", 4.5],
	["Five worlds awake. Not all green yet, but crews are working on every one.", 5.5],
	["CRADLE:  FUEL FULL.  POWER FULL.  OPENING BAY ONE.", 5.0],
	["I've opened the bay, Lumi. Follow the lights. Steady now.", 5.0],
]
const VAULT_LINES: Array[Array] = [
	["We used to stand here and look for one green patch. Look out the window now.", 4.5],
	["You climbed into a pod to save that tray. Wait till the children see their garden.", 6.0],  # [v11film] it said "three hundred years later": the fall is in the game's own time (the opening film)
	["See that light above your bench, {name}? I left it on.", 5.0],
	["Listen. Five crews checking in. I used to wait all night for one little beep. Welcome home.", 6.0],
]
# l10n:end

var world: Node
var _c: Cine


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
		await _space()
	if not _c.skipped and not await _c.stage_built("vault"):
		await _vault()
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
	# Cine.end restores controls and fades back to the play camera. Have
	# Lumi in place before either that fade or the credits fade reveals him.
	_land_lumi()
	await _c.end(not credits_due)  # straight into the title: the yard and its HUD flashed up in between
	var black: Cine = _c if credits_due else null
	_c = null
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
		out.append(out[-1] + maxf(float(l[1]), Subtitles.total_time(_spoken(l)) + 0.1))
	return out


func _talking() -> bool:
	return is_instance_valid(Subtitles.current) and Subtitles.current.is_busy()


## Plays a line list while f(t) runs each frame, then `extra` seconds more. Returns true if skipped.
func _run(lines: Array, f: Callable, extra: float = 0.0) -> bool:
	var at: Array[float] = line_times(lines)
	var total: float = at[-1] + extra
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


func _space() -> void:
	var st: SpaceStage = _c.open_stage()
	st.show_set("space")
	st.set_planet_green(1.0)
	var full := Homeward.all_restored()
	# Reuse the system map globes at their smallest detail level.
	for pid: String in SURVEY_GLOBES:
		var at: Vector4 = SURVEY_GLOBES[pid]
		var globe := PlanetGlobe.new()
		globe.position = Vector3(at.x, at.y, at.z)
		globe.radius = at.w
		globe.lod_fixed = 0
		globe.spin_scale = 0.0 if Settings.reduced_motion else 0.3
		st.root_of("space").add_child(globe)
		globe.setup(pid, 1.0 if full else maxf(Homeward.stored_pct(Homeward.planet_index(pid)), 0.35))
		var suns := SolarSystem.suns_for(pid, st.sun.global_basis.z)
		globe.set_sun_dirs(suns["a"]["dir"], suns["b"]["dir"])
	var ark: CradleShip = st.ark
	ark.rotation = Vector3(0, -PI * 0.5, 0)
	ark.position = Vector3(0, 8, 0)
	ark.thrust = 0.25
	var rocket: RocketModel = SystemProps.add_rocket(st, Vector3(10, -46, 16))
	# dock_world is the approach marker 1.2 m below the belly. The
	# illuminated collar projects 0.62 m below the skin (CradleShip).
	var dock := ark.dock_world() + ark.global_basis.y * 0.58
	var start: Vector3 = rocket.position
	# Verdance lights the ark: its green and blue come up from below, on the side the camera sees.
	st.set_fill(ARK_FILL_DIR)
	st.fill.light_color = Color(0.62, 0.88, 0.78)
	st.fill.light_energy = 2.0
	st.env.ambient_light_color = Color(0.36, 0.5, 0.52)
	st.env.ambient_light_energy = 0.45  # the deck facing away from both lights; show_set puts it back
	if Settings.reduced_motion:
		# Keep both ends of the approach inside the fixed letterbox.
		st.aim(Vector3(40, -22, 109), start.lerp(dock, 0.5), 46.0)
	await _c.settle()
	_c.fade_to(0.0, 1.2)
	Audio.film_cue("fanfare", 0.8, -8.0)
	Audio.film_cue("roar", 0.75, -12.0)
	var skipped: bool = await _run(SPACE_LINES if full else SPACE_LINES_AWAKE, func(t: float, total: float, _dt: float) -> void:
		var k: float = clampf(t / (total - 3.0), 0.0, 1.0)
		rocket.transform = dock_pose(start, dock, k)
		if not Settings.reduced_motion:
			var view := space_view(t / total, rocket.position)
			st.aim(view[0], view[1], lerpf(46.0, 42.0, smoothstep(0.1, 0.8, t / total)))
		if rocket.plume:
			rocket.plume.power = 1.0 - smoothstep(0.36, 0.98, k)
		SystemProps.wake_ark(ark, clampf((t / total - WAKE_FROM) / WAKE_SHARE, 0.0, 1.0), 0.0 if Settings.reduced_motion else t)
		if k >= 1.0 and not rocket.has_meta("docked"):
			rocket.set_meta("docked", true)
			Audio.play("bay_release", 0.9, -13.0)  # it stood 10 dB over everything else
			st.blast(dock, 0.4, Color(0.6, 1.0, 0.7)), 2.5)
	if skipped:
		return
	_c.fade_to(1.0, 0.6)
	await StoryScene.wait(self, 0.65)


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


func _vault() -> void:
	var st: SpaceStage = _c.open_stage()
	st.show_set("vault")
	var v: Vector3 = SpaceStage.VAULT_AT
	var lumi: PatchModel = st.lumi
	lumi.transform = vault_pose(0.0)
	lumi.holding = true
	lumi.set_happy(1.0)
	var tray: Node3D = st.tray
	var table := tray.global_position
	table.y = v.y + TABLE_TOP
	if Settings.reduced_motion:
		st.aim(v + Vector3(2.1, 1.7, 3.0), v + Vector3(0.15, 0.95, -0.9), 44.0)
	else:
		st.shot(v + Vector3(2.6, 1.9, 3.2), v + Vector3(0.2, 0.95, -1.3),
			v + Vector3(1.55, 1.45, 2.0), v + Vector3(0.18, 0.95, -0.55), line_times(VAULT_LINES)[-1] * 0.55, 46.0, 40.0)
	await _c.settle()
	_c.fade_to(0.0, 1.0)
	var placed: Array[bool] = [false]
	var first_reply: float = line_times(VAULT_LINES)[VAULT_LINES.size() - 1] + 0.6
	var skipped: bool = await _run(VAULT_LINES, func(t: float, _total: float, dt: float) -> void:
		lumi.transform = vault_pose(t)
		lumi.look_toward(table + Vector3.UP * 0.2 if t < TRAY_DOWN_S + 2.0 else st.cam.global_position)
		if not placed[0]:
			tray.global_position = tray_position(lumi.claw_point() + Vector3.UP * 0.02, table, t)
		if t >= TRAY_DOWN_S and not placed[0]:
			placed[0] = true
			lumi.holding = false
			lumi.flash()
			Audio.film_cue("chime", 1.0, -6.0)
			st.soft_glow(table + Vector3.UP * 0.18, 0.75, Color(0.45, 0.95, 0.5), 0 if Settings.reduced_motion else 9)
		if t >= TRAY_DOWN_S + 1.0 and t - dt < TRAY_DOWN_S + 1.0:
			lumi.sing_to_seeds()
		var lit := smoothstep(TRAY_DOWN_S, TRAY_DOWN_S + 2.5, t)
		st.vault_power = lerpf(0.45, 1.0, lit)
		st.env.ambient_light_energy = lerpf(0.4, 0.9, lit)
		# Five quiet replies to WREN's last line. One per crew, independent
		# of the frame rate, with space beside Lumi for each note to rise.
		for i: int in 5:
			var at := first_reply + i * 0.88
			if t >= at and t - dt < at:
				Audio.play("beep", 0.8 + i * 0.08, -6.0, 0.0)
				if not Settings.reduced_motion:
					st.note(lumi.global_position + Vector3(-0.5, 1.0, 0)), 2.0)
	if skipped:
		return
	_c.fade_to(1.0, 0.8)
	await StoryScene.wait(self, 0.85)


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
