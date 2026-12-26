class_name MusicHooks
extends Node
## Drives the procedural score from game state: mood (explore / base / night / cinematic),
## intensity from how healed the planet and district are, and stingers on key events.

## [sound] Story moods the hooks never override; whoever set one ends it with set_music_mood().
const STICKY_MOODS: Array[String] = ["homecoming"]
const BASE_ENTER: float = 9.0
const BASE_LEAVE: float = 13.0
const HEX_STING_M: float = 30.0  # a hex coming clean farther than this from the camera plays no stinger

var world: Node
var _near_base: bool = false
var _cinematic: bool = false
var _last_hex_sting: float = -10.0
var _t: float = 0.0
var _watch: bool = false
var _watch_last: String = ""


func _ready() -> void:
	# [v9a] Methods, not lambdas: a lambda that uses no member of this node is bound to the script, so
	# it outlived the node on the EventBus autoload and every world load added one more sting.
	EventBus.upgrade_bought.connect(_on_upgrade_bought)
	EventBus.robot_built.connect(_on_robot_built)
	EventBus.hex_restored.connect(_on_hex_restored)
	YardArt.events.bench_lit.connect(_on_bench_lit)
	EventBus.compartment_changed.connect(_on_chest_changed)  # a workbench comes alive: the home one, or a far base's
	EventBus.hex_cleaned.connect(_on_hex_cleaned)
	# [v6sound] A base restored: a song marked "base_restored" in data/songs.json, if there is one.
	EventBus.cradle_district_complete.connect(_on_district_complete)
	Audio.set_music_mood("explore")
	_tunes_setup()  # [tunes]
	# [sound] Dev: --planet-theme=ochre|tidewell|rime|anvil and --restoration=0..1 (pins it).
	if DevHooks.has("planet-theme"):
		var ok: bool = Audio.set_planet_theme(DevHooks.get_s("planet-theme", "verdance"))
		print("[sound] planet theme %s (%s)" % [Audio.get_planet_theme(), "ok" if ok else "unknown id ignored"])
	_watch = DevHooks.has("music-watch")
	_update_intensity()


func _on_upgrade_bought(_id: String, _lvl: int) -> void:
	Audio.music_activity(0.06)  # [sound] busy play picks the upbeat tracks
	Audio.music_sting("upgrade")


func _on_robot_built(_n: String) -> void:
	Audio.music_activity(0.15)
	Audio.music_sting("robot_built")  # the reward (Reward sounds slider; silent under a song)
	Audio.play("robot_hello", 1.0, -7.0)  # the robot itself: a latch and a two-note boot chirp


## The chest's fill changed: the full-chest buzz may speak again (it sounds once per full chest;
## the same fill sent again, as the buzz itself does to shake the HUD meter, changes nothing).
var _chest_fill: float = -1.0
func _on_chest_changed(fill: float, _cap: float) -> void:
	if not is_equal_approx(fill, _chest_fill):
		_chest_fill = fill
		Audio.reset_once("chest")


## A workbench has just been fixed or built with its animation: its lamp is about to stutter on
## (systems/camp/yard_art.gd, t = 0 of that beat). The bench's own sound is made to that timing
## (autoload/Audio.gd "Bench on") and takes the turn at once, so a chime or the checklist's ding
## asked in the same moment does not sound on it. Home and far bases alike.
func _on_bench_lit(_bench: Node3D) -> void:
	Audio.play_turn_now("bench_on", 1.0, -3.0)


## A hex came clean. The stinger is for the ones Lumi sees: her own, and a robot's close by.
## Every hex a crew cleaned anywhere on the planet played it (a recorded game, minutes 30-73: a
## stinger every 23 s on average, with Lumi nowhere near most of them). The chime and the sparkles
## of a far hex were already softer with distance (scenes/slice_orbit.gd on_hex_clean).
func _on_hex_cleaned(_h: int, at: Vector3, _b: BigNum) -> void:
	Audio.music_activity(0.07)
	if Audio.listener_distance(at) > HEX_STING_M:
		return
	var now: float = Time.get_ticks_msec() * 0.001
	if now - _last_hex_sting > 6.0:
		_last_hex_sting = now
		Audio.music_sting("hex_clean")


## A hex went up a level. As with a hex coming clean, the stinger is for the ones Lumi sees: hexes
## level up by themselves all over the cleaned land (the travel walk: 192 asks in 28 minutes, one
## stinger every 25 s even with the 8 s gap).
func _on_hex_restored(h: int) -> void:
	Audio.music_activity(0.1)
	var field: Object = world.get("field") as Object if world else null
	if field != null and field.has_method("hex_center") and Audio.listener_distance(field.call("hex_center", h)) > HEX_STING_M:
		return
	Audio.music_sting("level_up")


func _on_district_complete(_hub: int) -> void:
	Tunes.play_moment("base_restored")


## [tunes] The owner's songs in play: the background shuffle (unless the intro is about to take
## over), the CDs in the rubble and the radio (J, from the first CD on).
## Dev: --cds=id,id grants CDs, --scratched=id,id puts scratched CDs in the case, --cd-drop makes
## the next cleaned hex turn up a CD.

func _tunes_setup() -> void:
	for id: String in DevHooks.get_s("cds", "").split(",", false):
		Tunes.grant(id.strip_edges(), true)
	for id: String in DevHooks.get_s("scratched", "").split(",", false):
		Tunes.hold(id.strip_edges())
	if DevHooks.has("cd-drop"):
		Tunes.st()["pity"] = 999
	Tunes.adopt_old_save()  # [v10snd] a save from before the first-CD rule has heard music already
	if Tunes.context() != "intro":
		Tunes.set_context("play")
	if DevHooks.has("cd-play"):
		# Make the same ownership checks as the live transport after the test
		# collection has been migrated and before the world is shown.
		Radio.play(DevHooks.get_s("cd-play", "shuffle"))
	if world == null:
		return
	var cd := CdFinds.new()
	cd.world = world
	add_child(cd)
	var pk := TunesPicker.new()
	pk.world = world
	world.add_child.call_deferred(pk)
	var sc := ScratchedCdUI.new()
	sc.world = world
	world.add_child.call_deferred(sc)
	var d: Node = Tunes.director()
	if d and world.get("patch") != null:
		d.set("listener", world.patch)
	var crew := CrewSounds.new()  # the globe's robots at work (audio/crew_sounds.gd)
	crew.name = "CrewSounds"
	crew.world = world
	add_child(crew)


func _exit_tree() -> void:
	if is_instance_valid(world):
		Audio.fade_planet_ambience()
	if Tunes.context() == "play":
		Tunes.set_context("none")  # [tunes] the next scene picks its own music


## Story beats call this around cutscenes (first sprout, launches).
func set_cinematic(on: bool) -> void:
	_cinematic = on
	_t = 99.0


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0 or world == null or world.get("patch") == null:
		return
	_t = 0.0
	var d: float = _base_dist(world.patch.global_position)
	if _near_base and d > BASE_LEAVE:
		_near_base = false
	elif not _near_base and d < BASE_ENTER:
		_near_base = true
	var mood: String = "explore"
	if VerdanceEnding.playing:
		# The ending film (story/verdance_ending.gd) asks for the cinematic mood like any cutscene. It
		# is the ending: it gets the ending's music, the Greenfall tune in full (docs/AUDIO.md
		# "Homecoming"), which was written for this moment and was left on the old ending's path.
		mood = "homecoming"
	elif _cinematic:
		mood = "cinematic"
	elif _near_base:
		mood = "base"
	elif world.get("sky_director") != null:
		var tod: float = world.sky_director.time_of_day
		if tod < 0.22 or tod > 0.8:
			mood = "night"
	# A story mood stays for as long as its film is on screen. Nobody ended "homecoming": after
	# the ending and the credits the game goes on, and it kept the ending's tune (no songs, no
	# night or base music) until the next load.
	var cur: String = Audio.get_music_mood()
	if cur != mood and (not STICKY_MOODS.has(cur) or not _story_on()):
		Audio.set_music_mood(mood)
	_update_intensity()
	if _watch:
		_watch_line()
		_watch_quit(cur)


## Metres from `p` to the nearest base's bin: the home yard's, or a far base's (each has its own
## Depot, planet/sites/far_yard.gd), so every base gets the calm "base" music, not only base 1.
func _base_dist(p: Vector3) -> float:
	var best: float = INF
	var home: Node3D = world.get("depot") as Node3D
	if home != null and home.is_inside_tree():
		best = p.distance_to(home.global_position)
	if world.is_inside_tree():
		for n: Node in world.get_tree().get_nodes_in_group("depot"):
			var dep: Node3D = n as Node3D
			if dep != null and dep.is_inside_tree() and world.is_ancestor_of(dep):
				best = minf(best, p.distance_to(dep.global_position))
	return best


## True while the ending is on screen: the flight to the Cradle, the ark finale, the credits
## (story/homecoming.gd, then story/bloom_finale.gd, which stays until the credits are over).
func _story_on() -> bool:
	for c: Node in world.get_children():
		if (c is Homecoming or c is BloomFinale) and not c.is_queued_for_deletion():
			return true
	return VerdanceEnding.playing


## Dev: --music-watch-quit=first|ending ends the run on what was seen, not on a clock (a loaded
## machine builds the globe slower than any fixed --quit-after: tools/check_planet_music.sh once
## quit before the first [music] line was printed). first: a few seconds after the first [music]
## line. ending: a few seconds after the ending's mood has come and gone again.
var _quit_armed: bool = false
var _saw_ending: bool = false
func _watch_quit(mood_before: String) -> void:
	if _quit_armed or not DevHooks.has("music-watch-quit"):
		return
	var want: String = DevHooks.get_s("music-watch-quit", "first")
	if mood_before == "homecoming":
		_saw_ending = true
	var done: bool = _watch_last != "" if want != "ending" else (_saw_ending and Audio.get_music_mood() != "homecoming")
	if done:
		_quit_armed = true
		print("[music-watch] seen (%s), quitting" % want)
		get_tree().create_timer(3.0, true, false, true).timeout.connect(func() -> void: get_tree().quit())


## Dev: --music-watch prints a [music] line whenever the planet, its score, the mood, the
## restoration (in steps of 0.05) or the ambience bed changes (tools/check_planet_music.sh).
func _watch_line() -> void:
	var amb: Node = Audio.get("_ambience") as Node
	var loops: Array = amb.call("active_loops") if amb else []
	loops.sort()
	var line: String = "planet=%s theme=%s mood=%s resto=%.2f bed=%s loops=%s song=%s" % [
		Audio.get_planet_id(), Audio.get_planet_theme(), Audio.get_music_mood(),
		snappedf(Audio.get_restoration(), 0.05), str(amb.get("planet")) if amb else "", ",".join(PackedStringArray(loops)),
		Tunes.now_playing()]
	if line != _watch_last:
		_watch_last = line
		print("[music] %.0f s  %s" % [float(GameState.stats.get("time_played", 0.0)), line])


func _update_intensity() -> void:
	if world == null:
		return
	var district: float = 0.0
	if world.get("field") != null and world.field.junk_hex_count > 0:
		district = float(world.field.junk_hexes_cleaned()) / float(world.field.junk_hex_count)
	var planet: float = world.planet.restored_fraction() if world.get("planet") != null else 0.0
	# The campaign sets its own restoration for audio. The local ground fraction still helps
	# set intensity, but alternating the two values kept restarting faint restored loops.
	if HomewardDirector.of(world) == null or Homeward.current_planet() < 0:
		Audio.set_restoration(planet)
	var robots: float = minf(1.0, float(world.fleet.robot_total()) / 12.0) if world.get("fleet") != null else 0.0
	Audio.set_music_intensity(clampf(0.12 + 0.45 * district + 0.25 * robots + 0.6 * planet, 0.0, 1.0))
