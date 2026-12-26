extends WakeAct
## The old loudspeakers on a mast come on: a crackle, a tuner sliding through static and scraps, a
## line of some recording nobody switched off, then a few seconds of a tune, thin and far. The lamps
## nod with it. The horns stay up afterwards, silent.
## The tune is one Lumi owns, or the song that is on already, picked up where it is. It follows the
## music slider, and the score and songs step aside for it and come back.
## opts: "tune"    a song id (data/songs.json), "" for none; left out: any he has
##       "says"    lines, one of which is heard (by base); [] for none
##       "horns"   how many (3), "height" metres up, "color" of the bells
##       "pole"    true: a pole of its own beside the wake spot, as any landmark that is no mast gets
##       "side"    which side of the spot it stands: -1 left, 1 right
##       "tune_db" trim

const STAYS: bool = true
const LASTS_S: float = 8.6
const BUS: String = "OldSpeaker"
const TUNER_S: float = 0.7      # the static starts to slide
const LINE_S: float = 2.2
const HUSH_S: float = 1.3
const TUNE_S: float = 3.4
const TUNE_OUT_S: float = 7.4
const SCRAPS: Array[Vector2] = [Vector2(1.15, 0.22), Vector2(1.75, 0.61), Vector2(2.3, 0.4)]  # when, how far into the song
const SCRAP_S: float = 0.32
const NEAR_M: float = 16.0      # full level this close to the horns
const POLE_M: float = 5.4
const HUSH_ID: String = "wake_radio"
const LINES: Array[String] = [  # l10n
	"...tomorrow dry, the day after dry, and that is the end of the weather.",  # l10n
	"...would the owner of a small grey dog please come to the gate. He has opened it.",  # l10n
	"...the four o'clock is late. The three o'clock is also late. Please share the bench.",  # l10n
	"...light wind, some cloud, and one lost umbrella, last seen heading east.",  # l10n
]

var _horns: Node3D
var _speaker := Vector3.ZERO       # world
var _lens: StandardMaterial3D
var _glow: OmniLight3D
var _lamps: Array[OmniLight3D] = []
var _lamp_e: Array[float] = []
var _lamps_seen: bool = false
var _static: AudioStreamPlayer
var _tune: AudioStreamPlayer
var _song: String = ""
var _path: String = ""             # being read in the background
var _hushed: bool = false
var _said: bool = false
var _tuned: bool = false
var _scrap: int = 0
var _over: bool = false


func begin() -> void:
	_build()
	sound("wake_radio_on", _speaker, 0.8, -4.0) or sound("clunk", _speaker, 0.7, -8.0)
	_bus()
	_static = _player()
	var noise: Array = Audio.streams_of("tv_static") if Audio.has_sound("tv_static") else []
	if not noise.is_empty() and noise[0] is AudioStreamWAV:
		var w: AudioStreamWAV = (noise[0] as AudioStreamWAV).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		_static.stream = w
		_static.play()
	_tune = _player()
	_song = _pick()
	if _song != "":
		_path = Tunes.path(_song)
		if ResourceLoader.exists(_path):
			ResourceLoader.load_threaded_request(_path)
		else:
			_path = ""


func rest() -> void:
	_build()
	_over = true
	_nod(0.0)


func step(_dt: float) -> void:
	if _over:
		return
	if t >= seconds():
		_quiet()
		return
	_read_song()
	_hiss()
	_line()
	_play()
	_nod(_beat())


func done() -> bool:
	return _over


func seconds() -> float:
	return LASTS_S


func _exit_tree() -> void:
	_quiet()


## Back to how it was: also when the moment is cut short.
func _quiet() -> void:
	if _over:
		return
	_over = true
	if _hushed:
		_hushed = false
		Audio.unhush_music(HUSH_ID)
	for p: AudioStreamPlayer in [_static, _tune]:
		if is_instance_valid(p):
			p.stop()
			p.queue_free()
	for i: int in _lamps.size():
		if is_instance_valid(_lamps[i]):
			_lamps[i].light_energy = _lamp_e[i]
	_lamps.clear()
	_nod(0.0)
	if _path != "":  # still being read: take it, or the loader keeps it
		ResourceLoader.load_threaded_get(_path)
		_path = ""


# --- What is heard ------------------------------------------------------------------------------

## The horns' own bus: no lows, no highs. Straight to Master, since the music buses are faded out
## while it plays; _music_db() puts the music slider back in.
static func _bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, "Master")
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 620.0
	AudioServer.add_bus_effect(i, low)
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 2700.0
	AudioServer.add_bus_effect(i, high)
	var far := AudioEffectReverb.new()
	far.room_size = 0.55
	far.wet = 0.16
	far.predelay_msec = 60.0
	AudioServer.add_bus_effect(i, far)


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	p.volume_db = -80.0
	add_child(p)
	return p


func _far_db() -> float:
	return -20.0 * log(maxf(Audio.listener_distance(_speaker), NEAR_M) / NEAR_M) / log(10.0)


func _music_db() -> float:
	if not Audio.music_enabled:
		return -80.0
	return linear_to_db(maxf(Settings.music_volume, 0.0001)) + SoundCfg.bus_trim_db("Songs") + SoundCfg.duck("music_db", -7.0) * Audio.get_duck() \
		+ float(Tunes.cfg().get("song_db", -7.0)) + Tunes.trim_db(_song) + float(opt("tune_db", 4.0)) + _far_db()  # the filters take that much away


## The song that is on (it moves into the horns and back out), else one he owns. "" when a film or
## somebody else has the music, or a scratched CD is having its only play.
func _pick() -> String:
	var want: String = str(opt("tune", "*"))
	var td: Node = Tunes.director()
	if want == "" or td == null or Audio.is_music_hushed() or bool(td.call("scratch_busy")):
		return ""
	var on: String = Tunes.now_playing()
	if want != "*":
		return want if Tunes.has_file(want) and (Tunes.is_found(want) or want == on) else on
	if on != "":
		return on
	var own: Array[String] = Tunes.found()
	return own[(site * 5 + 2) % own.size()] if not own.is_empty() else ""


func _read_song() -> void:
	if _path == "":
		return
	var st: int = ResourceLoader.load_threaded_get_status(_path)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var got: Resource = ResourceLoader.load_threaded_get(_path) if st == ResourceLoader.THREAD_LOAD_LOADED else null
	_path = ""
	if got is AudioStream:
		_tune.stream = got
	else:
		_song = ""


## The static: up with a crackle, sliding about while somebody turns the dial, low under the tune.
func _hiss() -> void:
	if _static.stream == null:
		return
	var level: float = smoothstep(0.0, 0.25, t) * lerpf(1.0, 0.16, smoothstep(TUNE_S - 0.7, TUNE_S + 0.4, t))
	level = maxf(level, 0.5 * smoothstep(TUNE_OUT_S - 0.3, TUNE_OUT_S + 0.2, t)) * (1.0 - smoothstep(seconds() - 0.7, seconds() - 0.1, t))
	if _scrap > 0 and t < SCRAPS[_scrap - 1].x + SCRAP_S and _tune.stream != null:
		level *= 0.35
	var slide: float = clampf((t - TUNER_S) / (TUNE_S - TUNER_S), 0.0, 1.0)
	_static.pitch_scale = 1.0 + 0.45 * sin(slide * TAU * 1.5) * (1.0 - slide)
	AudioVol.set_db(_static, linear_to_db(maxf(level * Settings.sfx_volume, 0.0001)) - 9.0 + _far_db())
	if _scrap < SCRAPS.size() and t >= SCRAPS[_scrap].x:
		_scrap += 1
		if _tune.stream != null:
			_tune.pitch_scale = [0.94, 1.07, 0.98][_scrap - 1]
			_tune.play(_tune.stream.get_length() * SCRAPS[_scrap - 1].y)
		else:
			sound("wake_radio_scrap", _speaker, 1.0, -8.0) or sound("radio", _speaker, 0.8 + 0.2 * _scrap, -12.0)


func _line() -> void:
	if _said or t < LINE_S:
		return
	_said = true
	var says: Array = opt("says", LINES)
	if not says.is_empty():
		Subtitles.say(tr(str(says[site % says.size()])))


func _play() -> void:
	if _song == "" or _tune.stream == null:
		return
	# The score's own stinger for the wake goes first: a hush would swallow it.
	if not _hushed and t >= HUSH_S and float(moment.get("t")) > float(moment.plan.get("sting_s", 0.0)) + 0.4:
		_hushed = true
		Audio.hush_music(HUSH_ID)
	var gain: float = 0.0
	if t < TUNE_S:
		var since: float = t - SCRAPS[_scrap - 1].x if _scrap > 0 else INF
		gain = 0.55 * smoothstep(0.0, 0.06, since) * (1.0 - smoothstep(SCRAP_S - 0.08, SCRAP_S, since))
		if gain <= 0.0 and _tune.playing and since > SCRAP_S:
			_tune.stop()
	else:
		if not _tuned:
			_tuned = true
			_tune.pitch_scale = 1.0
			_tune.play(_place())
		gain = smoothstep(TUNE_S, TUNE_S + 0.9, t) * (1.0 - smoothstep(TUNE_OUT_S - 0.9, TUNE_OUT_S, t))
		if t > TUNE_OUT_S and _tune.playing:
			_tune.stop()
		if t > TUNE_OUT_S - 1.0 and _hushed:
			_hushed = false
			Audio.unhush_music(HUSH_ID)
	AudioVol.set_db(_tune, maxf(-80.0, linear_to_db(maxf(gain, 0.0001)) + _music_db()))


## Where the song that is on has got to; any other from its middle.
func _place() -> float:
	var td: Node = Tunes.director()
	if td != null and Tunes.now_playing() == _song:
		return float(td.call("position"))
	return _tune.stream.get_length() * 0.36


# --- The lamps ----------------------------------------------------------------------------------

## 0..1, a slow swell on every second beat while the tune is on.
func _beat() -> float:
	if not _tuned:
		return 0.25 * smoothstep(0.0, 0.6, t)
	var on: float = smoothstep(TUNE_S, TUNE_S + 0.8, t) * (1.0 - smoothstep(TUNE_OUT_S - 0.8, TUNE_OUT_S, t))
	var hz: float = clampf(Tunes.bpm_of(_song) / 120.0, 0.4, 0.9)
	return lerpf(0.25, 0.5 if Settings.calm_light() else 0.5 + 0.5 * cos((t - TUNE_S) * TAU * hz), on)


func _nod(k: float) -> void:
	if _lens:
		_lens.emission_energy_multiplier = 0.5 + 2.4 * k
	if is_instance_valid(_glow):
		_glow.light_energy = 1.5 * k
		_glow.visible = k > 0.01
	if _over or not _tuned:
		return
	if not _lamps_seen:  # once they are fully up (HubLandmarkNode.WAKE_S)
		var lm: HubLandmarkNode = _landmark()
		if lm != null and lm.waking():
			return
		_lamps_seen = true
		if lm == null:
			return
		for c: Node in lm.get_children():
			if c is OmniLight3D:
				_lamps.append(c)
				_lamp_e.append((c as OmniLight3D).light_energy)
	var on: float = smoothstep(TUNE_S, TUNE_S + 0.8, t) * (1.0 - smoothstep(TUNE_OUT_S - 0.8, TUNE_OUT_S, t))
	for i: int in _lamps.size():
		if is_instance_valid(_lamps[i]):
			_lamps[i].light_energy = _lamp_e[i] * lerpf(1.0, 0.55 + 0.45 * k, on)


# --- The horns ----------------------------------------------------------------------------------

func _landmark() -> HubLandmarkNode:
	var p: Node = purpose.sm.prefab(site)
	var todo: Array[Node] = []
	if p:
		todo.append(p)
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is HubLandmarkNode:
			return n
		todo.append_array(n.get_children())
	return null


func _build() -> void:
	var lm: HubLandmarkNode = _landmark()
	var count: int = clampi(int(opt("horns", 3)), 1, 4)
	var b := KitMesh.Builder.new(640 + site, {"main": opt("color", "#b9b39c"), "accent": "#6d7466"}, "repaired")
	_horns = Node3D.new()
	_horns.name = "Horns"
	add_child(_horns)
	var y: float
	var r: float
	var yaws: Array
	if lm != null and lm.kind == "radio_mast" and not bool(opt("pole", false)):
		_horns.global_transform = lm.global_transform
		var h: float = float(HubLandmarks.kind_cfg("radio_mast", lm.planet).get("height", 26.0))
		y = float(opt("height", h * 0.49))  # over the tripod's collar, under the deck
		r = lerpf(0.78, 0.34, clampf((y - 2.4) / (h - 2.4), 0.0, 1.0))
		yaws = [38.0, -62.0, 150.0, -140.0]
	else:
		_horns.global_transform = _pole_place()
		y = float(opt("height", POLE_M))
		r = 0.075
		yaws = [155.0, -120.0, 60.0, -30.0]
		_pole(b, y)
	var size: float = 1.25 if r > 0.2 else 0.85
	b.cyl("paint:frame", r + 0.05, 0.34, KitMesh.xf(Vector3(0, y - 0.17, 0)), 0.03, 16)
	for a: float in [0.0, PI]:  # the clamp's two ears
		var ear: Vector3 = Vector3(cos(a), 0, sin(a)) * (r + 0.07) + Vector3(0, y, 0)
		b.box("paint:frame", Vector3(0.1, 0.26, 0.08), KitMesh.xf(ear), 0.015)
	for k: int in count:
		_horn(b, Basis(Vector3.UP, deg_to_rad(yaws[k])), Vector3(0, y + (0.05 if k % 2 == 0 else -0.05), 0), r, size, k)
	# The amplifier under them, with its lamp and the lead that runs down to it.
	var front := Basis(Vector3.UP, deg_to_rad(52.0 if r > 0.2 else 110.0))  # clear of the mast's ladder
	var box_y: float = y - 1.05 * size
	var at := func(p: Vector3) -> Transform3D: return Transform3D(front, front * (p + Vector3(0, 0, r)) + Vector3(0, box_y, 0))
	b.box("paint:accent", Vector3(0.46, 0.58, 0.26) * size, at.call(Vector3(0, 0, 0.17 * size)), 0.03, 2)
	b.box("paint:frame", Vector3(0.52, 0.05, 0.32) * size, at.call(Vector3(0, 0.31, 0.18) * size), 0.012)
	for v: int in 4:
		b.box("dark_steel", Vector3(0.26, 0.018, 0.02) * size, at.call(Vector3(0, -0.2 + v * 0.045, 0.302) * size), 0.004)
	for x: float in [-0.12, 0.12]:
		b.add("steel", KitMesh.bevel_cylinder(0.03 * size, 0.03 * size, 0.006, 10), (at.call(Vector3(x, -0.02, 0.3) * size) as Transform3D) * KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0)))
	b.box("paint:frame", Vector3(0.3, 0.17, 0.03) * size, at.call(Vector3(0, 0.14, 0.305) * size), 0.012)
	b.tube("rubber", PackedVector3Array([front * Vector3(0.12, 0, r + 0.1) + Vector3(0, y - 0.1, 0), front * Vector3(0.2, 0, r + 0.2) + Vector3(0, y - 0.45 * size, 0),
		front * Vector3(0.1, 0, r + 0.15) + Vector3(0, box_y + 0.28 * size, 0)]), 0.018, 6, 0.12)
	b.tube("rubber", PackedVector3Array([front * Vector3(-0.1, 0, r + 0.1) + Vector3(0, box_y - 0.27 * size, 0), front * Vector3(-0.05, 0, r + 0.035) + Vector3(0, box_y - 0.7, 0),
		front * Vector3(-0.05, 0, (r + 0.04) * 1.04) + Vector3(0, maxf(0.4, box_y - 5.0), 0)]), 0.018, 6, 0.1)
	var body: MeshInstance3D = KitMesh.instance(b, "repaired", true)
	body.visibility_range_end = 180.0
	_horns.add_child(body)
	var dial := MeshInstance3D.new()
	var bm := KitMesh.Builder.new(1, {}, "repaired")
	bm.box("glass", Vector3(0.24, 0.11, 0.02) * size, at.call(Vector3(0, 0.14, 0.318) * size), 0.008)
	dial.mesh = bm.commit()
	_lens = KitMat.trim("warm", true, 1.0).duplicate()
	dial.material_override = _lens
	dial.visibility_range_end = 120.0
	_horns.add_child(dial)
	_glow = OmniLight3D.new()
	_glow.light_color = KitMat.GLOW["warm"]
	_glow.omni_range = 4.5
	_glow.shadow_enabled = false
	_glow.position = (at.call(Vector3(0, 0.2, 0.9)) as Transform3D).origin
	_glow.visible = false
	_horns.add_child(_glow)
	_speaker = _horns.global_transform * Vector3(0, y, 0)


## One reflex horn on its bracket: the bell, a rolled rim, the cone inside it, the driver behind.
func _horn(b: KitMesh.Builder, yaw: Basis, hub: Vector3, r: float, s: float, k: int) -> void:
	var tip: Basis = yaw * Basis(Vector3.RIGHT, deg_to_rad(9.0 + 3.0 * k))   # a little down, never two alike
	var root: Vector3 = hub + yaw * Vector3(0, 0, r)
	var back: Vector3 = root + yaw * Vector3(0, 0, 0.3 * s)
	b.rod("paint:frame", hub + yaw * Vector3(0, 0, r - 0.02), back, 0.035 * s, 8)
	# Along its own +y: the driver, the throat, the flare.
	var ax := Transform3D(tip * Basis(Vector3.RIGHT, PI * 0.5), back)
	var bell := PackedVector3Array()
	var inner := PackedVector3Array()
	for i: int in 10:
		var u: float = float(i) / 9.0
		var y: float = lerpf(0.1, 0.68, u)
		var w: float = 0.085 + 0.3 * pow(u, 2.3) + 0.05 * u
		bell.append(Vector3(w * s, y * s, 1.0 if i == 9 else 0.0))
		inner.append(Vector3((w - 0.012) * s, y * s, 0.0))
	inner.reverse()
	bell.append(Vector3(0.452 * s, 0.685 * s, 1))
	bell.append(Vector3(0.452 * s, 0.705 * s, 1))
	bell.append(Vector3(0.425 * s, 0.71 * s, 1))
	bell.append_array(inner)
	b.add("paint:main", KitMesh.lathe(bell, 28), ax)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.2 * s, 0), Vector3(0.075 * s, 0.22 * s, 0), Vector3(0.11 * s, 0.4 * s, 0),
		Vector3(0.12 * s, 0.5 * s, 1), Vector3(0.09 * s, 0.56 * s, 0), Vector3(0, 0.585 * s, 0)]), 18), ax)
	b.add("paint:accent", KitMesh.bevel_cylinder(0.125 * s, 0.2 * s, 0.025, 18), ax * KitMesh.xf(Vector3(0, -0.09 * s, 0)))
	b.add("paint:frame", KitMesh.bevel_cylinder(0.105 * s, 0.06 * s, 0.012, 16), ax * KitMesh.xf(Vector3(0, 0.1 * s, 0)))
	# The bracket: a strap each side of the throat, bolted through.
	for x: float in [-1.0, 1.0]:
		b.box("steel", Vector3(0.02, 0.3, 0.055) * s, ax * KitMesh.xf(Vector3(x * 0.14 * s, 0.1 * s, 0)), 0.005)
		b.add("steel", KitMesh.bolt(0.024 * s, 0.022 * s), ax * KitMesh.xf(Vector3(x * 0.15 * s, 0.18 * s, 0), Vector3(0, 0, -90.0 * x)))
	b.box("steel", Vector3(0.3, 0.02, 0.055) * s, ax * KitMesh.xf(Vector3(0, -0.1 * s, 0)), 0.005)


func _pole(b: KitMesh.Builder, y: float) -> void:
	b.cyl("concrete", 0.3, 0.16, KitMesh.xf(Vector3(0, -0.04, 0)), 0.03, 8)
	b.cyl("paint:frame", 0.14, 0.05, KitMesh.xf(Vector3(0, 0.12, 0)), 0.012, 14)
	for k: int in 4:
		b.add("steel", KitMesh.bolt(0.02, 0.03), KitMesh.xf(Basis(Vector3.UP, TAU * k / 4.0) * Vector3(0.105, 0.17, 0)))
	b.cyl("paint:pipe", 0.075, 2.1, KitMesh.xf(Vector3(0, 0.14, 0)), 0.01, 14)
	b.cyl("paint:frame", 0.09, 0.09, KitMesh.xf(Vector3(0, 2.18, 0)), 0.015, 14)
	b.cyl("paint:pipe", 0.062, y + 0.3 - 2.2, KitMesh.xf(Vector3(0, 2.2, 0)), 0.01, 14)
	b.cyl("paint:frame", 0.075, 0.05, KitMesh.xf(Vector3(0, y + 0.29, 0)), 0.02, 14)
	b.box("hazard", Vector3(0.17, 0.32, 0.012), KitMesh.xf(Vector3(0, 1.45, 0.08)), 0.004)


## Beside the wake spot, on whatever is stood on there, away from the pad's side.
func _pole_place() -> Transform3D:
	var first: float = signf(float(opt("side", -1.0)))
	var best: Transform3D = global_transform * Transform3D(Basis(), Vector3(first * 2.7, 0, 0.5))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for x: float in [2.7 * first, -2.7 * first, 3.6 * first, -3.6 * first]:
		var p: Vector3 = global_transform * Vector3(x, 0, 0.5)
		var chest: Vector3 = foot + up * 1.3
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + (p - foot) * 1.15, PhysLayers.WORLD)).is_empty():
			continue
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + up * 2.5, p - up * 2.0, PhysLayers.WORLD))
		if hit.is_empty() or absf(((hit["position"] as Vector3) - foot).dot(up)) > 0.9:
			continue  # over the edge, or on top of something
		best.origin = hit["position"]
		return best
	return best
