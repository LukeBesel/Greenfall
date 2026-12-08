class_name HealScore
extends Node
## The healing score: music that follows the cleaning.
##
## The owner's songs play with long quiet stretches between them, and in those stretches nothing
## musical answered what the player was doing to the land. This layer fills that, sparingly: every
## minute or three, one slow phrase, and what is in the phrase depends on the ground round Lumi
## (the same reading the local ambience uses, audio/life_ambience.gd):
##   waste      (mostly junk)   a hollow open fifth that swells and goes. No tune. A lonely place.
##   cleared    (clean, bare)   the fifth gains a ninth, and the first two notes of the Greenfall
##                              tune are heard: the rising fourth, a question.
##   sprouting  (some green)    a full soft chord (I, vi or IV in turn) and the next three or four
##                              notes of the tune, picking up where the last phrase stopped.
##   green      (grown over)    the whole line of the tune, then its answer next time, the last
##                              note doubled by a glass bell.
## So the theme the ending plays in full (audio/music_director.gd, "homecoming") is put together
## bit by bit by the player's own cleaning, and it is never heard whole over junk.
##
## It is quiet by rule, not by luck: one phrase, then silence for gap_s; never over a song, the
## film, a story mood, WREN speaking, the pause menu, the jukebox hush, a stopped radio, or before
## the first CD (the landing stays as quiet as it was). Every number is in data/heal_score.json.
## Notes are placed a little off the grid and off their level (humanize), so no two phrases are
## played the same. Instruments are the score's own (felt piano, glass bell, a softer pad), so it
## sounds like the same band. Nobody could listen where this was written: levels and spectra are
## measured (tools/render_heal_score.gd, tests/test_heal_score.gd).

const Synth := preload("res://audio/music_synth.gd")
const CFG_PATH: String = "res://data/heal_score.json"
const BUS: String = "Music"
const STAGES: Array[String] = ["waste", "cleared", "sprouting", "green"]
const TONIC: int = 62  # D4: the tune and the Verdance score are in D major
## The Greenfall tune and its answer: [eighth note, semitones over the tonic].
const TUNE: Array = [[0, 7], [2, 12], [6, 11], [8, 9], [10, 7], [14, 4]]
const ANSWER: Array = [[0, 4], [2, 7], [4, 9], [8, 12], [12, 11]]
## Pad voicings (MIDI): the bare fifth, then what each stage adds. I add9, vi7, IV maj7.
const CHORDS: Array = [
	{"low": [50, 57], "mid": [64], "high": [66]},
	{"low": [47, 54], "mid": [62], "high": [69]},
	{"low": [43, 50], "mid": [59], "high": [66]},
]
const PAD_REF: int = 57  # the pad loop is rendered at A3
const PIANO_REF: int = 69
const BELL_REF: int = 81
const ATTACK_S: float = 5.0
const RELEASE_S: float = 7.0
const TUNE_AT_S: float = 4.0  # the tune enters once the pad has risen
const FADE_S: float = 1.6  # a song, a film or the pause menu takes over: the phrase bows out
const DEFAULTS: Dictionary = {
	"enabled": true, "level_db": -17.0, "night_db": -2.0, "after_song_s": 45.0, "before_song_s": 40.0,
	"eighth_s": 0.56, "humanize_s": 0.045, "humanize_db": 1.5, "pad_db": -13.0, "tune_db": -7.0, "bell_db": -15.0,
}

var world: Node
var cfg: Dictionary = {}
## Tests drive tick() by hand and give the state themselves.
var manual: bool = false
var stage: int = 0
var phrases_played: int = 0
var last_phrase: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _pads: Array[AudioStreamPlayer] = []
var _tune: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}  # "pad" / "piano" / "bell" -> AudioStream
var _pcm: Dictionary = {}
var _task: int = -1
var _ph: Dictionary = {}  # the phrase playing now ({} in the quiet)
var _t: float = 0.0
var _next_note: int = 0
var _wait: float = 0.0
var _gain: float = 1.0
var _since_song: float = 9999.0
var _cursor: int = 0  # where in the tune the next sprouting phrase picks up
var _count: int = 0
var _last_us: int = 0
var _log: bool = false
var _why: String = ""


static func load_cfg() -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	if FileAccess.file_exists(CFG_PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
		if v is Dictionary:
			for k: String in v:
				out[k] = (v as Dictionary)[k]
	return out


## 0 waste, 1 cleared, 2 sprouting, 3 green, from the junk share and the mean green round Lumi.
static func stage_of(dirty: float, green: float, p_cfg: Dictionary = {}) -> int:
	var st: Variant = p_cfg.get("stages")
	var d: Dictionary = st if st is Dictionary else {}
	if dirty > float(d.get("waste_dirty", 0.6)):
		return 0
	if green >= float(d.get("green_green", 0.45)):
		return 3
	if green >= float(d.get("sprout_green", 0.12)):
		return 2
	return 1


## The quiet after a phrase, for a stage: [shortest, longest] seconds.
static func gap_of(p_stage: int, p_cfg: Dictionary, key: String = "gap_s") -> Vector2:
	var g: Variant = p_cfg.get(key)
	var v: Variant = (g as Dictionary).get(STAGES[clampi(p_stage, 0, 3)]) if g is Dictionary else g
	if v is Array and (v as Array).size() >= 2:
		var lo: float = maxf(20.0, float(v[0]))
		return Vector2(lo, maxf(lo, float(v[1])))
	return Vector2(90.0, 170.0)


## Whether a phrase may sound at all. `s`: enabled, context, first_cd, radio, song, moment,
## scratch, hushed, paused, film, mood, loading (see _state()).
static func may_sound(s: Dictionary) -> bool:
	return bool(s.get("enabled", true)) and str(s.get("context", "")) == "play" and bool(s.get("first_cd", false)) \
		and str(s.get("radio", "")) != "off" and str(s.get("song", "")) == "" and str(s.get("moment", "")) == "" \
		and str(s.get("scratch", "")) == "" and not bool(s.get("hushed", false)) and not bool(s.get("paused", false)) \
		and not bool(s.get("film", false)) and not bool(s.get("loading", false)) \
		and not str(s.get("mood", "explore")) in ["cinematic", "homecoming", "menu"]


## Whether a new phrase may begin: may_sound, and not while WREN speaks, not right after a song,
## and not when the next song is due before the phrase could end.
static func may_start(s: Dictionary, p_cfg: Dictionary) -> bool:
	return may_sound(s) and float(s.get("duck", 0.0)) < 0.05 \
		and float(s.get("since_song", 9999.0)) >= float(p_cfg.get("after_song_s", 45.0)) \
		and float(s.get("song_in", 9999.0)) >= float(p_cfg.get("before_song_s", 40.0))


## One phrase as data. `count`: how many phrases came before (turns the chord). `cursor`: where in
## the tune a sprouting phrase starts. Returns {stage, len, hold, pads: [[midi, db]],
## notes: [[t, midi, db, inst]], cursor: the next cursor}.
static func phrase(p_stage: int, count: int, cursor: int, night: bool, rng: RandomNumberGenerator, p_cfg: Dictionary) -> Dictionary:
	var st: int = clampi(p_stage, 0, 3)
	var chord: Dictionary = CHORDS[0] if st < 2 else CHORDS[count % CHORDS.size()]
	var pad_db: float = float(p_cfg.get("pad_db", -13.0))
	var pads: Array = []
	for m: int in chord["low"]:
		pads.append([m, pad_db])
	if st >= 1:
		for m: int in chord["mid"]:
			pads.append([m, pad_db - 2.0])
	if st >= 2:
		for m: int in chord["high"]:
			pads.append([m, pad_db - 4.0])
	# The notes of the tune this phrase plays.
	var line: Array = []
	var next_cursor: int = cursor
	match st:
		1:
			line = TUNE.slice(0, 2)
		2:
			var all: Array = TUNE + ANSWER
			var from: int = posmod(cursor, all.size())
			var edge: int = TUNE.size() if from < TUNE.size() else all.size()  # never run across the two lines
			var n: int = mini(3 + (count % 2), edge - from)
			line = all.slice(from, from + n)
			next_cursor = (from + n) % all.size()
		3:
			line = TUNE if count % 2 == 0 else ANSWER
	# Night: the same notes, slower. Not an octave down: thirds that low beat against the pad
	# (measured: a steady 16-38 Hz beat, which the audio check rightly calls a rotor).
	var eighth: float = float(p_cfg.get("eighth_s", 0.56)) * (1.35 if night else 1.0)
	var hs: float = float(p_cfg.get("humanize_s", 0.045))
	var hd: float = float(p_cfg.get("humanize_db", 1.5))
	var tune_db: float = float(p_cfg.get("tune_db", -7.0))
	var notes: Array = []
	var span: float = 0.0
	if not line.is_empty():
		var e0: int = int(line[0][0])
		for i: int in line.size():
			var t: float = TUNE_AT_S + (int(line[i][0]) - e0) * eighth + (rng.randf_range(-hs, hs) if i > 0 else 0.0)
			# The line leans into its middle and lets the last note fall away.
			var shape: float = -1.5 if i == line.size() - 1 and line.size() > 2 else 0.0
			notes.append([t, TONIC + int(line[i][1]), tune_db + shape + rng.randf_range(-hd, hd), "piano"])
			span = maxf(span, t - TUNE_AT_S)
		if st == 3:
			var last: Array = notes[notes.size() - 1]
			notes.append([float(last[0]) + 0.02, int(last[1]) + 12, float(p_cfg.get("bell_db", -15.0)), "bell"])
	var hold: float = maxf(4.0, span + 3.5) if st > 0 else 5.0
	return {"stage": st, "hold": hold, "len": ATTACK_S + hold + RELEASE_S, "pads": pads, "notes": notes, "cursor": next_cursor}


## The pad's swell at time t of a phrase: raised-cosine in, hold, raised-cosine out. 0..1.
static func swell(t: float, hold: float) -> float:
	if t <= 0.0 or t >= ATTACK_S + hold + RELEASE_S:
		return 0.0
	if t < ATTACK_S:
		return 0.5 - 0.5 * cos(PI * t / ATTACK_S)
	if t < ATTACK_S + hold:
		return 1.0
	return 0.5 + 0.5 * cos(PI * (t - ATTACK_S - hold) / RELEASE_S)


static func ratio(midi: int, ref: int) -> float:
	return pow(2.0, float(midi - ref) / 12.0)


## The three instruments as PCM (pure maths; safe on a worker thread).
static func build_pcm() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1207
	return {"pad": Synth._pad([1.0, 0.22, 0.07, 0.02], rng), "piano": Synth._piano(rng), "bell": Synth._bell()}


## A phrase mixed offline to mono PCM at Synth.RATE, at the level it has before the Music bus
## (level_db included). For the checks: tools/render_heal_score.gd, tests/test_heal_score.gd.
static func render(ph: Dictionary, pcm: Dictionary, p_cfg: Dictionary, night: bool = false) -> PackedFloat32Array:
	var rate: float = float(Synth.RATE)
	var out := PackedFloat32Array()
	out.resize(int((float(ph["len"]) + 6.0) * rate))
	var level: float = db_to_linear(float(p_cfg.get("level_db", -17.0)) + (float(p_cfg.get("night_db", -2.0)) if night else 0.0))
	var pad: PackedFloat32Array = pcm["pad"]
	var hold: float = float(ph["hold"])
	var n_pad: int = int(float(ph["len"]) * rate)
	for p: Array in ph["pads"]:
		var inc: float = ratio(int(p[0]), PAD_REF)
		var g: float = db_to_linear(float(p[1])) * level
		var pos: float = 0.0
		var size: float = float(pad.size())
		for i: int in n_pad:
			var idx: int = int(pos)
			var a: float = pad[idx]
			var b: float = pad[(idx + 1) % pad.size()]
			out[i] += (a + (b - a) * (pos - idx)) * g * swell(float(i) / rate, hold)
			pos += inc
			if pos >= size:
				pos -= size
	for nt: Array in ph["notes"]:
		var src: PackedFloat32Array = pcm[str(nt[3])]
		var inc: float = ratio(int(nt[1]), BELL_REF if str(nt[3]) == "bell" else PIANO_REF)
		var g: float = db_to_linear(float(nt[2])) * level
		var at: int = int(float(nt[0]) * rate)
		var pos: float = 0.0
		var i: int = 0
		while int(pos) + 1 < src.size() and at + i < out.size():
			var idx: int = int(pos)
			out[at + i] += (src[idx] + (src[idx + 1] - src[idx]) * (pos - idx)) * g
			pos += inc
			i += 1
	return out


# --- In the game --------------------------------------------------------------------------------

func setup(p_world: Node) -> void:
	name = "HealScore"
	world = p_world
	process_mode = Node.PROCESS_MODE_ALWAYS  # it must hear the pause to bow out
	cfg = load_cfg()
	_rng.randomize()
	_log = DevHooks.has("heal-log")
	_wait = _rng.randf_range(gap_of(0, cfg, "first_gap_s").x, gap_of(0, cfg, "first_gap_s").y)
	if DevHooks.has("heal-fast"):  # dev: a phrase every few seconds, to check the rules in a short run
		_wait = 3.0
	for i: int in 4:
		_pads.append(_player("HealPad%d" % i))
	for i: int in 7:
		_tune.append(_player("HealTune%d" % i))
	if bool(cfg.get("enabled", true)) and (DisplayServer.get_name() != "headless" or DevHooks.has("life-sound")):
		_task = WorkerThreadPool.add_task(_build, false, "heal score")
	_last_us = Time.get_ticks_usec()


func _player(nm: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = nm
	p.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else "Master"
	p.volume_db = -80.0
	add_child(p)
	return p


func _build() -> void:
	_pcm = build_pcm()


func _exit_tree() -> void:
	if _task >= 0:  # never leave a worker running a freed script (the exit crash of the music box)
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_streams = {"pad": Synth.to_wav(_pcm["pad"], true), "piano": Synth.to_wav(_pcm["piano"]), "bell": Synth.to_wav(_pcm["bell"])}
		_pcm = {}
	if manual:
		return
	# Real time, like the score: the autoplay's time scale must not change the music.
	var now: int = Time.get_ticks_usec()
	var dt: float = minf(float(now - _last_us) / 1000000.0, 0.25)
	_last_us = now
	tick(dt, _state())


## What the game is doing, for may_sound / may_start.
func _state() -> Dictionary:
	var d: Node = Tunes.director()
	var la: Node = world.get_node_or_null("LifeAmbience") if world else null
	var song: String = Tunes.now_playing()
	var ld: Node = get_node_or_null("/root/Loader")
	return {
		"enabled": bool(cfg.get("enabled", true)),
		"context": Tunes.context(),
		"first_cd": Tunes.first_cd_found(),
		"radio": str(d.get("radio")) if d else "",
		"song": song,
		"moment": str(d.get("moment")) if d else "",
		"scratch": str(d.get("scratch")) if d else "",
		"song_in": float(d.get("gap_left")) if d and song == "" else 9999.0,
		"hushed": Audio.is_music_hushed() or Settings.music_volume <= 0.0001,
		"paused": get_tree().paused or Audio.is_world_paused(),
		"film": Audio.film_plays,
		"mood": Audio.get_music_mood(),
		"duck": Audio.get_duck(),
		"loading": ld != null and ld.has_method("busy") and bool(ld.call("busy")),
		"dirty": float(la.get("dirty")) if la else 1.0,
		"green": float(la.get("green")) if la else 0.0,
		"night": _night(),
	}


func _night() -> bool:
	var sky: Variant = world.get("sky_director") if world else null
	if not (sky is Object):
		return false
	var tod: float = float((sky as Object).get("time_of_day"))
	return tod < 0.22 or tod > 0.8


## One step of `dt` real seconds in the game state `s` (see _state()).
func tick(dt: float, s: Dictionary) -> void:
	_since_song = 0.0 if str(s.get("song", "")) != "" else _since_song + dt
	s["since_song"] = _since_song
	stage = stage_of(float(s.get("dirty", 1.0)), float(s.get("green", 0.0)), cfg)
	if _ph.is_empty():
		_wait -= dt
		if _wait <= 0.0:
			if may_start(s, cfg):
				_begin(bool(s.get("night", false)))
			else:
				_wait = 5.0  # look again soon; the gap after the phrase is counted from its end
				if _log:
					var why: String = "waiting: context=%s first_cd=%s radio=%s song=%s mood=%s paused=%s duck=%.1f since_song=%.0f song_in=%.0f" % [
						s.get("context"), s.get("first_cd"), s.get("radio"), s.get("song"), s.get("mood"), s.get("paused"),
						float(s.get("duck", 0.0)), minf(_since_song, 999.0), minf(float(s.get("song_in", 999.0)), 999.0)]
					if why.get_slice(" duck", 0) != _why:
						_why = why.get_slice(" duck", 0)
						print("[heal] " + why)
		return
	# A phrase is playing: it bows out when something else takes the room.
	_gain = move_toward(_gain, 1.0 if may_sound(s) else 0.0, dt / FADE_S)
	_t += dt
	var notes: Array = _ph["notes"]
	while _next_note < notes.size() and float(notes[_next_note][0]) <= _t:
		if _gain > 0.99:
			_strike(notes[_next_note])
		_next_note += 1
	var env: float = swell(_t, float(_ph["hold"])) * _gain
	var pads: Array = _ph["pads"]
	for i: int in _pads.size():
		var p: AudioStreamPlayer = _pads[i]
		if i >= pads.size() or env <= 0.0015:
			if p.playing:
				p.stop()
			continue
		AudioVol.set_db(p, _level() + float(pads[i][1]) + linear_to_db(env))
		if not p.playing and p.stream != null:
			p.play(_rng.randf() * 1.9)
	if _gain < 1.0:
		for p: AudioStreamPlayer in _tune:
			if p.playing:
				AudioVol.set_db(p, float(p.get_meta(&"db", -30.0)) + linear_to_db(maxf(_gain, 0.0001)))
	if _t >= float(_ph["len"]) + 4.0 or _gain <= 0.0:
		_end()


func _level() -> float:
	return float(cfg.get("level_db", -17.0)) + (float(cfg.get("night_db", -2.0)) if bool(_ph.get("night", false)) else 0.0)


func _begin(night: bool) -> void:
	_ph = phrase(stage, _count, _cursor, night, _rng, cfg)
	_ph["night"] = night
	_cursor = int(_ph["cursor"])
	_count += 1
	_t = 0.0
	_next_note = 0
	_gain = 1.0
	last_phrase = _ph
	phrases_played += 1
	var pads: Array = _ph["pads"]
	for i: int in mini(pads.size(), _pads.size()):
		_pads[i].stream = _streams.get("pad")
		_pads[i].pitch_scale = ratio(int(pads[i][0]), PAD_REF)
		_pads[i].volume_db = -80.0
	if _log:
		print("[heal] phrase %d: %s%s, %d pad notes, %d tune notes, %.1f s" % [phrases_played, STAGES[stage],
			" (night)" if night else "", pads.size(), (_ph["notes"] as Array).size(), float(_ph["len"])])


func _strike(nt: Array) -> void:
	var inst: String = str(nt[3])
	for p: AudioStreamPlayer in _tune:
		if p.playing:
			continue
		p.stream = _streams.get(inst)
		if p.stream == null:
			return
		p.pitch_scale = ratio(int(nt[1]), BELL_REF if inst == "bell" else PIANO_REF)
		p.volume_db = _level() + float(nt[2])
		p.set_meta(&"db", p.volume_db)
		p.play()
		return


func _end() -> void:
	for p: AudioStreamPlayer in _pads:
		if p.playing:
			p.stop()
	if _gain <= 0.0:  # cut short: the tune's tails go with it
		for p: AudioStreamPlayer in _tune:
			if p.playing:
				p.stop()
	var g: Vector2 = gap_of(int(_ph["stage"]), cfg)
	_wait = 6.0 if DevHooks.has("heal-fast") else _rng.randf_range(g.x, g.y)
	_ph = {}
	_gain = 1.0


## True while a phrase sounds (tests, the dev log).
func playing() -> bool:
	return not _ph.is_empty()
