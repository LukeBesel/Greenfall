extends Node
## [sound] Planet beds follow the "Wind and animals" slider on the Ambience bus.
## Each planet has a few seamless loops plus random one-shot events; every entry has
## a ruined and a restored weight, so restoration crossfades the dead world (wind, groans, creaks)
## into a living one (birds, insects, water). Verdance's bed is empty in the data: its wildlife
## ambience is fauna/fauna.gd and the town life's dirty-to-clean bed (v6life), on the same bus. Driven by Audio.set_planet_theme() / Audio.set_restoration().
##
## Loops and one-shots are synthesized once per planet, the first time it is chosen
## (audio/ambience_synth.gd, plus FaunaSounds' birds / gulls / crickets and Audio's own SFX).

const Synth := preload("res://audio/ambience_synth.gd")
const BUS: String = "Ambience"
const LOOP_DB: float = -14.0  # a loop at weight 1.0 (loops are levelled to -20 dBFS RMS)
const FADE_S: float = 3.0  # crossfade time for planet / restoration changes

## [v6sound] The beds are data now: data/sound.json planets.<id>.ambience (core/sound_cfg.gd).
## loops: id -> [ruined, restored] weight; an id is a built-in loop or a res:// sound file. events: [sound, min_s, max_s, db, pitch_lo, pitch_hi,
## ruined, restored] (the weight is the chance an event fires when its timer comes up).
## level_db trims the whole bed of that planet.
static func bed(id: String) -> Dictionary:
	var b: Dictionary = SoundCfg.ambience(id)
	if not (b.get("loops") is Dictionary) or not (b.get("events") is Array):
		return {}
	return b


static var _loop_cache: Dictionary = {}  # loop id -> AudioStreamWAV
static var _shot_cache: Dictionary = {}  # amb_* -> Array[AudioStreamWAV]

var planet: String = ""
var restoration: float = 0.0
var duck_db: float = 0.0  ## how far the beds step back while the weather blows (audio/weather_sounds.gd)
var _loops: Dictionary = {}  # loop id -> {player, cur, w}
var _timers: Array[float] = []
var _shots: Array[AudioStreamPlayer] = []
var _next_shot: int = 0
var _rng := RandomNumberGenerator.new()
var _level_db: float = 0.0
var _bed: Dictionary = {}  # the current planet's bed (data/sound.json)
var _min_gap: float = 0.0  # ambience.min_gap_s: a recorded one-shot never twice within this


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 5150
	for i: int in 4:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_shots.append(p)


## Switches the bed ("" clears it; a planet with an empty bed plays nothing here). Unknown ids are ignored (returns false).
func set_planet(id: String) -> bool:
	if id != "" and bed(id).is_empty():
		return false
	if id == planet:
		return true
	planet = id
	_bed = bed(id) if id != "" else {}
	for lid: String in _loops:
		_loops[lid]["w"] = 0.0
	_timers.clear()
	if planet == "":
		return true
	var b: Dictionary = _bed
	_level_db = float(b.get("level_db", 0.0))
	_min_gap = maxf(0.0, float(b.get("min_gap_s", 0.0)))
	for lid: String in b["loops"]:
		_loop_stream(lid)  # build now (planet load), not mid-play when restoration brings it in
	for e: Array in b["events"]:
		_ensure_shot(str(e[0]))
		_timers.append(_rng.randf_range(float(e[1]) * 0.3, float(e[2])))
	_retarget()
	return true


func set_restoration(x: float) -> void:
	restoration = clampf(x, 0.0, 1.0)
	_retarget()


func active_loops() -> Array[String]:
	var out: Array[String] = []
	for lid: String in _loops:
		if float(_loops[lid]["w"]) > 0.0:
			out.append(lid)
	return out


func _retarget() -> void:
	if planet == "":
		return
	var defs: Dictionary = _bed["loops"]
	var level: float = db_to_linear(_level_db)
	for lid: String in defs:
		var w: Array = defs[lid]
		var target: float = lerpf(float(w[0]), float(w[1]), restoration) * level
		if target > 0.0:
			_ensure_loop(lid)
		if _loops.has(lid):
			_loops[lid]["w"] = target


func _ensure_loop(lid: String) -> void:
	if not _loops.has(lid):
		var s: AudioStream = _loop_stream(lid)
		if s == null:
			return
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		_loops[lid] = {"player": p, "cur": 0.0, "w": 0.0}


static func _loop_stream(lid: String) -> AudioStream:
	if _loop_cache.has(lid):
		return _loop_cache[lid]
	if lid == "crickets":
		_loop_cache[lid] = FaunaSounds.crickets_loop()
		return _loop_cache[lid]
	if lid.begins_with("res://"):  # a recorded loop (audio/planets/, tools/build_planet_sounds.py)
		_loop_cache[lid] = _file(lid, true)
		return _loop_cache[lid]
	var pcm: PackedFloat32Array = Synth.loop_pcm(lid)
	if pcm.is_empty():
		return null
	_loop_cache[lid] = Synth.MusicSynth.to_wav(pcm, true)
	return _loop_cache[lid]


## A recorded sound file (null when it is missing); a loop file plays round.
static func _file(path: String, loop: bool) -> AudioStream:
	var s: AudioStream = (ResourceLoader.load(path) as AudioStream) if ResourceLoader.exists(path) else null
	if s == null:
		push_error("[ambience] %s is missing" % path)
	elif loop and s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s


## The takes of a recorded one-shot: "res://dir/name.ogg" also brings name_2.ogg, name_3.ogg ... when they exist.
static func file_takes(path: String) -> Array:
	var list: Array = []
	var first: AudioStream = _file(path, false)
	if first == null:
		return list
	list.append(first)
	for n: int in range(2, 9):
		var more: String = "%s_%d.%s" % [path.get_basename(), n, path.get_extension()]
		if not ResourceLoader.exists(more):
			break
		list.append(ResourceLoader.load(more))
	return list


func _ensure_shot(snd: String) -> void:
	if snd.begins_with("res://"):
		if not _shot_cache.has(snd):
			_shot_cache[snd] = file_takes(snd)
		return
	if not snd.begins_with("amb_"):
		FaunaSounds.ensure()  # song / chirp / gull / frog live there
		return
	if _shot_cache.has(snd):
		return
	_shot_cache[snd] = _shot_list(snd)


static func _shot_list(snd: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(snd) & 0x7FFFFFFF
	var list: Array = []
	for v: int in 3:
		var pcm: PackedFloat32Array
		match snd:
			"amb_creak": pcm = Synth.creak(rng, v)
			"amb_geyser": pcm = Synth.geyser(rng)
			"amb_buoy": pcm = Synth.buoy_bell(v)
			"amb_devil": pcm = Synth.dust_devil(rng, v)
		list.append(Synth.MusicSynth.to_wav(pcm, false))
	return list


## [O051] The streams a bed (bed(id), read on the main thread) still needs, synthesised without
## touching the caches: pure maths, safe on a worker while the planet builds. adopt() files them.
static func synth_bed(b: Dictionary, have_loops: Dictionary, have_shots: Dictionary) -> Dictionary:
	var out: Dictionary = {"loops": {}, "shots": {}}
	if b.is_empty():
		return out
	for lid: String in b["loops"]:
		if lid == "crickets" or have_loops.has(lid):
			continue  # crickets come from FaunaSounds (its own task in the build)
		if lid.begins_with("res://"):
			var f: AudioStream = _file(lid, true)
			if f:
				out["loops"][lid] = f
			continue
		var pcm: PackedFloat32Array = Synth.loop_pcm(lid)
		if not pcm.is_empty():
			out["loops"][lid] = Synth.MusicSynth.to_wav(pcm, true)
	for e: Array in b["events"]:
		var snd: String = str(e[0])
		if snd.begins_with("res://") and not have_shots.has(snd):
			out["shots"][snd] = file_takes(snd)
		elif snd.begins_with("amb_") and not have_shots.has(snd):
			out["shots"][snd] = _shot_list(snd)
	return out


## Main thread: files synth_bed's streams (an entry made meanwhile wins).
static func adopt(made: Dictionary) -> void:
	for lid: String in made.get("loops", {}):
		if not _loop_cache.has(lid):
			_loop_cache[lid] = made["loops"][lid]
	for snd: String in made.get("shots", {}):
		if not _shot_cache.has(snd):
			_shot_cache[snd] = made["shots"][snd]


func _process(delta: float) -> void:
	if Audio.is_world_paused():  # [v8pause] runs while paused (PROCESS_MODE_ALWAYS): no fades, no birds
		return
	var dt: float = minf(delta, 0.25)
	var gone: Array[String] = []
	for lid: String in _loops:
		var l: Dictionary = _loops[lid]
		var p: AudioStreamPlayer = l["player"]
		var cur: float = move_toward(float(l["cur"]), float(l["w"]), dt / FADE_S)
		l["cur"] = cur
		if cur <= 0.001:
			if p.playing:
				p.stop()
			if float(l["w"]) <= 0.0:
				gone.append(lid)
			continue
		AudioVol.set_db(p, linear_to_db(cur) + LOOP_DB + duck_db)  # [qafix] crash fix: no per-frame volume churn
		if not p.playing:
			p.play(_rng.randf() * maxf(0.0, p.stream.get_length() - 0.1))
	for lid: String in gone:
		(_loops[lid]["player"] as Node).queue_free()
		_loops.erase(lid)
	if planet == "":
		return
	var events: Array = _bed["events"]
	for i: int in mini(_timers.size(), events.size()):
		_timers[i] -= dt
		if _timers[i] > 0.0:
			continue
		var e: Array = events[i]
		_timers[i] = _rng.randf_range(float(e[1]), float(e[2]))
		if _rng.randf() < lerpf(float(e[6]), float(e[7]), restoration):
			_fire(str(e[0]), float(e[3]), _rng.randf_range(float(e[4]), float(e[5])))


func _fire(snd: String, db: float, pitch: float) -> void:
	var own: bool = snd.begins_with("amb_") or snd.begins_with("res://")
	var list: Array = _shot_cache.get(snd, []) if own else Audio.streams_of(snd)
	if list.is_empty():
		return
	if snd.begins_with("res://") and not BeepGate.take("bed_" + snd, _min_gap):
		return  # a recorded call or creak stays rare (ambience.min_gap_s)
	var category: String = str(Fauna.SND_CAT.get(snd, ""))
	if category in ["call", "gull", "quack"]:
		var night: float = 1.0 if Audio.get_music_mood() == "night" else 0.0
		if not Fauna.bird_call_ok(night, snd):
			return
	var p: AudioStreamPlayer = _shots[_next_shot]
	_next_shot = (_next_shot + 1) % _shots.size()
	p.stream = list[Audio.pick_take(snd, list.size())]
	if snd.begins_with("res://"):
		db += _rng.randf_range(-2.0, 2.0) - 1.0  # (the +-3/1 below is kept for the old sounds)
	p.pitch_scale = pitch
	p.volume_db = db + _level_db + _rng.randf_range(-3.0, 1.0)
	p.play()
	if Audio.sound_log:
		Audio.sound_log.call("played", snd, BUS, p.volume_db, p.stream.get_length() / maxf(pitch, 0.05), str(p.stream.get_instance_id()), pitch)


func _exit_tree() -> void:
	for lid: String in _loops:
		(_loops[lid]["player"] as AudioStreamPlayer).stop()
	for p: AudioStreamPlayer in _shots:
		p.stop()
