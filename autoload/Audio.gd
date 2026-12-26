extends Node
## Procedural audio. Built-in effects are synthesized at startup or on first use.
## Final assets can replace any sound by name via `override(name, streams)`.
##
## Music: a generative, layered ambient score (audio/music_director.gd, instruments from
## audio/music_synth.gd) on the "Music" bus. Drive it with `set_music_mood()` ("explore",
## "night", "base", "cinematic", "menu", "homecoming"), `set_music_intensity(0..1)` and `music_sting(name)`.
##
## [sound] Planets: `set_planet_theme(id)` re-voices the score and swaps the ambience bed for a
## solar-system planet ("verdance", "ochre", "tidewell", "rime", "anvil"); `set_restoration(0..1)`
## blooms both from ruined to restored. `hold_theme()` / `release_theme()` let the radio preview
## a theme without fighting the planet. `duck(seconds)` dips music and ambience under WREN lines.
## See docs/AUDIO.md.

const RATE: int = 22050
const PENTATONIC: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]

var _sounds: Dictionary = {}  # name -> Array[AudioStreamWAV]
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _rng := RandomNumberGenerator.new()
var _loops: Dictionary = {}  # name -> AudioStreamWAV (looping)
var _recorded_loops: Dictionary = {}  # name -> AudioStream (looping): data/sound_files.json "loops"
var _loop_players: Dictionary = {}  # name -> AudioStreamPlayer

const MusicSynth := preload("res://audio/music_synth.gd")
const MusicDirector := preload("res://audio/music_director.gd")
const MusicVoices := preload("res://audio/music_voices.gd")
const PlanetSynth := preload("res://audio/planet_synth.gd")  # [sound]
const PlanetThemes := preload("res://audio/planet_themes.gd")  # [sound]
const MusicTracks := preload("res://audio/music_tracks.gd")  # [sound]
const AmbienceBeds := preload("res://audio/ambience.gd")  # [sound]
const AmbienceSynth := preload("res://audio/ambience_synth.gd")  # [sound]
const TunesDirector := preload("res://audio/tunes_director.gd")  # [tunes]
const Materials := preload("res://audio/material_synth.gd")
## [sound] Mix: how far music / ambience dip while WREN speaks, and the attack / release times.
## [v6sound] Fallbacks only: the values in use are "duck" in data/sound.json.
const DUCK_MUSIC_DB: float = -7.0
const DUCK_AMB_DB: float = -4.5
const DUCK_ATTACK_S: float = 0.25
const DUCK_RELEASE_S: float = 0.9

## When false the score fades out (stingers still play; they are feedback).
var music_enabled: bool = true
var _music: RefCounted  # MusicDirector
var _music_voices: Node
var _music_lpf: AudioEffectLowPassFilter
var _music_last_us: int = 0
var _music_samples: Dictionary = {}
var _ambience: Node  # [sound] audio/ambience.gd
var _theme_world: String = "verdance"  # [sound] what the planet asked for
var _resto_world: float = 0.0
var _hold_id: String = ""  # [sound] radio preview (wins over the world while set)
var _hold_resto: float = 0.0
var _duck_until_us: int = 0
var _duck: float = 0.0  # 0..1, smoothed
var _duck_by: Dictionary = {}  # [O193] owner -> real usec its duck ends (end_duck drops it early)
var _duck_anon_us: int = 0  # [O193] the latest end of a duck asked for without an owner
## [eggs2] Hush: a source that plays its own music in the world (the jukebox) fades the whole
## score out (mood layers, stingers, radio tracks: everything on the Music bus) while it plays.
const HUSH_FADE_S: float = 1.5
var _hush_by: Dictionary = {}  # owner -> true
var _hush: float = 0.0  # 0..1, smoothed
const MACHINE_NEAR_M: float = 12.0
const MACHINE_FAR_M: float = 60.0
var _loop_tune: Dictionary = {}  # loop name -> pitch factor picked when it last started
var _turn_wait: Dictionary = {}  # the musical event waiting for its turn ({} when none)
var _turn_free_s: float = -100.0  # real second from which the next one may play
var _coin_s: float = -100.0  # real second a coin last played
var _once_said: Dictionary = {}  # "tag:sound" -> group, for sounds that play once until the group changes
var _turn_event: String = ""  # the event that has the turn now (or had it last)
var _sting_last: Dictionary = {}  # sting name -> real second it last played
var _tunes_hush: bool = false  # [tunes] a song (or the quiet between songs) owns the music
var _loading_music_muted := false
## [v6sound] Game seconds (follows the time scale): the per-sound gap gate and the sound log.
var game_t: float = 0.0
var _last_play: Dictionary = {}  # sound -> game_t of its last play
var _last_take: Dictionary = {}  # [v9s] sound -> index of the take it played last
var _rep: Dictionary = {}  # [v9s] key -> [game_t of its last play, repeats in the run]
var _ladder_root: int = 0  # [v9s] semitones the current scoop ladder starts on
var _planet_id: String = "verdance"  # the planet itself (its theme may be another planet's)
var sound_log: Node  # audio/sound_log.gd, only with --sound-log
var _pile_players: Array[AudioStreamPlayer] = []  # junk sounds only: they never cut another sound off
var _pile_last_s: float = -100.0  # game_t of the last junk sound, for the softening run
var _pile_run: int = 0
var _scoop_step: int = 0  # the combo step of the scoop's last ladder call


## What make_early() built, until _ready() takes it.
static var _early: Dictionary = {}


## The synthesised sounds (over a second of maths, ten on a slow laptop), made on a worker by
## autoload/FirstPicture.gd while the window shows its first picture. No autoload exists then:
## nothing here may ask one. Without this call _ready() makes the same sounds itself.
static func make_early() -> void:
	_early = MadeSounds.group("start")
	if _early.is_empty():
		_early = _make_start()
	# The recorded effects too: held here, _load_recorded() finds them in memory.
	var files: Array = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sound_files.json"))
	for takes: Array in (data["sounds"] as Dictionary).values():
		for file: String in takes:
			if ResourceLoader.exists("res://audio/sfx/" + file):
				files.append(load("res://audio/sfx/" + file))
	_early["files"] = files


static func _make_start() -> Dictionary:
	var a: Node = (load("res://autoload/Audio.gd") as GDScript).new()
	var rng: RandomNumberGenerator = a.get("_rng")
	rng.seed = 1234
	a.call("_generate_all")
	var out: Dictionary = {"sounds": a.get("_sounds"), "loops": a.get("_loops"), "rng": rng.state, "music": _music_set()}
	a.free()
	return out


static func _music_set() -> Dictionary:
	var out: Dictionary = MusicSynth.build_all()
	out.merge(PlanetSynth.build("groove", out))  # [sound] Verdance's upbeat tracks
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	if _early.is_empty():
		_rng.seed = 1234
		_generate_all()
	else:
		_sounds = _early["sounds"]
		_loops = _early["loops"]
		_rng.state = _early["rng"]
	_load_recorded()
	# The same takes under names of their own, so bus_of gives them their own slider. Not in
	# _generate_all(): what that makes is shipped as a file (audio/made_sounds.gd).
	_sounds["speech"] = _sounds["blip"]
	_sounds["robot_hello"] = _sounds["robot_start"]
	for i: int in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	for i: int in maxi(1, int(_pile_cfg("voices", 6.0))):
		var p := AudioStreamPlayer.new()
		p.name = "Junk%d" % i
		p.bus = "SFX"
		add_child(p)
		_pile_players.append(p)
	EventBus.junk_scooped.connect(_on_junk_scooped)
	var music_samples: Dictionary = _early.get("music", {})
	if music_samples.is_empty():
		music_samples = _music_set()
	_early = {}
	_music_samples = music_samples
	_music_voices = MusicVoices.new()
	_music_voices.name = "MusicVoices"
	add_child(_music_voices)
	_music_voices.call("setup", music_samples, "Music", 56)  # [sound] 56: room for the restoration bloom
	_music = MusicDirector.new(music_samples, _music_voices)
	_music.set("sting_bus", "Jingles")  # [v10snd]
	_music.set("sting_gain", db_to_linear(float(SoundCfg.cfg().get("sting_db", 0.0))))  # data/sound.json sting_db
	_music_last_us = Time.get_ticks_usec()
	_ambience = AmbienceBeds.new()
	_ambience.name = "Ambience"
	add_child(_ambience)
	var tunes: Node = TunesDirector.new()  # [tunes] the owner's songs (systems/tunes.gd)
	tunes.name = "TunesDirector"
	add_child(tunes)
	apply_volumes()
	for a: String in OS.get_cmdline_user_args():  # [v6sound] dev: --sound-log[=file]
		if a == "--sound-log" or a.begins_with("--sound-log="):
			sound_log = (load("res://audio/sound_log.gd") as GDScript).new()
			sound_log.name = "SoundLog"
			sound_log.set("out_path", a.substr(12) if a.begins_with("--sound-log=") else "")
			add_child(sound_log)
		if a == "--audio-capture" or a.begins_with("--audio-capture="):  # [v8snd] dev: record the mix
			var cap: Node = (load("res://audio/audio_capture.gd") as GDScript).new()
			cap.name = "AudioCapture"
			cap.set("out_dir", a.substr(16) if a.begins_with("--audio-capture=") else "")
			add_child.call_deferred(cap)  # deferred: the Songs bus is added by the TunesDirector


func _exit_tree() -> void:
	StorySfx.finish_pending()  # [health] an unwaited WorkerThreadPool task crashes the engine at exit
	BuildBudget.finish_pending()  # [leftovers] quitting while a district builds
	# [health] Players stopped on exit only hand their playbacks to the mixer thread for deletion;
	# give it a few mix steps so playbacks and streams aren't leaked at quit. Autoloads exit after
	# the scene, so this runs once, at quit, after every scene player has stopped.
	OS.delay_msec(150)


func _setup_buses() -> void:
	# [v6sound] One bus per slider: Music (and Songs, audio/tunes_director.gd), Ambience, SFX, UI.
	# [v10snd] Jingles: the reward sounds (fanfare, chime, upgrade and level-up stingers), their own slider.
	# Voices, Robots and Jukebox stand beside the SFX bus they came from, with the same small room.
	for bus_name: String in ["Music", "SFX", "Ambience", "UI", "Jingles", "Voices", "Robots", "Jukebox"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	# [sound] A safety limiter on Master: many SFX at once must never clip.
	if AudioServer.get_bus_effect_count(0) == 0:
		# [v8snd] Small-speaker guard first: a high-pass under the whole mix (data/sound.json
		# "master_highpass_hz", 0 = off). Laptop speakers can't play sub-bass and rattle on it.
		var hp_hz: float = float(SoundCfg.cfg().get("master_highpass_hz", 60.0))
		if hp_hz > 0.0:
			var mhp := AudioEffectHighPassFilter.new()
			mhp.cutoff_hz = hp_hz
			mhp.resonance = 0.5
			AudioServer.add_bus_effect(0, mhp)
		# Mono sound (Settings.mono_audio): no difference left between the ears. Before the limiter,
		# so that still has the last word. apply_volumes() turns it on.
		var mono := AudioEffectStereoEnhance.new()
		mono.pan_pullout = 0.0
		AudioServer.add_bus_effect(0, mono)
		var mlim := AudioEffectHardLimiter.new()
		mlim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, mlim)
	for bus_name: String in ["SFX", "Voices", "Robots", "Jukebox"]:
		var sfx: int = AudioServer.get_bus_index(bus_name)
		if AudioServer.get_bus_effect_count(sfx) == 0:
			var rev := AudioEffectReverb.new()
			rev.room_size = 0.25
			rev.wet = 0.08
			AudioServer.add_bus_effect(sfx, rev)
	var jin: int = AudioServer.get_bus_index("Jingles")
	if AudioServer.get_bus_effect_count(jin) == 0:  # the same small room as the SFX
		var jrev := AudioEffectReverb.new()
		jrev.room_size = 0.25
		jrev.wet = 0.08
		AudioServer.add_bus_effect(jin, jrev)
	# Music: gentle tone filter (mood-driven), a roomy reverb, and a safety limiter.
	var mus: int = AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mus) == 0:
		_music_lpf = AudioEffectLowPassFilter.new()
		_music_lpf.cutoff_hz = 6500.0
		AudioServer.add_bus_effect(mus, _music_lpf)
		var mrev := AudioEffectReverb.new()
		mrev.room_size = 0.7
		mrev.damping = 0.6
		mrev.hipass = 0.15
		mrev.dry = 1.0
		mrev.wet = 0.22
		mrev.predelay_msec = 40.0
		AudioServer.add_bus_effect(mus, mrev)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(mus, lim)
	else:
		for i: int in AudioServer.get_bus_effect_count(mus):
			if AudioServer.get_bus_effect(mus, i) is AudioEffectLowPassFilter:
				_music_lpf = AudioServer.get_bus_effect(mus, i)


func apply_volumes() -> void:
	# [sound] A slider at 0 mutes its bus (linear_to_db(0) is -inf); the duck rides on top.
	# [v6sound] The sliders under Master, each with its own bus; trims and the duck are data/sound.json.
	_set_bus_level(0, 0.0 if _in_background and Settings.mute_unfocused else Settings.master_volume, 0.0)
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectStereoEnhance and AudioServer.is_bus_effect_enabled(0, i) != Settings.mono_audio:
			AudioServer.set_bus_effect_enabled(0, i, Settings.mono_audio)
	_set_bus_level(AudioServer.get_bus_index("SFX"), Settings.sfx_volume, SoundCfg.bus_trim_db("SFX"))
	_set_bus_level(AudioServer.get_bus_index("Voices"), Settings.voice_volume, SoundCfg.bus_trim_db("Voices"))
	_set_bus_level(AudioServer.get_bus_index("Robots"), Settings.robot_volume, SoundCfg.bus_trim_db("Robots"))
	_set_bus_level(AudioServer.get_bus_index("UI"), Settings.ui_volume, SoundCfg.bus_trim_db("UI"))
	_set_bus_level(AudioServer.get_bus_index("Jingles"), Settings.jingle_volume, SoundCfg.bus_trim_db("Jingles"))
	_set_bus_level(AudioServer.get_bus_index("Jukebox"), Settings.music_volume, SoundCfg.bus_trim_db("Jukebox"))
	var music_open: float = 0.0 if _loading_music_muted else 1.0 - _hush
	var music_duck_db: float = SoundCfg.duck("music_db", DUCK_MUSIC_DB) * _duck
	_set_bus_level(AudioServer.get_bus_index("Music"), Settings.music_volume * music_open, SoundCfg.bus_trim_db("Music") + music_duck_db)
	_set_bus_level(AudioServer.get_bus_index("Songs"), Settings.songs_volume * music_open, SoundCfg.bus_trim_db("Songs") + music_duck_db)
	_set_bus_level(AudioServer.get_bus_index("Ambience"), Settings.ambience_volume,
		SoundCfg.bus_trim_db("Ambience") + SoundCfg.duck("ambience_db", DUCK_AMB_DB) * _duck)


## Another program's window is in front (Settings.mute_unfocused). Only the application's own focus
## counts: a window's is also lost to the game's own menus and pop-ups.
var _in_background: bool = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_set_background(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_set_background(false)


func _set_background(on: bool) -> void:
	if _in_background != on:
		_in_background = on
		apply_volumes()


func _set_bus_level(idx: int, linear: float, offset_db: float) -> void:
	if idx < 0:
		return
	var v: float = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.0001)
	AudioServer.set_bus_volume_db(idx, maxf(-80.0, linear_to_db(maxf(v, 0.0001))) + offset_db)


## [sound] Dips music (and the ambience bed) for `seconds`, e.g. while a WREN line types out.
## Overlapping calls extend the duck; it eases back in after.
## [O193] `owner` (e.g. the subtitle bar) may end its own duck early with end_duck(): a line that is
## cleared or replaced no longer keeps the music down for the rest of its old reading time.
func duck(seconds: float, owner: Object = null) -> void:
	if is_nan(seconds) or seconds <= 0.0:
		return
	var until: int = Time.get_ticks_usec() + int(minf(seconds, 30.0) * 1000000.0)
	_duck_until_us = maxi(_duck_until_us, until)
	if owner == null:
		_duck_anon_us = maxi(_duck_anon_us, until)
	else:
		_duck_by[owner.get_instance_id()] = maxi(int(_duck_by.get(owner.get_instance_id(), 0)), until)


## [O193] Ends `owner`'s duck now; other owners' ducks (and ownerless ones) keep their time. The
## gain eases back over release_s as usual.
func end_duck(owner: Object) -> void:
	if owner == null or not _duck_by.has(owner.get_instance_id()):
		return
	_duck_by.erase(owner.get_instance_id())
	var keep: int = _duck_anon_us
	for k: int in _duck_by:
		keep = maxi(keep, int(_duck_by[k]))
	_duck_until_us = mini(_duck_until_us, maxi(keep, Time.get_ticks_usec()))


func get_duck() -> float:
	return _duck


## A duck is scheduled before its gain starts moving. Also wait for the
## speech queue between consecutive lines, without treating toasts as speech.
func voice_busy() -> bool:
	if _duck > 0.01 or Time.get_ticks_usec() < _duck_until_us:
		return true
	return is_instance_valid(Subtitles.current) and Subtitles.current.blocks_music()


## [eggs2] Fades all background music out (over HUSH_FADE_S) until every owner has called
## unhush_music(). SFX and the ambience bed keep playing.
func hush_music(owner_id: String) -> void:
	_hush_by[owner_id] = true


func unhush_music(owner_id: String) -> void:
	_hush_by.erase(owner_id)


func is_music_hushed() -> bool:
	return not _hush_by.is_empty()


## 0 = normal music, 1 = fully faded out.
func get_hush() -> float:
	return _hush


## Eases the hush toward its target; _process calls it with real time (tests call it directly).
func step_hush(dt: float) -> void:
	var want: float = 1.0 if not _hush_by.is_empty() else 0.0
	if want != _hush:
		_hush = move_toward(_hush, want, dt / HUSH_FADE_S)
		apply_volumes()


# --- Playback -----------------------------------------------------------------

## A cue timed to a shot, on the same bus and slider as its usual sound.
func film_cue(sound: String, pitch: float, volume_db: float) -> void:
	play(sound, pitch, volume_db, 0.04, "film")


## One-shot players sounding for a film -> the Tween fading them out (null while they just play).
var _film_players: Dictionary = {}
const FILM_CUT_S: float = 0.25


## The film was skipped: its sounds end with it. A short fade, as a cut tail clicks. The tween is
## this autoload's own, so it runs on while the game is paused behind the numbers or a menu.
func stop_film_cues() -> void:
	for p: AudioStreamPlayer in _film_players.keys():
		if not p.playing:
			_film_players.erase(p)
		elif _film_players[p] == null:
			var tw := create_tween().set_ignore_time_scale()
			tw.tween_property(p, "volume_db", -60.0, FILM_CUT_S)
			tw.tween_callback(func() -> void:
				p.stop()
				_film_players.erase(p))
			_film_players[p] = tw


## The player takes a new sound: it is not the old film's any more.
func _claim_player(p: AudioStreamPlayer, film: bool) -> void:
	var tw: Tween = _film_players.get(p)
	if tw:
		tw.kill()
	_film_players.erase(p)
	if film:
		_film_players[p] = null
	var ending: Tween = _once_ends.get(p)
	if ending:
		ending.kill()
	_once_ends.erase(p)


## A recording that loops ("lake_lap") asked for as a single sound, a film's cue or a pump's stroke: by itself
## it would never stop. It is heard once through and fades at its end.
const ONCE_FADE_S: float = 1.5
var _once_ends: Dictionary = {}  # player -> the Tween that ends its loop


func _end_loop(p: AudioStreamPlayer) -> void:
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)  # the pause menu holds the sound as well
	tw.tween_interval(maxf(0.1, p.stream.get_length() / p.pitch_scale - ONCE_FADE_S))
	tw.tween_property(p, "volume_db", -60.0, ONCE_FADE_S)
	tw.tween_callback(func() -> void:
		p.stop()
		_once_ends.erase(p))
	_once_ends[p] = tw


static func _runs_on(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return stream is AudioStreamOggVorbis and (stream as AudioStreamOggVorbis).loop


## Where the sound now playing comes from (play_at), for its caption. INF: no place.
var _caption_at: Vector3 = Vector3.INF


## `tag` names where the sound comes from ("scoop", "lumi", "lights"...): data/sound.json can then
## trim, gap or mute "tag:sound" there without touching the same sound elsewhere.
func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0, jitter: float = 0.04, tag: String = "") -> void:
	_sync_world_pause()  # a screen that has just stopped the game: what it plays now is its own, not held with the world
	var key: String = sound if tag == "" else tag + ":" + sound
	_fetch(sound)
	var list: Array = _sounds.get(key, _sounds.get(sound, []))
	if list.is_empty():
		return
	if tag != "film" and film_quiet_now() and film_holds(sound):
		if sound_log:
			sound_log.call("dropped", key)
		return
	# Once until something changes (variety.once_until): the full-chest buzz says "full" one time;
	# it buzzed again on every try, 5.8 a minute in the opening walk, louder than any reward.
	var once: String = SoundCfg.once_until(sound, tag)
	if once != "":
		if _once_said.has(key):
			if sound_log:
				sound_log.call("dropped", key)
			return
		_once_said[key] = once
	# Now and then, not every time (variety.chance): Lumi's start/stop squeak.
	var chance: float = SoundCfg.chance(sound, tag)
	if chance < 1.0 and randf() > chance:
		if sound_log:
			sound_log.call("dropped", key)
		return
	if sound == "coin":  # one reward sound per moment: a coin takes the place of a step's ding (play_turn)
		_coin_s = Time.get_ticks_msec() * 0.001
		if str(_turn_wait.get("event", "")) == "chime":
			_turn_wait = {}
	var trim: float = SoundCfg.sound_db(sound, tag)
	if trim <= SoundCfg.OFF_DB:  # [v6sound] muted in data/sound.json
		if sound_log:
			sound_log.call("dropped", key)
		return
	# [v6sound] The same sound never sooner than its min_gap_s (data/sound.json), so nothing stacks.
	var gap: float = SoundCfg.min_gap(sound, tag)
	if gap > 0.0:
		if game_t - float(_last_play.get(key, -1000.0)) < gap:
			if sound_log:
				sound_log.call("dropped", key)
			return
		_last_play[key] = game_t
	# [v9s] Owner, 2026-11-13: "super annoying to hear the same bird chirp so many times over and
	# over". data/sound.json "variety": at most max_voices of one sound at once, the 2nd..nth play
	# within a short window comes softer (fast scooping is a patter, not a hammer), a pitch spread
	# floor, and never the same take twice running.
	var vcap: int = SoundCfg.max_voices(sound, tag)
	if vcap > 0 and _voices_of(list) >= vcap:
		if sound_log:
			sound_log.call("dropped", key)
		return
	volume_db -= _soften_db(key, SoundCfg.soften(sound, tag))
	jitter = maxf(jitter, SoundCfg.pitch_spread(sound, tag))
	var p: AudioStreamPlayer = _players[_free_player()]
	_next_player = (_next_player + 1) % _players.size()
	_claim_player(p, tag == "film" or film_plays)
	p.stream_paused = false
	p.stream = list[pick_take(key, list.size())]  # by tag: Lumi's own crunch must not make a robot's repeat itself
	p.pitch_scale = maxf(0.05, pitch * (1.0 + _rng.randf_range(-jitter, jitter)))
	p.volume_db = volume_db + trim + AreaSounds.gain_db(sound, tag)
	p.bus = SoundCfg.bus_of(sound, tag)  # UI sounds, voices, robots and animal calls have their own sliders
	p.play()
	if _runs_on(p.stream):
		_end_loop(p)
	if Settings.sound_captions:
		SoundCaptions.heard(sound, tag, _caption_at)
	if sound_log:
		sound_log.call("played", key, p.bus, p.volume_db, p.stream.get_length() / p.pitch_scale, str(p.stream.get_instance_id()), p.pitch_scale)


## The one-shot player to use, from _next_player on: a silent one, so no tail is cut (a cut tail
## clicks); with none, the next that the pause does not hold ([v8pause] a held sound resumes).
func _free_player() -> int:
	var spare: int = -1
	for i: int in _players.size():
		var k: int = (_next_player + i) % _players.size()
		if _players[k].stream_paused:
			continue
		if not _players[k].playing:
			_next_player = k
			return k
		if spare < 0:
			spare = k
	if spare >= 0:
		_next_player = spare
	return _next_player


## [v9s] Which take of a sound plays: random, never the same as last time (when it has more than one).
func pick_take(sound: String, n: int) -> int:
	if n <= 1:
		return 0
	var last: int = int(_last_take.get(sound, -1))
	var k: int = _rng.randi() % (n - 1 if last >= 0 and last < n else n)
	if last >= 0 and last < n and k >= last:
		k += 1
	_last_take[sound] = k
	return k


## [v9s] How many of these streams are sounding now in the one-shot pool.
func _voices_of(list: Array) -> int:
	var n: int = 0
	for p: AudioStreamPlayer in _players:
		if p.playing and not p.stream_paused and p.stream in list:
			n += 1
	return n


## [v9s] dB taken off a play that follows the last one of the same key within soft[0] seconds:
## soft[1] per repeat in the run, at most soft[2]. A pause longer than the window resets the run.
func _soften_db(key: String, soft: Array) -> float:
	if soft.size() < 3:
		return 0.0
	var r: Array = _rep.get(key, [-1000.0, 0])
	var n: int = int(r[1]) + 1 if game_t - float(r[0]) < float(soft[0]) else 0
	_rep[key] = [game_t, n]
	return minf(float(n) * float(soft[1]), float(soft[2]))


## [v9s] A one-shot at a place in the world: full level within near_m of the listener (the camera,
## else Lumi's spot is the caller's job), 6 dB softer per doubling of distance past it, and not
## played at all past far_m (0: no limit). For world events that also happen far away (a robot's
## hex coming clean, a hex levelling up): the player hears the near ones, not every one on the map.
func play_at(sound: String, at: Vector3, pitch: float = 1.0, volume_db: float = 0.0, jitter: float = 0.04,
		tag: String = "", near_m: float = 14.0, far_m: float = 0.0) -> void:
	var d: float = listener_distance(at)
	if far_m > 0.0 and d > far_m:
		return
	_caption_at = at
	play(sound, pitch, volume_db - 20.0 * log(maxf(d, near_m) / near_m) / log(10.0), jitter, tag)
	_caption_at = Vector3.INF


## A machine in the world (the bin, the auto baler, the recycler, a conveyor, an outpost): heard
## from where it stands. Full level within 12 m of the camera, softer with distance, silent past
## 60 m. They played at one level wherever Lumi was: a Haul Bug tipping bales at the home bin
## clunked and paid out in her ear on the far side of the planet. (Their camera shakes got the
## same rule on the calm track: full to 12 m, none from 30 m.)
func play_machine(sound: String, from: Node3D, pitch: float = 1.0, volume_db: float = 0.0, jitter: float = 0.04) -> void:
	if from == null or not from.is_inside_tree():
		play(sound, pitch, volume_db, jitter)
		return
	play_at(sound, from.global_position, pitch, volume_db, jitter, "", MACHINE_NEAR_M, MACHINE_FAR_M)


## The pitch of step `step` of the rising scale play_scale uses.
func scale_pitch(step: int) -> float:
	return pow(2.0, PENTATONIC[clampi(step, 0, PENTATONIC.size() - 1)] / 12.0)


## Distance from the listener (the current 3D camera) to a world point; 0 with no camera.
func listener_distance(at: Vector3) -> float:
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	return cam.global_position.distance_to(at) if cam else 0.0


## Plays a sound pitched up a pentatonic scale; step grows with combos.
func play_scale(sound: String, step: int, volume_db: float = 0.0) -> void:
	var s: int = PENTATONIC[clampi(step, 0, PENTATONIC.size() - 1)]
	play(sound, pow(2.0, s / 12.0), volume_db, 0.0)


## [first] A gentle combo ladder: steps climb one octave of the pentatonic scale, then hold there
## with a soft alternation so a long combo never gets shrill; high notes sit a little quieter.
func play_ladder(sound: String, step: int, volume_db: float = 0.0, tag: String = "") -> void:
	# [v9s] Each new combo starts the ladder on another root (data/sound.json variety.ladder_roots),
	# so a long scooping session is not the same arpeggio over and over.
	if step <= 0:
		var roots: Array = SoundCfg.ladder_roots()
		if roots.size() > 0:
			_ladder_root = int(roots[pick_take("ladder_root:" + sound, roots.size())])
	var s: int = ladder_semitones(step) + _ladder_root
	if tag == "scoop":
		_scoop_step = step
	play(sound, pow(2.0, s / 12.0), volume_db - 0.25 * float(s) / 2.0, 0.0, tag)


static func ladder_semitones(step: int) -> int:
	var up: Array[int] = [0, 2, 4, 7, 9, 12]
	if step < up.size():
		return up[maxi(step, 0)]
	return 12 if (step - up.size()) % 2 == 0 else 9


# --- Junk: what each material sounds like ------------------------------------------
# data/sound.json "junk" holds the numbers; audio/material_synth.gd the sounds.

## A piece of `material` coming loose or landing at `world_pos`. size 0 (a scrap) to 1 (a big
## piece): bigger is lower and a little louder. Call it once for each thing the player should
## hear; too many at once are dropped, so a whole heap letting go never turns into noise.
func pile(material: String, size: float, world_pos: Vector3) -> void:
	var s: float = _size01(size)
	var db: float = lerpf(_pile_cfg("small_db", -12.0), _pile_cfg("big_db", -7.0), s)
	_junk_at(material_sound(material), world_pos, lerpf(1.18, 0.82, s), db, "pile")


## A heap settling at `world_pos`: a soft shift, a rustle and small pieces ticking down.
func pile_slump(size: float, world_pos: Vector3) -> void:
	var s: float = _size01(size)
	var db: float = lerpf(_pile_cfg("slump_small_db", -13.0), _pile_cfg("slump_big_db", -6.0), s)
	_junk_at("pile_slump", world_pos, lerpf(1.15, 0.85, s), db, "pile")


## The sound of a material: a junk type id ("paper"), a material name ("cardboard") or an alias
## (data/sound.json junk.aliases). An unknown name sounds like plastic, the middle of the set.
func material_sound(material: String) -> String:
	var m: String = material.to_lower()
	var aliases: Variant = SoundCfg._d("junk").get("aliases")
	if aliases is Dictionary:
		m = str((aliases as Dictionary).get(m, m))
	return "mat_" + (m if Materials.MATERIALS.has(m) else "plastic")


## Junk sounds playing now.
func junk_voices() -> int:
	var n: int = 0
	for p: AudioStreamPlayer in _pile_players:
		if p.playing:
			n += 1
	return n


## Lumi's scoop: the piece reaching the chest sounds like what it is, a little higher as a combo
## builds (the ladder, narrowed so a can still sounds like a can).
func _on_junk_scooped(type_id: String, _world_pos: Vector3) -> void:
	var semis: float = float(ladder_semitones(_scoop_step)) * _pile_cfg("combo_pitch", 0.3)
	_junk_play(material_sound(type_id), pow(2.0, semis / 12.0), _pile_cfg("scoop_db", -7.0), "scoop")


func _junk_at(sound: String, at: Vector3, pitch: float, volume_db: float, tag: String) -> void:
	if not at.is_finite():
		return
	var d: float = listener_distance(at)
	var near: float = maxf(1.0, _pile_cfg("near_m", 12.0))
	if d > _pile_cfg("far_m", 36.0):
		return
	_junk_play(sound, pitch, volume_db - 20.0 * log(maxf(d, near) / near) / log(10.0), tag)


## One junk sound, on its own small pool. A full pool, too many of one sound or one too soon
## after itself: dropped, never cut off (a cut tail clicks). Sounds in quick succession come softer.
func _junk_play(sound: String, pitch: float, volume_db: float, tag: String) -> void:
	var list: Array = _sounds.get(sound, [])
	if list.is_empty() or _world_paused:
		return
	var key: String = tag + ":" + sound
	var trim: float = SoundCfg.sound_db(sound, tag)
	var free: AudioStreamPlayer = null
	var same: int = 0
	for p: AudioStreamPlayer in _pile_players:
		if not p.playing and not p.stream_paused:
			free = p
		elif p.stream in list:
			same += 1
	var most: int = int(_pile_cfg("slump_voices" if sound == "pile_slump" else "same_voices", 2.0))
	var gap: float = _pile_cfg("gap_s", 0.05)
	if free == null or same >= most or trim <= SoundCfg.OFF_DB or game_t - float(_last_play.get(key, -1000.0)) < gap:
		if sound_log:
			sound_log.call("dropped", key)
		return
	_last_play[key] = game_t
	_pile_run = _pile_run + 1 if game_t - _pile_last_s < _pile_cfg("run_window_s", 0.5) else 0
	_pile_last_s = game_t
	var soft: float = minf(float(_pile_run) * _pile_cfg("soften_db", 1.0), _pile_cfg("soften_max_db", 5.0))
	var jitter: float = _pile_cfg("pitch_spread", 0.07)
	var level: float = _pile_cfg("level_spread_db", 1.5)
	free.stream = list[pick_take(sound, list.size())]
	free.pitch_scale = maxf(0.05, pitch * (1.0 + _rng.randf_range(-jitter, jitter)))
	free.volume_db = volume_db + trim - soft + _rng.randf_range(-level, level)
	free.bus = SoundCfg.bus_of(sound)
	free.play()
	if sound_log:
		sound_log.call("played", key, free.bus, free.volume_db, free.stream.get_length() / free.pitch_scale, str(free.stream.get_instance_id()), free.pitch_scale)


static func _size01(size: float) -> float:
	return 0.5 if is_nan(size) else clampf(size, 0.0, 1.0)


static func _pile_cfg(key: String, fallback: float) -> float:
	return float(SoundCfg._d("junk").get(key, fallback))


## Continuous looping sound at `level` 0..1 (0 stops it). Cheap to call every frame; the
## player is created once per loop name. `pitch` follows the call.
func loop(sound: String, level: float, pitch: float = 1.0) -> void:
	var p: AudioStreamPlayer = _loop_players.get(sound)
	if level <= 0.001:
		if p and p.playing:
			p.stop()
		return
	if p == null:
		if not _loops.has(sound) and sound == "hover_spray":  # [sound] Lumi over water (Tidewell)
			var rng := RandomNumberGenerator.new()
			rng.seed = 2323
			_loops[sound] = _wav(AmbienceSynth.spray(rng), true)
		if AreaSounds.is_loop(sound) and not _recorded_loops.has(sound):
			var takes: Array = streams_of(sound)
			if not takes.is_empty():
				_recorded_loops[sound] = takes[0]
		if not _loops.has(sound) and not _recorded_loops.has(sound):
			return
		p = AudioStreamPlayer.new()
		p.bus = SoundCfg.bus_of(sound)
		p.name = "Loop_" + sound
		p.stream = _recorded_loops.get(sound, _loops.get(sound))
		add_child(p)
		_loop_players[sound] = p
	# A recorded loop is levelled in its file: level 1 plays it as it was mixed.
	AudioVol.set_db(p, linear_to_db(level) - (0.0 if _recorded_loops.has(sound) else 22.0))  # [qafix] crash fix: loops are re-levelled every frame
	# Each time a loop starts from silence it sits a little higher or lower (data/sound.json
	# variety.pitch_spread, e.g. "beam_hum": 0.06). Late in a game the scoop's hum starts ten times
	# a minute: the very same drone every time failed the repeat rule (one take, no pitch spread).
	var starting: bool = not p.playing and not holds(p)  # [v8pause] a paused loop stays paused
	if starting:
		var spread: float = SoundCfg.pitch_spread(sound)
		_loop_tune[sound] = 1.0 + randf_range(-spread, spread)
	p.pitch_scale = pitch * float(_loop_tune.get(sound, 1.0))
	if starting:
		p.play()


## [sound] The streams registered under `sound` (empty if none). Used by the ambience beds.
func streams_of(sound: String) -> Array:
	_fetch(sound)
	return _sounds.get(sound, [])


func override(sound: String, streams: Array) -> void:
	_fetched[sound] = true
	_sounds[sound] = streams


## Puts the recorded effects (data/sound_files.json, audio/sfx/) in place of the synthesized ones
## of the same name. A tag in keep_for keeps the synthesized sound, stored as "tag:sound".
func _load_recorded() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sound_files.json"))
	var keep: Dictionary = data.get("keep_for", {})
	for tag: String in keep:
		for sound: String in keep[tag]:
			_sounds["%s:%s" % [tag, sound]] = _sounds[sound]
	var files: Dictionary = data["sounds"]
	for sound: String in files:
		var takes: Array = []
		for file: String in files[sound]:
			var stream: AudioStream = load("res://audio/sfx/" + file)
			if stream == null:
				push_error("[audio] %s is missing: %s keeps its synthesized sound" % [file, sound])
			else:
				takes.append(stream)
		if not takes.is_empty():
			_sounds[sound] = takes
	for sound: String in data.get("loops", []):
		_register_recorded_loop(sound)


## A failed import leaves a synthesized take in place, or none for a recording-only loop.
func _register_recorded_loop(sound: String) -> void:
	var takes: Array = _sounds.get(sound, [])
	if takes.is_empty():
		return
	for stream: AudioStream in takes:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamWAV:
			var wav: AudioStreamWAV = stream
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_recorded_loops[sound] = takes[0]


func has_sound(sound: String) -> bool:
	return _sounds.has(sound) or AreaSounds.has(sound)


## An area's recorded sound (audio/area_sounds.gd) is loaded the first time it is asked for.
var _fetched: Dictionary = {}


func _fetch(sound: String) -> void:
	if _fetched.has(sound) or not AreaSounds.has(sound):
		return
	_fetched[sound] = true
	var takes: Array = AreaSounds.streams(sound)
	if not takes.is_empty():
		_sounds[sound] = takes


# --- Music --------------------------------------------------------------------

## 0 = sparse and melancholy (pad, air, a few notes); rising adds bass, fuller melody, bells,
## then a brushed shaker (> ~0.55) and a soft kick (> ~0.75). Layers fade over ~4 s.
func set_music_intensity(x: float) -> void:
	if _music:
		_music.call("set_intensity", x)


## "explore" (default), "night", "base", "cinematic", "menu". The mix crossfades over ~4 s;
## harmony and tempo switch on the next bar line.
func set_music_mood(mood: String) -> void:
	if _music:
		if mood == "homecoming":
			_ensure_instruments("homecoming")  # [sound] the ending's choir
		_music.call("set_mood", mood)


func get_music_mood() -> String:
	return str(_music.get("mood")) if _music else ""


# --- Planets [sound] ----------------------------------------------------------

## Planet theme for music and ambience: "verdance" (default), "ochre", "tidewell", "rime",
## "anvil". Unknown ids are ignored (returns false). The first call for a planet synthesizes its
## instruments and ambience (~0.1-0.3 s), so call it while the planet loads.
func set_planet_theme(id: String) -> bool:
	# [v6sound] A planet may borrow another planet's score (data/sound.json planets.<id>.theme);
	# its songs, rules and ambience are still its own.
	var theme: String = id if PlanetThemes.has(id) else SoundCfg.theme_of(id)
	if not PlanetThemes.has(theme):
		return false
	_planet_id = id
	_theme_world = theme
	if _hold_id == "":
		_apply_theme(theme, _resto_world)
	return true


## [v6sound] The planet the player is on (songs, music rules and ambience are looked up by it).
func get_planet_id() -> String:
	return _planet_id


func get_planet_theme() -> String:
	return str(_music.get("theme")) if _music else _theme_world


## How restored the current planet is, 0..1: the theme blooms fuller and warmer, and the ambience
## swaps wind and groans for birds, insects and water. MusicHooks feeds this from the planet.
func set_restoration(x: float) -> void:
	if DevHooks.has("restoration"):
		x = DevHooks.get_f("restoration", 0.0)
	if is_nan(x):
		return
	_resto_world = clampf(x, 0.0, 1.0)
	if _hold_id == "":
		_apply_resto(_resto_world)


func get_restoration() -> float:
	return float(_music.get("restoration")) if _music else _resto_world


## For the radio: plays planet theme `id` at `restoration` until release_theme(), whatever the
## planet sets meanwhile (that is remembered and restored on release). Unknown ids are ignored.
func hold_theme(id: String, restoration: float = 1.0) -> bool:
	if not PlanetThemes.has(id) or is_nan(restoration):
		return false
	_hold_id = id
	_hold_resto = clampf(restoration, 0.0, 1.0)
	_apply_theme(id, _hold_resto)
	return true


func release_theme() -> void:
	if _hold_id == "":
		return
	_hold_id = ""
	_apply_theme(_theme_world, _resto_world)


## The world has exited. Fade out its ambient bed while the next scene chooses its planet.
func fade_planet_ambience() -> void:
	if _ambience:
		_ambience.call("set_planet", "")


## Busy play (cleaning, building) nudges the score toward its upbeat tracks. MusicHooks calls it.
func music_activity(amount: float) -> void:
	if _music:
		_music.call("pulse_activity", amount)


## For the radio: loops composed track `id` (see music_track_ids()) with no gaps until
## stop_track(). Unknown ids are ignored (returns false).
func play_track(id: String) -> bool:
	if _music == null or not MusicTracks.TRACKS.has(id):
		return false
	var planet: String = str(MusicTracks.TRACKS[id]["planet"])
	_ensure_instruments(planet if planet != "" else "homecoming")
	return bool(_music.call("play_track", id))


func stop_track() -> void:
	if _music:
		_music.call("stop_track")


## [camp] For songs played outside the score (recorded song files, the radio's library): true
## silences the mood score and its stingers at once; false fades the score back in from silence.
## Composed radio tracks (play_track) cut the score by themselves.
func mute_score(on: bool) -> void:
	if _music:
		_music.call("set_muted", on)


func is_score_muted() -> bool:
	return bool(_music.get("muted")) if _music else false


## The composed track playing now ("" for a generative piece or a silence gap).
func get_music_track() -> String:
	return "" if _music == null or bool(_music.call("in_gap")) else str(_music.call("current_track"))


## Composed track ids, all or for one planet ("verdance", "ochre", ...; "" = all).
func music_track_ids(planet: String = "") -> Array[String]:
	var out: Array[String] = []
	for id: String in MusicTracks.TRACKS:
		if planet == "" or str(MusicTracks.TRACKS[id]["planet"]) == planet:
			out.append(id)
	return out


## The display title of a track (English data; tr() it at display time). "" if unknown.
func music_track_title(id: String) -> String:
	return str(MusicTracks.TRACKS[id]["title"]) if MusicTracks.TRACKS.has(id) else ""


func planet_theme_ids() -> Array[String]:
	return PlanetThemes.IDS.duplicate()


func _apply_theme(id: String, resto: float) -> void:
	if _music == null:
		return
	_ensure_instruments(id)
	_music.call("set_theme", id)
	if _ambience:
		_ambience.call("set_planet", _planet_id if _hold_id == "" else id)
	_apply_resto(resto)


## [O051] Main thread, at the start of a world build: what the worker needs to synthesise planet
## `id`'s instruments and ambience bed (copies, so the task never reads live state). Run the
## returned callable on a worker (BuildBudget.add_task), then pass `out` to adopt_planet_sound().
## A first arrival on Tidewell or Anvil made these on the main thread in one 0.4 s loader frame.
func planet_sound_work(id: String, out: Dictionary) -> Callable:
	var theme: String = id if PlanetThemes.has(id) else SoundCfg.theme_of(id)
	var have: Dictionary = {}
	for n: String in _music_samples:
		have[n] = true
	var b: Dictionary = AmbienceBeds.bed(id).duplicate(true) if id != "" else {}
	var have_loops: Dictionary = {}
	for lid: String in AmbienceBeds._loop_cache:
		have_loops[lid] = true
	var have_shots: Dictionary = {}
	for snd: String in AmbienceBeds._shot_cache:
		have_shots[snd] = true
	out["theme"] = theme
	return func() -> void:
		out["inst"] = PlanetSynth.build(theme, have) if PlanetThemes.has(theme) else {}
		out["bed"] = AmbienceBeds.synth_bed(b, have_loops, have_shots)


func adopt_planet_sound(out: Dictionary) -> void:
	var extra: Dictionary = {}
	var inst: Dictionary = out.get("inst", {})
	for n: String in inst:
		if not _music_samples.has(n):
			extra[n] = inst[n]
	if not extra.is_empty():
		_music_samples.merge(extra)
		if _music_voices:
			_music_voices.call("add_samples", extra)
	AmbienceBeds.adopt(out.get("bed", {}))


## Builds instrument group `group` (a planet id, "groove" or "homecoming") if any is missing.
func _ensure_instruments(group: String) -> void:
	for n: String in PlanetSynth.NEEDS.get(group, []):
		if not _music_samples.has(n):
			var extra: Dictionary = PlanetSynth.build(group, _music_samples)
			_music_samples.merge(extra)
			if _music_voices:
				_music_voices.call("add_samples", extra)
			return


func _apply_resto(x: float) -> void:
	if _music:
		_music.call("set_restoration", x)
	if _ambience:
		_ambience.call("set_restoration", x)


## [tunes] The song director (audio/tunes_director.gd) hushes the synth score while a song plays
## or the shuffle owns the quiet between songs. Stingers still play in the gaps.
func tunes_hush(on: bool) -> void:
	_tunes_hush = on


func is_tunes_hushed() -> bool:
	return _tunes_hush


func get_music_intensity() -> float:
	return float(_music.get("intensity")) if _music else 0.0


## Whether the score can play a stinger now: not while a song has the music, nor in a hush.
func can_sting() -> bool:
	return not (is_music_hushed() or (_tunes_hush and Tunes.heard()))


## Short musical stinger built from the current chord: "upgrade", "hex_clean", "first_sprout",
## "robot_built", "level_up". Routed to the Jingles bus ([v10snd]; was Music).
func music_sting(sting_name: String) -> void:
	if not can_sting():
		return
	var what: Dictionary = {"sting": sting_name}
	if sound_log:
		what["from"] = sound_log.call("_caller")
	if not _turn_ask(sting_name, Time.get_ticks_msec() * 0.001, what):
		if sound_log:
			sound_log.call("dropped", "sting:" + sting_name)


## Something a once-only sound waits on has changed (variety.once_until): it may play again.
func reset_once(group: String) -> void:
	for k: String in _once_said.keys():
		if str(_once_said[k]) == group:
			_once_said.erase(k)


## A reward one-shot (a fanfare, a chime) that takes its turn with the score's stingers
## (data/sound.json sting_turns, where its name has a rank): a milestone's fanfare or a goal's
## chime never lands on a stinger, nor a stinger on it.
## `event`: the name it takes its turn under (its rank), when that is not the sound's own name.
func play_turn(sound: String, pitch: float = 1.0, volume_db: float = 0.0, event: String = "") -> void:
	var ev: String = event if event != "" else sound
	if ev == "chime" and Time.get_ticks_msec() * 0.001 - _coin_s < float(SoundCfg._d("sting_turns").get("coin_first_s", 0.0)):
		if sound_log:
			sound_log.call("dropped", sound)
		return  # a coin has just played for this moment: one reward sound, not two
	var what: Dictionary = {"sound": sound, "pitch": pitch, "db": volume_db}
	if sound_log:
		what["from"] = sound_log.call("_caller")  # the line that asked: it plays later, from _process
	if not _turn_ask(event if event != "" else sound, Time.get_ticks_msec() * 0.001, what):
		if sound_log:
			sound_log.call("dropped", sound)


## play_turn for a place in the world: softer with distance like play_at (full within near_m of
## the camera, nothing past far_m), measured when it is asked.
func play_turn_at(sound: String, at: Vector3, pitch: float = 1.0, volume_db: float = 0.0, near_m: float = 14.0, far_m: float = 0.0, event: String = "") -> void:
	var d: float = listener_distance(at)
	if far_m > 0.0 and d > far_m:
		return
	play_turn(sound, pitch, volume_db - 20.0 * log(maxf(d, near_m) / near_m) / log(10.0), event)


## Crews keep working during flights and memories. While HubHop or Cine
## reserves the subtitle bar, keep their reward sounds out of the scene
## too. WREN's blips, the engines and the world's ambience stay.
func film_quiet_now() -> bool:
	return VerdanceEnding.playing or Subtitles.film_holds_toasts


func film_holds(sound: String) -> bool:
	var q: Dictionary = SoundCfg._d("film_quiet")
	return (q.get("buses", []) as Array).has(SoundCfg.bus_of(sound)) or (q.get("sounds", []) as Array).has(sound)


func _film_holds_turn(what: Dictionary) -> bool:
	if not film_quiet_now():
		return false
	if what.has("sting"):
		return not (SoundCfg._d("film_quiet").get("stings_ok", []) as Array).has(what["sting"])
	return film_holds(str(what.get("sound", "")))


## One musical event at a time. Stingers and turn-taking rewards ask here; what is asked is kept
## for a moment and played from _process (_turn_due):
##  - the same name again within its own gap (sting_gap_s) is dropped: seven upgrades bought in a
##    row played seven stingers on top of each other;
##  - asks made in the same moment (TURN_COLLECT_S) become one: the one ranked highest in
##    sting_turns.rank (a hex-clean stinger and the first hex's fanfare come from one event);
##  - after an event has played, the next waits until gap_s has passed. An ask in that time is kept
##    only if it ranks higher than what is already waiting, and plays when the turn ends: a base's
##    wake is heard a moment late, never on top of the arrival motif and never lost to a chime.
## Measured on the travel walk: a wake just after landing had the motif, a hex-clean stinger, a
## fanfare and the wake's stinger inside eight seconds.
const TURN_COLLECT_S: float = 0.12
func _turn_ask(event: String, now_s: float, what: Dictionary) -> bool:
	if _film_holds_turn(what) or now_s - float(_sting_last.get(event, -100.0)) < SoundCfg.sting_gap(event):
		return false
	var rank: Array = SoundCfg._d("sting_turns").get("rank", [])
	# While an event has its turn, only a bigger moment waits for the turn's end. A smaller or equal
	# one is dropped: a step's ding or a hex-clean stinger four seconds late belongs to nothing.
	if now_s < _turn_free_s and rank.find(event) <= rank.find(_turn_event):
		return false
	if not _turn_wait.is_empty():
		if rank.find(event) <= rank.find(str(_turn_wait["event"])):
			return false
		what["asked_s"] = float(_turn_wait["asked_s"])  # the collect window does not start over
	else:
		what["asked_s"] = now_s
	what["event"] = event
	what["t0"] = now_s
	_turn_wait = what
	return true


## A moment with a sound of its own that must land on its picture (the workbench coming alive
## with its lamp): plays at once and takes the turn, so nothing smaller sounds on top of it or
## straight after it. What was waiting is dropped unless it is a bigger moment.
func play_turn_now(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var now_s: float = Time.get_ticks_msec() * 0.001
	if now_s - float(_sting_last.get(sound, -100.0)) < SoundCfg.sting_gap(sound):
		return  # asked twice for one moment (two hooks on the same beat): once is enough
	var rank: Array = SoundCfg._d("sting_turns").get("rank", [])
	if not _turn_wait.is_empty() and rank.find(str(_turn_wait["event"])) <= rank.find(sound):
		if sound_log:
			sound_log.call("dropped", str(_turn_wait.get("sound", "sting:" + str(_turn_wait.get("sting", "")))))
		_turn_wait = {}
	_sting_last[sound] = now_s
	_turn_event = sound
	_turn_free_s = now_s + float(SoundCfg._d("sting_turns").get("gap_s", 0.0))
	play(sound, pitch, volume_db)


## The event to play now ({} when none): the waiting one, once the collect moment is over and the
## last event's turn has ended.
func _turn_due(now_s: float) -> Dictionary:
	# A reward queued just before boarding must not play over lift-off
	# or take the arrival cue's turn when a short flight is skipped.
	if not _turn_wait.is_empty() and _film_holds_turn(_turn_wait):
		_turn_wait = {}
	if _turn_wait.is_empty() or now_s < float(_turn_wait["asked_s"]) + TURN_COLLECT_S or now_s < _turn_free_s:
		return {}
	var out: Dictionary = _turn_wait
	_turn_wait = {}
	out["waited_s"] = now_s - float(out.get("t0", now_s))
	_turn_event = str(out["event"])
	_sting_last[str(out["event"])] = now_s
	_turn_free_s = now_s + float(SoundCfg._d("sting_turns").get("gap_s", 0.0))
	return out


func _turn_play(now_s: float) -> void:
	var ev: Dictionary = _turn_due(now_s)
	if ev.is_empty():
		return
	if sound_log:
		sound_log.set("from_override", str(ev.get("from", "")))  # the asking line, not this one
		# How long it waited for its turn (0.12 s is the collect moment alone).
		print("[turn] %.1f s  %s waited %.2f s (%s)" % [game_t, str(ev["event"]), float(ev.get("waited_s", 0.0)), str(ev.get("from", ""))])
	if ev.has("sting"):
		if _music and not is_music_hushed():
			_music.call("sting", str(ev["sting"]))
			if sound_log:
				sound_log.call("played", "sting:" + str(ev["sting"]), "Jingles", 0.0, 2.0)
	else:
		play(str(ev["sound"]), float(ev["pitch"]), float(ev["db"]))
	if sound_log:
		sound_log.set("from_override", "")


func _process(delta: float) -> void:
	_sync_world_pause()  # [v8pause]
	# A focus notice that never came must not leave the game silent.
	if _in_background and DisplayServer.get_name() != "headless" and DisplayServer.window_is_focused():
		_set_background(false)
	var loading := Loader.busy()
	if _loading_music_muted != loading:
		_loading_music_muted = loading
		apply_volumes()  # silence both the synth's existing tails and the CD player
		# The world is left, or another one stands: what kept a loop up (the sled's motor, a boat's engine) is gone
		# and can't switch it off. In a world that goes on it is asked for again in the next frame.
		for p: AudioStreamPlayer in _loop_players.values():
			p.stop()
	if _world_paused:
		game_t += delta  # a menu's sounds have their gaps too: with the clock still, each was heard only once
		_music_last_us = Time.get_ticks_usec()
		return
	_turn_play(Time.get_ticks_msec() * 0.001)
	game_t += delta
	if not _music:
		return
	# Real time, so Engine.time_scale (autoplay) never changes the tempo.
	var now: int = Time.get_ticks_usec()
	var dt: float = (now - _music_last_us) / 1000000.0
	_music_last_us = now
	step_hush(dt)  # [eggs2]
	_music.set("enabled", music_enabled and not _tunes_hush and not loading)  # [tunes]
	_music.call("update", dt)
	if _music_lpf:
		_music_lpf.cutoff_hz = float(_music.get("lpf_cutoff"))
	# [sound] Voice ducking: ease toward the target, touching the buses only while it moves.
	var want: float = 1.0 if now < _duck_until_us else 0.0
	if want != _duck:
		_duck = move_toward(_duck, want, dt / maxf(0.01, SoundCfg.duck("attack_s", DUCK_ATTACK_S) if want > _duck else SoundCfg.duck("release_s", DUCK_RELEASE_S)))
		apply_volumes()


# --- [v8pause] Pause: the world goes quiet ------------------------------------------
## Owner item 78: "when i pause there is still sound coming out of game for the animation". This
## autoload (and the ambience beds, the rocket...) runs with PROCESS_MODE_ALWAYS, so Godot's own
## pause never paused its players: one-shots rang out, the beam hum and the ambience beds and
## their birds kept going, and a story cinematic's pause (StoryPause: Engine.time_scale = 0, the
## tree is not paused) paused no sound at all. Now, while the tree is paused or a hold is set
## (hold_world), every playing player on a world bus (anything but PAUSE_KEEP_BUSES) anywhere in
## the tree is stream-paused, and resumes where it was on unpause. Players that start while paused
## (menu feedback) play. Music and songs hold their playhead, too.
const PAUSE_KEEP_BUSES: Array[String] = ["UI"]
var _world_holds: Dictionary = {}  # owner id -> true
## [v11film] True while the opening film is watched again: the game is stopped (tree paused) so
## nothing in the world can change, but the film's own sounds must play.
var film_plays: bool = false:
	set(v):
		film_plays = v
		_sync_world_pause()
var _world_paused: bool = false
var _held: Array[WeakRef] = []


## Holds the world's sound paused for `owner_id` (StoryPause) until released.
func hold_world(owner_id: String, on: bool) -> void:
	if on:
		_world_holds[owner_id] = true
	else:
		_world_holds.erase(owner_id)
	_sync_world_pause()


func is_world_paused() -> bool:
	return _world_paused


## True when `p` is a world player kept quiet by the pause: callers must not play() it then.
func holds(p: Node) -> bool:
	return _world_paused and not str(p.get("bus")) in PAUSE_KEEP_BUSES


func _sync_world_pause() -> void:
	var want: bool = (is_inside_tree() and get_tree().paused and not film_plays) or not _world_holds.is_empty()
	if want == _world_paused:
		return
	_world_paused = want
	if want:
		_held.clear()
		for p: Node in world_players(get_tree().root):
			if bool(p.get("playing")) and not bool(p.get("stream_paused")):
				p.set("stream_paused", true)
				_held.append(weakref(p))
	else:
		for w: WeakRef in _held:
			var p: Node = w.get_ref() as Node
			if p != null and is_instance_valid(p):
				p.set("stream_paused", false)
		_held.clear()


## Every AudioStreamPlayer / 2D / 3D under `root` on a world bus (all except UI).
static func world_players(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if (n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D) and not str(n.get("bus")) in PAUSE_KEEP_BUSES:
			out.append(n)
		stack.append_array(n.get_children())
	return out


# --- Synthesis ----------------------------------------------------------------

func _wav(samples: PackedFloat32Array, loop_: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop_:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## [uisnd] Struck-object synthesis for the interface and reward sounds (they were sine and FM
## beeps, which read as "techy"): a few partials, each with its own decay (modal synthesis), a
## short band-passed noise burst for the contact of a key, a fingertip or a felt mallet, and a
## scale to a set peak. Cheap: a partial stops once it is 86 dB down, a burst once it is 80 dB down.
## partials: Vector3(frequency Hz, amplitude, decay per second). soft: the onset in seconds (a
## raised cosine: a felt mallet is a little slower than a hard key).
func _strike(b: PackedFloat32Array, at: float, partials: Array, soft: float = 0.001) -> void:
	var s0: int = int(at * RATE)
	var na: int = maxi(1, int(soft * RATE))
	for p: Vector3 in partials:
		if p.x <= 0.0 or p.x >= RATE * 0.45 or p.y <= 0.0:
			continue
		var w: float = TAU * p.x / RATE
		var k: float = exp(-p.z / RATE)
		var n: int = mini(b.size() - s0, int(log(p.y / 0.00005) / p.z * RATE) + 1)
		var n_on: int = mini(na, n)
		for j: int in n_on:  # the onset, exactly
			b[s0 + j] += sin(w * j) * p.y * pow(k, j) * (0.5 - 0.5 * cos(PI * float(j) / na))
		# then the same damped sine by its two-term recursion (no sin() per sample):
		# x[j] = 2 k cos(w) x[j-1] - k^2 x[j-2] for x[j] = A k^j sin(w j)
		var a1: float = 2.0 * k * cos(w)
		var a2: float = k * k
		var y2: float = sin(w * (n_on - 2)) * p.y * pow(k, n_on - 2)
		var y1: float = sin(w * (n_on - 1)) * p.y * pow(k, n_on - 1)
		for j: int in range(n_on, n):
			var y: float = a1 * y1 - a2 * y2
			b[s0 + j] += y
			y2 = y1
			y1 = y


## A band-passed noise burst (centre fc Hz, quality q, decay time constant tau s) added from `at`.
func _burst(b: PackedFloat32Array, at: float, fc: float, q: float, tau: float, gain: float, r: RandomNumberGenerator) -> void:
	var w0: float = TAU * minf(fc, RATE * 0.45) / RATE
	var alpha: float = sin(w0) / (2.0 * q)
	var c0: float = alpha / (1.0 + alpha)
	var d1: float = -2.0 * cos(w0) / (1.0 + alpha)
	var d2: float = (1.0 - alpha) / (1.0 + alpha)
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	var k: float = exp(-1.0 / (tau * RATE))
	var env: float = gain
	var rise: float = maxf(1.0, 0.0004 * RATE)
	var s0: int = int(at * RATE)
	var i: int = s0
	while i < b.size() and env > gain * 0.0001:
		var x: float = r.randf_range(-1.0, 1.0)
		var y: float = c0 * (x - x2) - d1 * y1 - d2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		b[i] += y * env * minf(float(i - s0) / rise, 1.0)
		env *= k
		i += 1


## Partials of one mallet note. marimba: a tuned bar (1, 3.93, 9.2); kalimba: a tine (1, a faint
## 2, 5.92); bell: a small soft bell (1, 2, 2.41, 3.01, 4.17). decay: the fundamental's, per
## second (the upper partials die faster, as on the real thing). r: a little detune per take.
func _mallet(kind: String, f: float, amp: float, decay: float, r: RandomNumberGenerator) -> Array:
	var ratios: Array = [1.0, 3.93, 9.2]
	var amps: Array = [1.0, 0.2, 0.04]
	var decs: Array = [1.0, 2.6, 6.0]
	if kind == "kalimba":
		ratios = [1.0, 2.0, 5.92]
		amps = [1.0, 0.08, 0.14]
		decs = [1.0, 1.8, 4.5]
	elif kind == "bell":
		ratios = [1.0, 2.0, 2.41, 3.01, 4.17]
		amps = [1.0, 0.3, 0.12, 0.1, 0.05]
		decs = [1.0, 1.5, 2.2, 2.8, 3.6]
	var out: Array = []
	for k: int in ratios.size():
		var det: float = 1.0 + r.randf_range(-0.004, 0.004) * (0.25 if k == 0 else 1.0)
		out.append(Vector3(f * float(ratios[k]) * det, amp * float(amps[k]), decay * float(decs[k])))
	return out


## Scales b so its peak is `peak_db` dBFS (every take of a sound lands at the same level), and
## fades the last `tail_s` seconds out (a raised cosine) so a ringing tail never stops short.
func _fit(b: PackedFloat32Array, peak_db: float, tail_s: float = 0.0) -> PackedFloat32Array:
	var nt: int = mini(int(tail_s * RATE), b.size())
	for i: int in nt:
		b[b.size() - nt + i] *= 0.5 + 0.5 * cos(PI * float(i) / nt)
	var pk: float = 0.0
	for v: float in b:
		pk = maxf(pk, absf(v))
	if pk > 0.0:
		var g: float = db_to_linear(peak_db) / pk
		for i: int in b.size():
			b[i] *= g
	return b


## Fades the first and last few ms to avoid clicks.
func _declick(b: PackedFloat32Array) -> PackedFloat32Array:
	@warning_ignore("integer_division")
	var n: int = mini(int(0.004 * RATE), b.size() / 2)
	for i: int in n:
		var g: float = float(i) / n
		b[i] *= g
		b[b.size() - 1 - i] *= g
	return b


func _add(sound: String, b: PackedFloat32Array) -> void:
	if not _sounds.has(sound):
		_sounds[sound] = []
	(_sounds[sound] as Array).append(_wav(_declick(b)))


func _generate_all() -> void:
	# Beam hum: the scoop's pull while the beam is busy, which is most of play. [polish] It was a
	# 110/220/331/662 Hz sine drone with a 6 Hz wobble, the most "techy" sound in the game and on for
	# minutes at a time. Now a soft rush of air drawn through a nozzle (noise in a slowly moving band
	# round 900 Hz) with a faint warm motor tone under it, no wobble. 2 s, the last 0.25 s crossfaded
	# into the start so the seam is not heard. Its own rng: the other sounds' draws are unchanged.
	var hr := RandomNumberGenerator.new()
	hr.seed = 7310
	var hn: int = 2 * RATE
	var hx: int = int(0.25 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(hn + hx)
	var lo: float = 0.0
	var bp: float = 0.0
	var hp_l: float = 0.0
	var hum_l1: float = 0.0
	var hum_l2: float = 0.0
	for i: int in raw.size():
		var t: float = float(i) / RATE
		# state-variable band-pass, centre gliding 750..1100 Hz at 0.5 Hz (whole cycles in 2 s)
		var fc: float = 920.0 + 170.0 * sin(TAU * 0.5 * t) + 60.0 * sin(TAU * 1.5 * t + 1.1)
		var fq: float = 2.0 * sin(PI * fc / RATE)
		var n: float = hr.randf_range(-1.0, 1.0)
		var hi: float = n - lo - 1.25 * bp
		bp += fq * hi
		lo += fq * bp
		hp_l += (bp - hp_l) * 0.02
		hum_l1 += ((bp - hp_l) - hum_l1) * 0.4  # two one-pole low-passes near 1.8 kHz: a rush, not a hiss
		hum_l2 += (hum_l1 - hum_l2) * 0.4
		var air: float = hum_l2 * 0.55
		var tone: float = sin(TAU * 220.0 * t + 0.4 * sin(TAU * 0.5 * t)) * 0.05 + sin(TAU * 440.0 * t) * 0.018
		raw[i] = (air + tone) * (0.9 + 0.1 * sin(TAU * 0.5 * t + 0.7))
	var hum := _buf(2.0)
	for i: int in hn:
		hum[i] = raw[i]
	for i: int in hx:
		var g: float = float(i) / hx
		hum[i] = raw[i] * g + raw[hn + i] * (1.0 - g)
	var hpk: float = 0.0
	for v: float in hum:
		hpk = maxf(hpk, absf(v))
	for i: int in hum.size():
		hum[i] *= 0.09 / maxf(hpk, 0.0001)  # A-weighted about 3.5 dB under the old drone (a rush in the 1-2 kHz band reads louder than a low hum)
	_loops["beam_hum"] = _wav(hum, true)
	# Clink: the scoop, a piece of junk landing in Lumi's chest (about 34 a minute, the most
	# frequent sound in the game). [polish] It was four takes of the same three sines (1, 2.76,
	# 5.4) ringing for 0.25 s: one "tink" over and over. Now ten small real things dropped into a
	# tin: a bolt, a nut, scrap tin, a bottle cap, a plastic bit, a wood chip, a glassy chip, a
	# dull lump, hard plastic, a washer. Each is a few inharmonic modes that die in 40-150 ms
	# (modal synthesis) under a tiny noise contact, most with a smaller bounce a few tens of ms
	# later that weighs the modes differently, and a faint short ring of the chest. Its own rng
	# (the old clink drew none).
	var ckr := RandomNumberGenerator.new()
	ckr.seed = 5120
	# [first mode Hz, mode ratios, mode amplitudes, decay per s of the first mode, contact Hz, contact gain, bounces]
	var kinds: Array = [
		[2350.0, [1.0, 2.76, 5.4], [1.0, 0.45, 0.2], 50.0, 5200.0, 0.35, 1],  # steel bolt
		[3100.0, [1.0, 2.61, 4.9], [1.0, 0.35, 0.12], 58.0, 6000.0, 0.3, 1],  # small nut
		[1450.0, [1.0, 1.59, 2.14, 2.65], [1.0, 0.7, 0.45, 0.3], 46.0, 4200.0, 0.3, 0],  # scrap of tin
		[1900.0, [1.0, 1.51, 2.37, 3.72], [1.0, 0.5, 0.3, 0.15], 55.0, 4800.0, 0.35, 1],  # bottle cap
		[880.0, [1.0, 2.31, 3.93], [1.0, 0.4, 0.2], 95.0, 2600.0, 0.5, 1],  # plastic bit
		[640.0, [1.0, 2.57, 4.12], [1.0, 0.35, 0.15], 130.0, 1900.0, 0.6, 0],  # wood chip
		[2700.0, [1.0, 2.32, 4.25], [1.0, 0.3, 0.1], 60.0, 5600.0, 0.3, 1],  # glassy chip
		[480.0, [1.0, 2.9], [1.0, 0.25], 165.0, 1500.0, 0.7, 0],  # dull lump (rubber, cloth)
		[1150.0, [1.0, 2.43, 3.6], [1.0, 0.5, 0.25], 80.0, 3400.0, 0.45, 1],  # hard plastic
		[2050.0, [1.0, 2.76, 5.4], [1.0, 0.4, 0.15], 52.0, 5000.0, 0.35, 0],  # washer
	]
	for c: int in kinds.size():
		var kd: Array = kinds[c]
		var b := _buf(0.18)
		var f0: float = float(kd[0]) * ckr.randf_range(0.93, 1.07)
		var ratios: Array = kd[1]
		var amps: Array = kd[2]
		for h: int in 1 + int(kd[6]):
			var at: float = 0.0045 + (0.0 if h == 0 else ckr.randf_range(0.03, 0.055))
			var g: float = 1.0 if h == 0 else ckr.randf_range(0.25, 0.4)
			_burst(b, at, float(kd[4]) * ckr.randf_range(0.9, 1.1), 1.1, 0.0012, float(kd[5]) * g, ckr)
			var modes: Array = []
			for k: int in ratios.size():
				var a: float = float(amps[k]) * g * (1.0 if h == 0 or k == 0 else ckr.randf_range(0.4, 1.4))
				modes.append(Vector3(f0 * float(ratios[k]) * ckr.randf_range(0.995, 1.005), a, float(kd[3]) * (1.0 + 0.7 * k)))
			_strike(b, at, modes, 0.0004)
		_strike(b, 0.0045, [Vector3(720.0, 0.06, 55.0), Vector3(1690.0, 0.04, 70.0)], 0.001)  # the chest
		# the dull, low ones (plastic, wood, the lump) peak a little higher so they are not lost
		_add("clink", _fit(b, -7.0 if c in [4, 5, 7] else -8.5, 0.03))
	# Crunch: a press bite with a short chassis ring and a grainy scrap tail.
	for v: int in 3:
		var b := _buf(0.45)
		var lp: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var thump: float = sin(TAU * (115.0 + 8.0 * v - 45.0 * t) * t) * exp(-t * 12.0) * 0.46
			var ring: float = sin(TAU * (355.0 + 47.0 * v) * t) * exp(-t * 19.0) * 0.14
			lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.29 + 0.08 * v)
			b[i] = thump + ring + lp * exp(-t * 7.0) * 0.30
		_add("crunch", b)
	# Steam hiss.
	for v: int in 3:
		var b := _buf(0.6)
		var lp: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			lp += (_rng.randf_range(-1.0, 1.0) - lp) * (0.55 + 0.1 * v)
			b[i] = lp * minf(t * 40.0, 1.0) * exp(-t * 5.0) * 0.35
		_add("steam", b)
	# Pop: a cube out of the hatch, a sprout. [polish] It was a sine sweeping 900 -> 220 Hz over
	# 0.12 s: a cartoon "bloop". Now a soft round pop: a low-mid body (300-420 Hz) that rings a few
	# cycles with a slight drop as it opens, a faint inharmonic second mode and a puff of air. Four
	# takes, its own rng (the old pop drew none).
	var ppr := RandomNumberGenerator.new()
	ppr.seed = 5124
	for v: int in 4:
		var b := _buf(0.12)
		var f: float = ppr.randf_range(300.0, 420.0)
		var m2: float = ppr.randf_range(2.2, 2.5)
		var dk: float = ppr.randf_range(42.0, 52.0)
		var ph: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var tt: float = maxf(0.0, t - 0.0045)  # after the 4 ms declick ramp
			ph += TAU * f * (1.0 + 0.18 * exp(-tt * 120.0)) / RATE
			var env: float = (0.5 - 0.5 * cos(PI * minf(tt / 0.0025, 1.0))) * exp(-tt * dk)
			b[i] = (sin(ph) + 0.18 * sin(ph * m2) * exp(-tt * 40.0)) * env
		_burst(b, 0.0045, ppr.randf_range(1400.0, 2200.0), 0.8, 0.006, 0.4, ppr)
		_add("pop", _fit(b, -6.0, 0.03))
	# Chime: hex flips clean, goals, achievements. A rising kalimba arpeggio: plucked tines with a
	# fingertip tick, a little detune per take ([uisnd] was four sine notes an octave higher,
	# ringing for 1.4 s).
	var chr := RandomNumberGenerator.new()
	chr.seed = 5101
	for root: float in [523.25, 587.33, 493.88]:
		var b := _buf(1.2)
		var ratios: Array[float] = [1.0, 1.26, 1.498, 2.0]
		for k: int in ratios.size():
			var at: float = 0.002 + k * 0.075 + chr.randf_range(0.0, 0.006)
			var f: float = root * ratios[k]
			_burst(b, at, f * 3.0, 1.2, 0.0015, 0.3, chr)
			_strike(b, at, _mallet("kalimba", f, 1.0 - 0.1 * k, 3.6, chr), 0.0015)
		_add("chime", _fit(b, -9.0, 0.25))
	# Coin: the scale's short rising readout, also used for other cash-ins. Two small metal taps a
	# fourth apart: a thin disc's inharmonic modes (1, 1.73, 2.33, 3.91) under a hard tick ([uisnd]
	# was a sine "bling").
	var cor := RandomNumberGenerator.new()
	cor.seed = 5102
	for f: float in [1976.0, 2093.0, 2217.4]:
		var b := _buf(0.22)
		for k: int in 2:
			var at: float = 0.003 + k * (0.05 + cor.randf_range(0.0, 0.008))
			var g: float = 1.0 if k == 0 else 0.85
			var f0: float = f * (1.0 if k == 0 else 1.335) * cor.randf_range(0.995, 1.005)
			_burst(b, at, 6000.0, 1.0, 0.0012, 0.2 * g, cor)
			_strike(b, at, [Vector3(f0, 0.6 * g, 12.0), Vector3(f0 * 1.73, 0.32 * g, 20.0),
				Vector3(f0 * 2.33, 0.2 * g, 30.0), Vector3(f0 * 3.91, 0.08 * g, 50.0)], 0.0004)
		_add("coin", _fit(b, -13.0, 0.06))
	# Click: UI and button presses. A soft key: a band-passed tick of noise and a tiny plastic body
	# (three inharmonic modes, 1.4-4 kHz, gone in a few ms) ([uisnd] was a sine under white noise).
	for _k: int in 3 * _buf(0.05).size():
		_rng.randf()  # the old clicks' noise draws: every sound built after this keeps its own
	var clr := RandomNumberGenerator.new()
	clr.seed = 5103
	for f: float in [1500.0, 1650.0, 1380.0, 1580.0]:
		var b := _buf(0.035)
		_burst(b, 0.003, 3200.0 * clr.randf_range(0.9, 1.1), 1.4, 0.0018, 0.75, clr)
		_strike(b, 0.003, [Vector3(f, 0.5, 250.0), Vector3(f * 1.62, 0.3, 380.0), Vector3(f * 2.47, 0.16, 520.0)], 0.0003)
		_add("click", _fit(b, -11.5))
	# Buy: a purchase. A warm wooden "tonk": a low marimba bar under a felt tap ([uisnd] was a
	# 125-160 Hz sine thump under white noise, 96% of it under 200 Hz, peaking near full scale).
	for _k: int in 3 * _buf(0.18).size():
		_rng.randf()  # the old buy's noise draws (see the click)
	var byr := RandomNumberGenerator.new()
	byr.seed = 5104
	for f: float in [392.0, 440.0, 349.23]:
		var b := _buf(0.18)
		_burst(b, 0.002, 1400.0, 0.9, 0.003, 0.5, byr)
		_strike(b, 0.002, _mallet("marimba", f, 1.0, 20.0, byr), 0.002)
		_add("buy", _fit(b, -10.0, 0.04))
	# Squeak: Lumi's treads starting or stopping. [polish] It was a 1.15-1.5 kHz sine with a 32 Hz
	# vibrato: a beep. Now a rubber tread's creak: stick-slip, an uneven train of tiny slips (75-160
	# a second, quicker in the middle) ringing two soft resonances of the tread and its frame, with
	# a breath of scuff. Each slip is a 0.8 ms half-sine, so nothing steps. Four takes, its own rng
	# (the old squeak drew none).
	var sqr := RandomNumberGenerator.new()
	sqr.seed = 5122
	for v: int in 4:
		var b := _buf(0.2)
		var len_s: float = sqr.randf_range(0.12, 0.17)
		var fr1: float = 2.0 * sin(PI * sqr.randf_range(650.0, 900.0) / RATE)
		var fr2: float = 2.0 * sin(PI * sqr.randf_range(1600.0, 2100.0) / RATE)
		var rate0: float = sqr.randf_range(75.0, 105.0)
		var pw: int = int(0.0008 * RATE)
		var next: int = int(0.004 * RATE)
		var pj: int = pw
		var pa: float = 0.0
		var lo1: float = 0.0
		var bp1: float = 0.0
		var lo2: float = 0.0
		var bp2: float = 0.0
		var sc1: float = 0.0
		var sc2: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var u: float = clampf(t / len_s, 0.0, 1.0)
			var env: float = sin(PI * u)
			if i >= next and u < 1.0:
				pj = 0
				pa = env * sqr.randf_range(0.6, 1.0)
				next = i + int(RATE / (rate0 * (1.0 + 0.5 * env)) * sqr.randf_range(0.88, 1.12))
			var x: float = 0.0
			if pj < pw:
				x = sin(PI * float(pj) / pw) * pa
				pj += 1
			var h1: float = x - lo1 - 0.15 * bp1
			bp1 += fr1 * h1
			lo1 += fr1 * bp1
			var h2: float = x - lo2 - 0.3 * bp2
			bp2 += fr2 * h2
			lo2 += fr2 * bp2
			sc1 += (sqr.randf_range(-1.0, 1.0) - sc1) * 0.5
			sc2 += (sc1 - sc2) * 0.15
			b[i] = bp1 + 0.2 * bp2 + (sc1 - sc2) * 0.15 * env
		_add("squeak", _fit(b, -16.0, 0.02))
	# Buzz: compartment full / can't do that. A muted wooden double-tap, the second a little lower
	# (a gentle "uh-uh") ([uisnd] was a 98-123 Hz square buzz, 94% of it under 200 Hz).
	var bzr := RandomNumberGenerator.new()
	bzr.seed = 5105
	for f: float in [262.0, 247.0, 277.0]:
		var b := _buf(0.17)
		for k: int in 2:
			var at: float = 0.003 + k * 0.085
			var g: float = 1.0 if k == 0 else 0.8
			var ff: float = f * (1.0 if k == 0 else 0.89)
			_burst(b, at, 900.0, 0.8, 0.004, 0.6 * g, bzr)
			_strike(b, at, [Vector3(ff, g, 45.0), Vector3(ff * 2.71, 0.3 * g, 80.0), Vector3(ff * 4.95, 0.1 * g, 120.0)], 0.0015)
		_add("buzz", _fit(b, -18.5, 0.02))
	# Ding: a small reward (the Perfect band's is muted in data/sound.json). A small soft bell
	# (partials 1, 2, 2.41, 3.01, 4.17, each with its own decay) under a felt tap ([uisnd] was a
	# sine and its octave, an octave higher).
	var dgr := RandomNumberGenerator.new()
	dgr.seed = 5106
	for f: float in [784.0, 830.6, 740.0]:
		var b := _buf(0.5)
		_burst(b, 0.002, f * 4.0, 1.5, 0.0015, 0.2, dgr)
		_strike(b, 0.002, _mallet("bell", f, 1.0, 8.0, dgr), 0.002)
		_add("ding", _fit(b, -10.3, 0.1))
	# Thud: a cube lands, a robot tips. [polish] It was a 120-165 Hz sine falling under white noise
	# at -2 dBFS (most of its weight under 200 Hz, which a laptop drops, so the hiss was what it
	# played). Now padded and soft: a low-mid body (three damped modes from 240-300 Hz, a 5 ms felt
	# onset) with dirt, a broad grain of noise round 0.7-1 kHz that falls away in about 40 ms, and a
	# faint grit on top. The old noise draws are burnt (every sound built after it keeps its own).
	# Four takes, its own rng.
	for _k: int in 3 * _buf(0.16).size():
		_rng.randf()
	var tdr := RandomNumberGenerator.new()
	tdr.seed = 5125
	for v: int in 4:
		var b := _buf(0.16)
		var f: float = tdr.randf_range(240.0, 300.0)
		_strike(b, 0.0045, [Vector3(f, 1.0, 40.0), Vector3(f * 1.62, 0.5, 58.0), Vector3(f * 2.35, 0.3, 85.0)], 0.005)
		_burst(b, 0.0045, tdr.randf_range(700.0, 1000.0), 0.7, 0.012, 0.9, tdr)
		_burst(b, 0.0055, tdr.randf_range(2200.0, 3000.0), 0.9, 0.005, 0.15, tdr)
		_add("thud", _fit(b, -7.0, 0.03))
	# Whoosh: things flying, suction into the depot. [polish] It was white noise through a one-pole
	# low-pass opening over the sound (its rumble and its hiss from one filter). Now noise through
	# a band (Q about 0.9) that sweeps up from 350 Hz to 1.3-1.9 kHz and back down a little, a pass-
	# by, with a swell and a quicker fade: soft air, no tone. The old draws are burnt (see the
	# thud). Four takes, its own rng.
	for _k: int in 3 * _buf(0.35).size():
		_rng.randf()
	var whr := RandomNumberGenerator.new()
	whr.seed = 5123
	for v: int in 4:
		var b := _buf(0.35)
		var wlo: float = 0.0
		var wbp: float = 0.0
		var pk_t: float = whr.randf_range(0.16, 0.23)
		var f_top: float = whr.randf_range(1300.0, 1900.0)
		var wo: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var rise: float = smoothstep(0.0, pk_t, t)
			var fall: float = smoothstep(pk_t, 0.35, t)
			var fc: float = lerpf(350.0, f_top, rise) * (1.0 - 0.3 * fall)
			var fq: float = 2.0 * sin(PI * fc / RATE)
			var hi: float = whr.randf_range(-1.0, 1.0) - wlo - 1.1 * wbp
			wbp += fq * hi
			wlo += fq * wbp
			wo += (wbp * rise * rise * (1.0 - fall) - wo) * 0.35  # a gentle low-pass near 1.5 kHz: air, not hiss
			b[i] = wo
		_add("whoosh", _fit(b, -13.0, 0.02))
	# Beep: Patch's voice and the rocket's countdown. Two round little notes, each with its own swell
	# and fall (a sine with a soft second and third harmonic) ([uisnd] was a steady sine with a
	# tanh edge: square-ish, "techy").
	for pair: Vector2 in [Vector2(880.0, 1320.0), Vector2(1100.0, 990.0), Vector2(740.0, 1175.0), Vector2(990.0, 1480.0)]:
		var b := _buf(0.22)
		var bph: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			bph += TAU * lerpf(pair.x, pair.y, smoothstep(0.094, 0.106, t)) / RATE  # one phase: no step where the note changes
			var e1: float = smoothstep(0.0, 0.012, t) * exp(-t * 7.0) * (1.0 - smoothstep(0.075, 0.1, t))
			var e2: float = smoothstep(0.098, 0.112, t) * exp(-maxf(0.0, t - 0.1) * 9.0) * (1.0 - smoothstep(0.185, 0.215, t))
			b[i] = (sin(bph) + 0.2 * sin(bph * 2.0) + 0.05 * sin(bph * 3.0)) * (e1 + e2)
		_add("beep", _fit(b, -15.2))
	# Sparkle: perfect cubes, purchases. A few soft glassy grains: four struck glass tings (a
	# partial at 1 and a faint one at 2.32, a soft onset), sparse ([uisnd] was six sine pings; the
	# six notes are still drawn as before, so every sound built after this one keeps its noise).
	for v: int in 3:
		var b := _buf(0.6)
		var used: Array[float] = []
		var starts: Array[float] = []
		for k: int in 6:
			var start: float = _rng.randf_range(0.0, 0.35)
			# No two notes of a sparkle closer than 150 Hz: two that rang 15-45 Hz apart beat at that
			# rate, and with a sparkle on most scooped pieces the Reward bus carried a steady 22-33 Hz
			# flutter (depth up to 0.58 in the recorded mix).
			var f: float = _rng.randf_range(2500.0, 4200.0)
			for attempt: int in 40:
				var clear: bool = true
				for u: float in used:
					if absf(u - f) < 150.0:
						clear = false
				if clear:
					break
				f = _rng.randf_range(2500.0, 4200.0)
			used.append(f)
			starts.append(start)
		for k: int in 4:
			_strike(b, 0.002 + starts[k], [Vector3(used[k], 0.1 - 0.012 * k, 22.0), Vector3(used[k] * 2.32, 0.02, 40.0)], 0.0012)
		_add("sparkle", _fit(b, -14.0, 0.05))
	# Detector: a clean, slightly sci-fi ping with a quick downward chirp.
	for f: float in [1480.0, 1760.0, 1320.0]:
		var b := _buf(0.12)
		var ph: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			ph += TAU * (f * (1.0 + 0.25 * exp(-t * 60.0))) / RATE
			b[i] = (sin(ph) + 0.25 * sin(ph * 2.0)) * exp(-t * 32.0) * 0.4
		_add("detector", b)
	# Dig: shovel-ish soil crunch.
	for v: int in 3:
		var b := _buf(0.35)
		var lp: float = 0.0
		var grit: float = 0.6
		for i: int in b.size():
			var t: float = float(i) / RATE
			lp += (_rng.randf_range(-1.0, 1.0) - lp) * (0.12 + 0.04 * v)
			# Grit: the level swells and drops over a few milliseconds (stones in the soil). It was
			# a new level for every sample, i.e. raw spikes (23-83 a second), and a 70 Hz tone
			# small speakers cannot play (31-52% under 80 Hz, peaking at full scale).
			grit = lerpf(grit, 1.5 if _rng.randf() < 0.002 else 0.6, 0.012)
			b[i] = (lp * 1.9 * grit + sin(TAU * 128.0 * t) * 0.22) * exp(-t * 9.0)
		_add("dig", _declick(b))
	# Hydraulic: pressure hiss that builds then vents.
	for v: int in 3:
		var b := _buf(1.1)
		var lp: float = 0.0
		var hp: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var n: float = _rng.randf_range(-1.0, 1.0)
			lp += (n - lp) * (0.25 + 0.05 * v)
			hp = lp - hp * 0.2
			var env: float = smoothstep(0.0, 0.15, t) * (0.6 + 0.4 * smoothstep(0.5, 0.8, t)) * (1.0 - smoothstep(0.9, 1.1, t))
			# The pump an octave up (was 48-58 Hz: 63-72% of the sound under 80 Hz, unheard on a laptop).
			var pump: float = (sin(TAU * (96.0 + 20.0 * t) * t) * 0.17 + sin(TAU * (48.0 + 10.0 * t) * t) * 0.05) * (1.0 - smoothstep(0.6, 0.9, t))
			b[i] = (hp * 0.35 + pump) * env
		_add("hydraulic", b)
	# Groan: metal under stress (slow, detuned resonances).
	for v: int in 3:
		var b := _buf(1.0)
		var f0: float = 98.0 + v * 13.0  # was 55-73 Hz: half the groan sat under 80 Hz
		var gph: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var wob: float = 1.0 + 0.04 * sin(TAU * 3.1 * t) + 0.02 * sin(TAU * 7.3 * t)
			gph += TAU * f0 * wob / RATE  # one running phase: the wobble no longer tears the wave late in the sound
			var s1: float = sin(gph) + 0.5 * sin(gph * 2.03) + 0.25 * sin(TAU * f0 * 3.97 * t)
			b[i] = tanh(s1 * 1.6) * 0.22 * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.7, 1.0, t))
		_add("groan", b)
	# Clunk: bale hitting the hatch lip and ground.
	for v: int in 3:
		var b := _buf(0.4)
		for i: int in b.size():
			var t: float = float(i) / RATE
			# The body an octave up. At 70-94 Hz, and played
			# at 0.6-0.8 of its pitch by the bin and the baler, it was a 56-68 Hz thump at -17 dBFS in
			# the recorded mix that a laptop cannot play (the first take 99% under 80 Hz).
			var f: float = 140.0 + v * 18.0
			b[i] = (sin(TAU * f * t) * 0.46 + sin(TAU * f * 3.1 * t) * 0.3 * exp(-t * 18.0) \
				+ _rng.randf_range(-0.4, 0.4) * exp(-t * 40.0)) * exp(-t * 11.0)
		_add("clunk", _declick(b))
	# Servo: a robot arm's small geared motor. [polish] It was a saw-like whine (380-640 Hz, six
	# harmonics): "techy". Now the whir of a small gearbox: noise through a resonant band (Q about
	# 5) at three times the motor's speed, which rises and falls with the move, broad air of the
	# housing round 1.8 kHz, and a faint motor tone (260-480 Hz) under it; no saw. Four takes, its
	# own rng (the old servo drew none).
	var svr := RandomNumberGenerator.new()
	svr.seed = 5121
	for v: int in 4:
		var b := _buf(0.3)
		var ph: float = 0.0
		var slo: float = 0.0
		var sbp: float = 0.0
		var slo2: float = 0.0
		var sbp2: float = 0.0
		var top: float = svr.randf_range(0.85, 1.15)
		var tl: float = svr.randf_range(0.22, 0.29)  # how long it runs
		var f2: float = 2.0 * sin(PI * svr.randf_range(1600.0, 2000.0) / RATE)
		var o1: float = 0.0
		var o2: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var speed: float = sin(PI * clampf(t / tl, 0.0, 1.0))  # spins up, then down
			var env: float = smoothstep(0.0, 0.025, t) * (1.0 - smoothstep(tl - 0.06, tl, t)) * (0.5 + 0.5 * speed)
			var fm: float = (260.0 + 160.0 * speed) * top
			ph += TAU * fm / RATE
			var n: float = svr.randf_range(-1.0, 1.0)
			var f1: float = 2.0 * sin(PI * fm * 3.0 / RATE)
			var hi: float = n - slo - 0.18 * sbp
			sbp += f1 * hi
			slo += f1 * sbp
			var hi2: float = n - slo2 - 1.2 * sbp2
			sbp2 += f2 * hi2
			slo2 += f2 * sbp2
			o1 += ((sbp * 0.05 + sbp2 * 0.12 + (sin(ph) + 0.25 * sin(ph * 2.0)) * 0.05) * env - o1) * 0.5
			o2 += (o1 - o2) * 0.5  # two gentle low-passes near 2.4 kHz: a whir, not a hiss
			b[i] = o2
		_add("servo", _fit(b, -28.0, 0.02))
	# Blip: WREN's voice, a soft filtered tone per character.
	# [uisnd] One per character (10-20 a second), and menu focus: a breathy, round little tone, a
	# sine with a faint second harmonic that falls a little in pitch, a soft swell and a breath of
	# band-limited noise (it was a sine with a fifth above it).
	var blr := RandomNumberGenerator.new()
	blr.seed = 5108
	for f: float in [600.0, 650.0, 700.0, 625.0, 675.0]:
		var b := _buf(0.06)
		var ph: float = 0.0
		var lp1: float = 0.0
		var lp2: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			ph += TAU * f * (1.0 + 0.035 * (1.0 - t / 0.06)) / RATE
			var env: float = smoothstep(0.0, 0.012, t) * (1.0 - smoothstep(0.018, 0.058, t))
			lp1 += (blr.randf_range(-1.0, 1.0) - lp1) * 0.35
			lp2 += (lp1 - lp2) * 0.1
			b[i] = (sin(ph) + 0.1 * sin(ph * 2.0) + (lp1 - lp2) * 0.35) * env
		_fit(b, -18.0)
		_add("blip", b)
	# Bird: a small bird heard at a distance, for returning wildlife (a hex at its top level, the
	# Wind and animals slider's preview, an egg). [polish] It was a 2.6-4 kHz FM whistle, the same
	# electronic trill every time; now four takes of the animals' own sparrow call (fauna_sounds.gd:
	# short syllables, a weak partial, breath, a low-pass and a soft tail). Its own rng.
	var brd := RandomNumberGenerator.new()
	brd.seed = 5150
	for v: int in [0, 2, 4, 6]:
		_add("bird", FaunaSounds.chirp(brd, v))
	# Fanfare: milestones.
	# [uisnd] A small warm marimba phrase that lands on C6 over a soft C4 bar, each bar with its own
	# detune and felt mallet; two takes (it was one four-note sine arpeggio).
	var fnr := RandomNumberGenerator.new()
	fnr.seed = 5109
	for phrase: Array in [[523.25, 659.25, 783.99, 1046.5], [392.0, 523.25, 659.25, 1046.5]]:
		var fan := _buf(1.4)
		var times: Array[float] = [0.0, 0.11, 0.22, 0.38]
		for k: int in 4:
			var at: float = 0.002 + times[k] + fnr.randf_range(0.0, 0.008)
			var last: bool = k == 3
			_burst(fan, at, 1600.0, 0.9, 0.0025, 0.3, fnr)
			_strike(fan, at, _mallet("marimba", float(phrase[k]), 1.0 if last else 0.8, 3.5 if last else 6.0, fnr), 0.002)
			if last:
				_strike(fan, at + 0.004, _mallet("marimba", 261.63, 0.4, 3.5, fnr), 0.003)
		_add("fanfare", _fit(fan, -10.0, 0.3))
	_carrier_loop()
	_film_hardware()
	_generate_rocket()
	_generate_feel()  # [first]
	_generate_work_cues()
	FindSounds.register(self)  # [finds] find, find_rare, cd_case, shelf_set (audio/find_sounds.gd)
	preload("res://audio/crew_synth.gd").register(self)  # each robot kind's own work sounds
	Materials.register(self)  # mat_<material> and pile_slump: junk picked up, landing, settling
	# Focus: moving over a button on the title, the profiles and the world list. The same takes
	# as the blip under a name of its own, so data/sound.json bus_of can put it on the Interface
	# bus: as "blip" it followed the Sound effects slider.
	_sounds["focus"] = _sounds["blip"]


## A short seamless turbine bed. Independent pressure bands keep the
## pitched roar broad. Camera distance and velocity shape playback in Intro.
func _carrier_loop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 81932
	var b := _buf(1.8)
	var slow := 0.0
	var body := 0.0
	var rush := 0.0
	var phase := 0.0
	for i: int in b.size():
		var n := rng.randf_range(-1, 1)
		rush += (n - rush) * 0.46
		body += (rush - body) * 0.081
		slow += (body - slow) * 0.039
		phase += TAU * (137.0 + slow * 70.0) / RATE
		var blades := sin(phase) + 0.44 * sin(phase * 2.069) + 0.18 * sin(phase * 4.87)
		b[i] = (body - slow) * 2.2 + (rush - body) * 0.15 + blades * 0.078
	var overlap := int(0.3 * RATE)
	var end := b.size() - overlap
	for i: int in overlap:
		b[i] = lerpf(b[end + i], b[i], smoothstep(0.0, float(overlap), float(i)))
	b.resize(end)
	_sounds["cradle_drive"] = [_wav(_fit(b, -4.0), true)]


## Two latch banks and a damped hull flex. Bake the moving parts into
## single voices so they stay together on a slow frame.
func _film_hardware() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3521
	var latch := _buf(1.08)
	for at: float in [0.0, 0.086, 0.26]:
		_burst(latch, at, 1790, 0.85, 0.013, 0.75, rng)
		_strike(latch, at, [Vector3(186, 0.28, 18), Vector3(443, 0.13, 24), Vector3(1102, 0.065, 33)])
	_burst(latch, 0.09, 235, 0.72, 0.21, 1.8, rng)
	_burst(latch, 0.26, 1580, 0.55, 0.23, 0.43, rng)
	_add("bay_release", _fit(latch, -5.0, 0.15))
	var hull := _buf(1.87)
	for at: float in [0.0, 0.047, 0.17, 0.41, 0.48, 0.54, 0.86]:
		_burst(hull, at, rng.randf_range(140, 230), 2.3, 0.29, 1.07, rng)
		_burst(hull, at, rng.randf_range(610, 920), 3.6, 0.085, 0.19, rng)
	_burst(hull, 0.42, 384, 0.7, 0.34, 0.62, rng)
	_add("hull_flex", _fit(hull, -5.0, 0.24))


## Mix the material and its aftershocks into the contact sound before playback.
## One peak limit for the whole hit, one voice, no timers left over on Skip.
func _film_impact(take: int) -> void:
	# Independent takes. The gameplay hit has a pitched sweep that sounds
	# like the same drum on glass, earth and metal at cinema volume.
	var hit := _buf([2.05, 1.28, 2.4][take])
	var rng := RandomNumberGenerator.new()
	rng.seed = 6740 + take
	match take:
		0:  # The engine casing tears open, then the pressure wave rolls down the hull.
			_burst(hit, 0.0, 1800.0, 0.6, 0.026, 0.93, rng)
			for at: float in [0.03, 0.128, 0.295, 0.61, 0.77]:
				_burst(hit, at, rng.randf_range(124, 310), 1.45, 0.36, 2.3 * exp(-at), rng)
				_burst(hit, at, 1180.0, 0.7, 0.05, 0.54 * exp(-at * 3.0), rng)
			_burst(hit, 0.012, 820.0, 0.65, 0.14, 0.72, rng)
			_burst(hit, 0.066, 205.0, 0.9, 0.43, 1.1, rng)
			_strike(hit, 0.075, [Vector3(109, 0.33, 4.8), Vector3(237, 0.15, 6.2)], 0.025)
			_burst(hit, 0.21, 390.0, 0.85, 0.17, 0.53, rng)
		1:  # A sharp fracture with smaller panes breaking away in succession.
			_burst(hit, 0.0, 420, 0.7, 0.12, 1.15, rng)
			_burst(hit, 0.06, 1150, 0.5, 0.42, 0.31, rng)
			_burst(hit, 0.005, 3150.0, 0.8, 0.057, 0.48, rng)
			for at: float in [0.04, 0.11, 0.21, 0.32, 0.49]:
				var f := rng.randf_range(1550.0, 2900.0)
				_strike(hit, at, [Vector3(f, 0.09, 22), Vector3(f * 1.57, 0.04, 32)])
				_burst(hit, at, 2470.0, 1.0, 0.023, 0.24, rng)
		2:  # The ground gives way, the skids bite a second time and grit settles.
			_burst(hit, 0.0, 138.0, 1.65, 0.38, 3.6, rng)
			# Three skids touch down out of phase. Grit gets less frequent
			# and darker as the capsule slows.
			for at: float in [0.011, 0.093, 0.27]:
				_burst(hit, at, 610.0, 0.66, 0.07, 1.06, rng)
			for i: int in 52:
				var t := i / 52.0
				var at := 0.08 + 1.95 * t * t + rng.randf_range(0.0, 0.023)
				_burst(hit, at, rng.randf_range(800, 3900) * (1.0 - 0.6 * t), 1.25,
						rng.randf_range(0.008, 0.036), 0.28 * (1.0 - t), rng)
			_burst(hit, 0.39, 192.0, 1.25, 0.43, 1.6, rng)
			_burst(hit, 0.018, 345.0, 0.8, 0.31, 0.92, rng)
			_burst(hit, 0.106, 1070.0, 0.7, 0.23, 0.38, rng)
			_strike(hit, 0.23, [Vector3(131, 0.32, 12), Vector3(356, 0.12, 14), Vector3(682, 0.06, 8)], 0.005)
			_burst(hit, 0.23, 580.0, 0.8, 0.075, 0.65, rng)
			for at: float in [0.46, 0.54, 0.73, 0.95]:
				_burst(hit, at, rng.randf_range(700.0, 1800.0), 1.4, 0.025, 0.19 * (1.2 - at), rng)
	_add(["engine_blast", "dome_break", "pod_crash"][take], _fit(hit, -3.5, 0.18))


func _generate_work_cues() -> void:
	# Bench on: the workbench coming alive, one beat with its lamp (art: dark for 0.5 s after the
	# bench snaps upright, a 0.65 s stutter, steady light from 1.15 s). A latch as it snaps to; a
	# low hum that catches with the lamp's stutter and rises; two warm notes, a fourth apart like
	# the first step of the Greenfall tune, as the light holds. It was the general chime.
	for take: int in 3:
		var on := _buf(2.6)
		var hph: float = 0.0
		var lpn: float = 0.0
		for i: int in on.size():
			var t: float = float(i) / RATE
			var latch: float = (sin(TAU * (182.0 + 9.0 * take) * t) * 0.5 + sin(TAU * (455.0 + 21.0 * take) * t) * 0.3) * exp(-t * 34.0)
			lpn = lerpf(lpn, _rng.randf_range(-1.0, 1.0), 0.3)
			latch += lpn * exp(-t * 60.0) * 0.35
			# The lamp's stutter, softened: on 0.50-0.56, dim 0.68-0.73, on 1.03-1.07, dim to steady 1.15.
			var lit: float = maxf(maxf(smoothstep(0.5, 0.52, t) * (1.0 - smoothstep(0.56, 0.62, t)), 0.5 * smoothstep(0.68, 0.7, t) * (1.0 - smoothstep(0.73, 0.8, t))),
				maxf(smoothstep(1.03, 1.05, t) * (1.0 - smoothstep(1.07, 1.12, t)), smoothstep(1.11, 1.2, t) * (1.0 - smoothstep(1.2, 2.2, t)) * 0.8))
			hph += TAU * lerpf(112.0, 147.0, smoothstep(0.5, 1.15, t)) / RATE
			var hum: float = (sin(hph) + 0.45 * sin(hph * 2.0) + 0.2 * sin(hph * 3.0)) * lit * 0.11
			var notes: float = 0.0
			for k: int in 2:
				var tn: float = t - (1.15 + 0.2 * k)
				if tn > 0.0:
					var f: float = (440.0 if k == 0 else 587.33) * (1.0 + 0.003 * take)
					notes += (sin(TAU * f * tn) + 0.3 * sin(TAU * f * 2.0 * tn) + 0.1 * sin(TAU * f * 3.0 * tn)) * exp(-tn * 3.6) * minf(tn / 0.008, 1.0) * (0.15 if k == 0 else 0.17)
			on[i] = latch * 0.6 + hum + notes
		_add("bench_on", _declick(on))
	# Hex done: a clean small sound for a finished hex. Two soft notes a fifth apart, the second
	# a breath after the first, gone in under a second. (It was the chime: a bright four-note
	# arpeggio ringing for 1.4 s, the same sound as achievements, goals and streaks.) [uisnd] Two
	# small marimba bars under a felt mallet (they were two sine notes).
	var hxr := RandomNumberGenerator.new()
	hxr.seed = 5110
	for root: float in [880.0, 987.8, 784.0]:
		var done := _buf(0.7)
		for k: int in 2:
			var at: float = 0.002 + k * 0.11
			var g: float = 1.0 if k == 0 else 0.8
			var f: float = root * (1.0 if k == 0 else 1.498)
			_burst(done, at, 2000.0, 0.9, 0.002, 0.25 * g, hxr)
			_strike(done, at, _mallet("marimba", f, g, 6.5, hxr), 0.002)
		_fit(done, -15.0, 0.15)
		_add("hex_done", _declick(done))
	# Keep the body above 95 Hz at normal pitch so it carries on laptop speakers.
	for take: int in 3:
		var hit := _buf(0.95)
		var ph: float = 0.0
		var fast: float = 0.0
		var mid: float = 0.0
		var slow: float = 0.0
		for i: int in hit.size():
			var t: float = float(i) / RATE
			var f: float = (95.0 + 7.0 * take) * (1.0 + exp(-t * 14.0))
			ph += TAU * f / RATE
			var body: float = (sin(ph) + 0.35 * sin(ph * 1.5)) * exp(-t * 5.5) + 0.5 * sin(ph * 2.52) * exp(-t * 16.0)
			var n: float = _rng.randf_range(-1.0, 1.0)
			fast = lerpf(fast, n, 0.45)
			mid = lerpf(mid, n, 0.1)
			slow = lerpf(slow, mid, 0.02)
			var crack: float = (fast - mid) * exp(-t * 28.0)
			var debris: float = (mid - slow) * exp(-t * 4.0) * smoothstep(0.0, 0.06, t)
			hit[i] = tanh((body * 0.5 + crack * 1.5 + debris * 1.1) * 1.3) * 0.72
		_film_impact(take)
		_add("impact", _declick(hit))
	var bsr := RandomNumberGenerator.new()  # robot_start's own (the bin's spill keeps drawing _rng)
	bsr.seed = 5126
	for take: int in 3:
		# Scrap into the bin. [polish] It was filtered noise plus a 178/550 Hz sine "hit", and on the
		# bus every sale put a 15-80 Hz flutter under the coin (check_audio --wav, a 13-minute run).
		# Now a cascade: 9-13 small pieces land at uneven, thinning times (bolts, tin, plastic), each a
		# few inharmonic modes and a noise contact, on a hollow steel bin whose own modes (about 260,
		# 430, 720 Hz, not a low boom) ring softly under them. The old noise's _rng draws are still
		# taken, so every later sound stays as it was.
		var bin := _buf(0.37)
		for i: int in bin.size():
			_rng.randf()
		var bnr := RandomNumberGenerator.new()
		bnr.seed = 8810 + take
		var t_at: float = 0.004
		var pieces: int = bnr.randi_range(9, 13)
		var hb: float = bnr.randf_range(0.94, 1.06)
		for k: int in pieces:
			var g: float = exp(-t_at * 6.0) * bnr.randf_range(0.45, 1.0)
			var f0: float = bnr.randf_range(1300.0, 3400.0)
			var mat: int = bnr.randi_range(0, 2)  # 0 metal, 1 tin, 2 plastic
			var dec: float = [55.0, 90.0, 160.0][mat]
			_strike(bin, t_at, [Vector3(f0, 0.16 * g, dec), Vector3(f0 * [2.76, 2.31, 1.93][mat], 0.07 * g, dec * 1.6),
				Vector3(f0 * [5.4, 3.9, 3.1][mat], 0.03 * g, dec * 2.4)], 0.0006)
			_burst(bin, t_at, bnr.randf_range(2500.0, 5000.0), 0.9, 0.0025, 0.12 * g, bnr)
			if k < 4:  # the first pieces knock the bin itself
				_strike(bin, t_at + 0.001, [Vector3(262.0 * hb, 0.07 * g, 22.0), Vector3(431.0 * hb, 0.05 * g, 26.0),
					Vector3(718.0 * hb, 0.035 * g, 30.0), Vector3(1093.0 * hb, 0.02 * g, 36.0)], 0.002)
			t_at += bnr.randf_range(0.008, 0.03) * (1.0 + 2.2 * float(k) / pieces)
			if t_at > 0.3:
				break
		_burst(bin, 0.006, 1800.0, 0.6, 0.06, 0.05, bnr)  # the slide of the heap
		_add("bin_spill", _fit(bin, -11.0, 0.04))

		# A robot built, or greeting Lumi. [polish] It was a 212 Hz sine latch and a two-note sine
		# chirp: a beep. Now a latch (a catch and its seat: noise ticks on a few stiff metal modes),
		# a small motor spinning up under it (noise in a band that rises with a soft tone rising
		# under it) and a tiny wooden "tok-tok" on top (two marimba bars a fourth apart). Its own rng.
		var boot := _buf(0.43)
		var root: float = 590.0 + 40.0 * take
		for k: int in 2:
			var at: float = 0.0045 + k * bsr.randf_range(0.012, 0.018)
			var g: float = 1.0 if k == 0 else 0.55
			_burst(boot, at, 3000.0 * bsr.randf_range(0.9, 1.1), 1.2, 0.002, 0.45 * g, bsr)
			_strike(boot, at, [Vector3(1850.0, 0.5 * g, 160.0), Vector3(2950.0, 0.32 * g, 220.0), Vector3(4400.0, 0.15 * g, 300.0)], 0.0008)
		var mlo: float = 0.0
		var mbp: float = 0.0
		var mph: float = 0.0
		for i: int in boot.size():
			var t: float = float(i) / RATE
			var u: float = clampf((t - 0.03) / 0.26, 0.0, 1.0)
			var fm: float = 240.0 + 200.0 * u * u
			mph += TAU * fm / RATE
			var f1: float = 2.0 * sin(PI * fm * 3.0 / RATE)
			var hi: float = bsr.randf_range(-1.0, 1.0) - mlo - 0.3 * mbp
			mbp += f1 * hi
			mlo += f1 * mbp
			boot[i] += (mbp * 0.035 + sin(mph) * 0.07) * smoothstep(0.0, 0.5, u) * (1.0 - smoothstep(0.8, 1.0, u))
		for k: int in 2:
			var at: float = 0.27 + k * 0.075
			_burst(boot, at, 1800.0, 0.9, 0.002, 0.15, bsr)
			_strike(boot, at, _mallet("marimba", root * (1.0 if k == 0 else 1.335), 0.45 if k == 0 else 0.4, 20.0, bsr), 0.0015)
		_add("robot_start", _fit(boot, -14.6, 0.04))


## [first] Core-loop feedback: a soft two-note upgrade confirm, a deep bale thunk, a tiny tick for
## count-ups, and a low airy sweep for the ground reveal.
func _generate_feel() -> void:
	# [uisnd] Confirm: a soft two-layer tap, felt then wood, rising a fifth, with a short warm
	# marimba tail (it was two sine notes).
	var cfr := RandomNumberGenerator.new()
	cfr.seed = 5111
	for root: float in [659.25, 698.46, 622.25]:
		var b := _buf(0.5)
		_burst(b, 0.002, 1100.0, 0.8, 0.003, 0.35, cfr)
		_strike(b, 0.002, _mallet("marimba", root, 0.75, 10.0, cfr), 0.0025)
		_burst(b, 0.077, 2200.0, 1.0, 0.0025, 0.3, cfr)
		_strike(b, 0.077, _mallet("marimba", root * 1.4983, 1.0, 7.0, cfr), 0.0015)
		_add("confirm", _fit(b, -11.0, 0.12))
	for f: float in [112.0, 102.0, 122.0]:  # was 56-68 Hz: 92% of the bale's thunk under 80 Hz
		var b := _buf(0.32)
		var lp: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.08)
			var body: float = sin(TAU * (f + 50.0 * exp(-t * 30.0)) * t) * exp(-t * 11.0)
			var knock: float = sin(TAU * (f * 2.9 + 80.0 * exp(-t * 30.0)) * t) * exp(-t * 20.0)
			b[i] = (body * 0.45 + knock * 0.35 + lp * 0.5 * exp(-t * 22.0)) * 0.55
		_add("thunk", _declick(b))
	# [v11jump] Hop: a soft whiff of thruster air, brightening as he lifts (no tone, no thump).
	for v: int in 3:
		var b := _buf(0.2)
		var lp: float = 0.0
		var lp2: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var x: float = t / 0.2
			lp += (_rng.randf_range(-1.0, 1.0) - lp) * (0.1 + 0.3 * x + 0.03 * v)
			lp2 += (lp - lp2) * 0.5
			b[i] = (lp - lp2 * 0.6) * sin(PI * pow(x, 0.6)) * 0.42
		_add("hop", _declick(b))
	# [v11jump] Land: a padded pat with a breath of dust (kept above 100 Hz: no rumble).
	for f: float in [176.0, 158.0, 196.0]:
		var b := _buf(0.16)
		var lp: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			lp += (_rng.randf_range(-1.0, 1.0) - lp) * 0.12
			var pat: float = sin(TAU * (f + 60.0 * exp(-t * 40.0)) * t) * exp(-t * 34.0)
			b[i] = (pat * 0.4 + lp * 0.5 * exp(-t * 26.0)) * minf(t / 0.004, 1.0)
		_add("land", _declick(b))
	# [uisnd] Tick: count-ups (coins flying in, many a second). A tiny light key tick: a high band
	# of noise and two small modes near 3 kHz, gone in a few ms (it was a sine blip).
	var tkr := RandomNumberGenerator.new()
	tkr.seed = 5112
	for f: float in [2900.0, 3100.0, 2750.0]:
		var b := _buf(0.03)
		_burst(b, 0.003, 4200.0 * tkr.randf_range(0.92, 1.08), 1.6, 0.0018, 0.35, tkr)
		_strike(b, 0.003, [Vector3(f, 0.45, 150.0), Vector3(f * 1.53, 0.2, 280.0)], 0.0003)
		_add("tick", _fit(b, -21.5, 0.01))
	for v: int in 3:
		var b := _buf(1.4)
		var lp: float = 0.0
		var slow: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.03 + 0.02 * v)
			slow = lerpf(slow, lp, 0.012)  # take the rumble out (17-37% of it was under 80 Hz)
			var env: float = sin(PI * clampf(t / 1.4, 0.0, 1.0)) * exp(-t * 0.8)
			b[i] = (lp - slow) * env * 0.6
		_add("sweep", _declick(b))


## Rocket launch layer: a filtered thruster roar (overlap for a sustained burn), a two-tone
## launch siren, and an energy charge-up whine.
func _generate_rocket() -> void:
	for v: int in 3:
		var b := _buf(2.6)
		var lp: float = 0.0
		var lp2: float = 0.0
		var low: float = 0.0
		var air: float = 0.0
		for i: int in b.size():
			var t: float = float(i) / RATE
			var n: float = _rng.randf_range(-1.0, 1.0)
			lp += (n - lp) * (0.04 + 0.01 * v)
			lp2 += (lp - lp2) * 0.2
			low = lerpf(low, lp2, 0.036)
			# Air tearing over the rumble (about 150 Hz to 1 kHz). The film plays the roar at 0.6-0.7
			# of its pitch for the re-entry; with the rumble alone that stretch of the recorded film
			# was 82% under 80 Hz.
			air = lerpf(air, n, 0.3)
			var rum: float = sin(TAU * (112.0 + 13.0 * v) * t + sin(TAU * 2.0 * t) * 1.3) * 0.12
			var env: float = smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(2.0, 2.6, t))
			b[i] = tanh((lp2 - low) * 4.0 + rum + (air - lp) * 0.3) * 0.5 * env
		_add("roar", b)
	var sb := _buf(1.6)
	var ph: float = 0.0
	for i: int in sb.size():
		var t: float = float(i) / RATE
		var f: float = 620.0 + 330.0 * (0.5 - 0.5 * cos(TAU * t / 1.6))
		ph += TAU * f / RATE
		var sq: float = sin(ph) + 0.3 * sin(ph * 2.0) + 0.15 * sin(ph * 3.0)
		sb[i] = sq * 0.11 * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(1.5, 1.6, t))
	_add("siren", sb)
	var cb := _buf(2.2)
	var ph2: float = 0.0
	for i: int in cb.size():
		var t: float = float(i) / RATE
		ph2 += TAU * (180.0 + 900.0 * pow(t / 2.2, 1.6)) / RATE
		cb[i] = (sin(ph2) * 0.6 + sin(ph2 * 1.503) * 0.3) * 0.12 * smoothstep(0.0, 1.8, t) * (1.0 - smoothstep(2.1, 2.2, t))
	_add("charge", cb)
