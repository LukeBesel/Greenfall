class_name CradleAnswers
extends Node
## [home] "The Cradle Answers": the Cradle Returns beat before the true ending (docs/DECISIONS.md,
## Homeward). The pad is green and the beacon is lit, so the ark comes, but it will not land: its
## Settlers sleep aboard and the charter forbids waking them into a dying system. The whole Verdance
## system was strip-mined long ago. So: restore every planet, then build the Homeward rocket.
## Plays once per profile (Homeward.answered); a quit midway replays it on the next load.
## Off-world shots use the SpaceStage; always hands the screen back (Cine).

static var playing: bool = false

# l10n:begin
const LINES: Array[Array] = [
	["Lumi. That star. It isn't moving like a star.", 4.0],
	["CRADLE: LM-1, we see your beacon. Verdance is green.", 5.5],
	["CRADLE: Landing denied. Only one world shows life.", 6.0],
	["The charter says all five must live before the Settlers wake.", 6.0],
	["The miners left us five scrap heaps. Look what grew here.", 6.5],
	["Ochre, Tidewell, Rime, Anvil. One world at a time.", 5.0],
	["Then we build a rocket and fly the last seed home.", 5.5],
	["CRADLE: Holding orbit. We'll wait for you, little robot.", 5.0],
]
## Said in place of LINES[key] when Lumi has already landed on another planet: robots left at home can
## bring the beacon up while Lumi is away, and then nobody needs those worlds introduced.
const TRAVELLED: Dictionary[int, Array] = {
	2: ["CRADLE: Landing denied. Your work out there is not done.", 6.0],
	5: ["You've been out there. You know what's left to do.", 5.0],
}
# l10n:end

var world: Node

var _mine: bool = false  # this node set `playing`
var _next_line := -1  # the opening title comes before WREN
var _lines: Array[Array] = []  # lines(), read once as the transmission opens
var _remaining := 0.0


static func lines() -> Array[Array]:
	var out: Array[Array] = LINES.duplicate()
	for k: int in range(1, Homeward.planets().size()):
		if Homeward.world_of(k) >= 0:
			for i: int in TRAVELLED:
				out[i] = TRAVELLED[i]
			break
	return out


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
	print("[home] the Cradle answers")
	var c := Cine.new()
	c.world = world
	add_child(c)
	c.begin()
	c.fade_to(1.0, 0.5)
	c.prepare_stage("", true)
	await StoryScene.wait(self, 0.55)
	await _show_system(c)
	Homeward.state()["answered"] = true
	GameState.flags["cradle_answered"] = true
	Codex.unlock("homeward:charter")
	Codex.unlock("homeward:buried_worlds")
	Homeward.mirror_stats()
	Homeward.save()
	await c.end()
	playing = false
	EventBus.toast.emit(_next_step(), "story")
	queue_free()


## The ark flies in below the four worlds. All fit the frame at once,
## so the names can follow without another pan or a cut.
static func _wide_view(st: SpaceStage) -> void:
	st.aim(Vector3(-44, 18, 80), Vector3(0, 13, 0), 72.0)


func _show_system(c: Cine) -> void:
	# Skip during the opening fade still earns the records without building a hidden shot.
	if c.skipped:
		return
	if c.stage == null:
		c.prepare_stage("", true)
	if await c.stage_built("space"):
		return
	var st: SpaceStage = c.open_stage(true)
	st.set_planet_green(0.75)
	var ark: CradleShip = st.ark
	ark.rotation = Vector3(0, -PI * 0.5, 0)
	ark.position = Vector3(-60, 6, -10)
	ark.thrust = 1.4
	var pl: Array[MeshInstance3D] = SystemProps.add_planets(st, Vector3.ZERO, Homeward.state()["pct"])
	var still := Settings.reduced_motion
	if still:
		_wide_view(st)
	else:
		st.aim(Vector3(34, 10, 58), Vector3(-10, -6, 0), 44.0)
	await c.settle()
	ark.create_tween().tween_property(ark, "position", Vector3(0, 2, 0), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not still:
		st.shot(Vector3(34, 10, 58), Vector3(-10, -6, 0), Vector3(20, 6, 44), Vector3(0, -2, 0), 14.0, 44.0, 40.0)
	c.fade_to(0.0, 1.5)
	var panned: bool = still
	while not c.skipped:
		var dt := 0.0 if get_tree().paused else get_process_delta_time()
		if _advance_transmission(c, dt):
			break
		HomewardDirector.shot_tick(dt)
		if _next_line >= 5 and not panned and not pl.is_empty():
			panned = true  # the rest of the system: four dusty worlds far off
			st.shot(Vector3(20, 6, 44), Vector3(0, -2, 0), Vector3(6, 14, 30), pl[1].position, 9.0, 40.0, 30.0)
		await c.frame


## Give each shot its minimum time and let the bar finish every translated
## page before sending the next line. This includes the last line before Cine.end.
func _advance_transmission(c: Cine, dt: float) -> bool:
	if c.skipped:
		return true
	if dt <= 0.0:
		return false
	if _next_line < 0:
		_lines = lines()
		c.caption(tr("Cradle Returns  ·  the ark answers") if Settings.subtitles_enabled else "")
		_next_line = 0
		_remaining = 0.5
		return c.skipped
	_remaining -= dt
	if _remaining > 0.0:
		return false
	if Settings.subtitles_enabled and is_instance_valid(Subtitles.current) and Subtitles.current.is_busy():
		return false
	if _next_line == _lines.size():
		return true
	var line: Array = _lines[_next_line]
	if Settings.subtitles_enabled:
		c.wren(tr(str(line[0])).format({"name": GameState.flags.get("patch_name", "Lumi")}), 2)
	else:
		# WREN speaks in chirps. Keep the sound without queuing invisible pages.
		Audio.play("speech", 1.0, Subtitles.CHIRP_DB)
	_remaining = float(line[1])
	_next_line += 1
	return false


## The beacon can light after Lumi has already flown to another planet.
func _next_step() -> String:
	if Homeward.drive() >= 5:
		return tr("The Cradle is holding orbit. The system map ({open_globe}) shows which worlds still need you.")
	return tr("The Cradle is holding orbit. All five worlds must be green. Build the Mk V Orbital drive to reach Ochre and Tidewell, then pick one on the map ({open_globe}).")
