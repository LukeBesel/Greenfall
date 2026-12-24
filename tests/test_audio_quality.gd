extends GutTest
## [v8snd] The sounds that play for minutes at a time, and the cat's sounds, must not make laptop
## speakers rattle: no clipping, no DC, little energy under 80 Hz, no raw single-sample spikes
## (crackle), and the purr no full-depth low chop (it read as a helicopter). The owner heard "a
## rattling noise constantly, like my speakers blew out": the start yard's dust wind (raw spikes,
## ~43 a second, and 57% of it under 80 Hz) and the purr (sub-200 Hz noise chopped 24 times a
## second at full scale). The full audit of every built-in sound is tools/check_audio.py.

const Synth := preload("res://audio/ambience_synth.gd")
const MusicSynth := preload("res://audio/music_synth.gd")
const RATE: int = 22050


## Share of energy under 80 Hz (4-pole Butterworth low-pass, against the whole signal).
static func _sub80(b: PackedFloat32Array) -> float:
	var w0: float = TAU * 80.0 / RATE
	var alpha: float = sin(w0) / (2.0 * 0.7071)
	var a0: float = 1.0 + alpha
	var c0: float = (1.0 - cos(w0)) / 2.0 / a0
	var c1: float = (1.0 - cos(w0)) / a0
	var d1: float = -2.0 * cos(w0) / a0
	var d2: float = (1.0 - alpha) / a0
	var x := b.duplicate()
	for _stage: int in 2:
		var x1: float = 0.0
		var x2: float = 0.0
		var y1: float = 0.0
		var y2: float = 0.0
		for i: int in x.size():
			var xi: float = x[i]
			var y: float = c0 * xi + c1 * x1 + c0 * x2 - d1 * y1 - d2 * y2
			x2 = x1
			x1 = xi
			y2 = y1
			y1 = y
			x[i] = y
	var lo: float = 0.0
	var tot: float = 0.0
	var mean: float = 0.0
	for i: int in b.size():
		mean += b[i]
	mean /= maxf(1.0, b.size())
	for i: int in b.size():
		lo += x[i] * x[i]
		tot += (b[i] - mean) * (b[i] - mean)
	return lo / maxf(tot, 1e-12)


## Single-sample steps over 6x the local (10 ms) average step, per second: raw spikes / crackle.
static func _spikes_per_s(b: PackedFloat32Array) -> float:
	var k: int = int(RATE * 0.01)
	var d := PackedFloat32Array()
	d.resize(b.size() - 1)
	for i: int in d.size():
		d[i] = absf(b[i + 1] - b[i])
	var run: float = 0.0
	for i: int in mini(k, d.size()):
		run += d[i]
	var n: int = 0
	var last: int = -1000
	for i: int in d.size():
		var j: int = i + int(k * 0.5)
		if j < d.size():
			run += d[j]
		if j - k >= 0 and j - k < d.size():
			run -= d[j - k]
		if d[i] > 6.0 * run / k and d[i] > 0.002 and i - last > int(RATE * 0.002):
			n += 1
			last = i
	return n / (b.size() / float(RATE))


static func _peak_dc(b: PackedFloat32Array) -> Vector2:
	var pk: float = 0.0
	var s: float = 0.0
	for i: int in b.size():
		pk = maxf(pk, absf(b[i]))
		s += b[i]
	return Vector2(pk, s / maxf(1.0, b.size()))


func _check_bed(n: String, b: PackedFloat32Array) -> void:
	var pd: Vector2 = _peak_dc(b)
	assert_lt(pd.x, 0.99, "%s does not clip (peak %.3f)" % [n, pd.x])
	assert_lt(absf(pd.y), 0.01, "%s has no DC (%.4f)" % [n, pd.y])
	var sub: float = _sub80(b)
	assert_lt(sub, 0.25, "%s: %.0f%% under 80 Hz (rumble small speakers rattle on)" % [n, sub * 100.0])
	var sp: float = _spikes_per_s(b)
	assert_lt(sp, 2.0, "%s: %.1f raw spikes a second (crackle)" % [n, sp])
	var jump: float = absf(b[b.size() - 1] - b[0])
	assert_lt(jump, 0.08, "%s loops without a click (seam step %.3f)" % [n, jump])


func test_ambience_beds_do_not_rattle() -> void:
	for lid: String in ["wind_dust", "wind_warm", "wind_sea", "wind_eerie"]:
		_check_bed(lid, Synth.loop_pcm(lid))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	_check_bed("leaves", Synth._level(Synth.wind(rng, 8.0, 0.8, 0.0, 0.0)))


func test_score_air_bed_is_not_rumble() -> void:
	var air: Dictionary = MusicSynth.build_all()["air"]
	assert_lt(_sub80(air["pcm"]), 0.3, "the score's air bed is not mostly sub-bass")


func test_film_impacts_leave_headroom_and_have_audible_aftershocks() -> void:
	for sound: String in ["engine_blast", "dome_break", "pod_crash", "bay_release", "hull_flex"]:
		var takes := Audio.streams_of(sound)
		assert_gt(takes.size(), 0, sound)
		if takes.is_empty():
			continue
		var pcm := _pcm_of(takes[0])
		var peak := _peak_dc(pcm)
		# Creaking plate is a quiet, steady sound: it has no hit to peak on.
		assert_between(peak.x, 0.25 if sound == "hull_flex" else 0.5, 0.72, sound)
		assert_lt(absf(peak.y), 0.01, sound)
		assert_lt(_sub80(pcm), 0.25, sound)
		assert_almost_eq(pcm[0], 0.0, 0.01, sound)
		assert_almost_eq(pcm[-1], 0.0, 0.01, sound)
		var at := 0.7 if sound == "engine_blast" else (0.49 if sound == "dome_break" else 0.23)
		var tail := pcm.slice(int(at * RATE), int((at + 0.07) * RATE))
		assert_gt(_peak_dc(tail).x, 0.012, sound)


func test_work_cues_have_headroom_and_little_sub_bass() -> void:
	for sound: String in ["bin_spill", "robot_start", "crunch", "roar", "impact"]:
		var takes: Array = Audio.streams_of(sound)
		assert_gte(takes.size(), 3, "%s varies between plays" % sound)
		for stream: AudioStream in takes:
			var pcm: PackedFloat32Array = _pcm_of(stream)
			assert_lt(_peak_dc(pcm).x, 0.75, "%s leaves headroom for other sources" % sound)
			assert_lt(_sub80(pcm), 0.25, "%s still reads on small speakers" % sound)


## A 30-minute recording of the real mix failed the sub-80 Hz rule in a third of its 10 s
## stretches: the bin's clunk (99% under 80 Hz, played at 0.6-0.8 of its pitch) was a 56-68 Hz
## thump at -17 dBFS that a laptop cannot play, and the bale's thunk, the press's hydraulic and
## groan and the detector's dig were mostly under 80 Hz too. Every one-shot now carries its
## weight where small speakers can play it.
func test_no_action_sound_is_mostly_under_80_hz() -> void:
	var worst: String = ""
	var worst_share: float = 0.0
	var n: int = 0
	for sound: String in Audio._sounds:
		for stream: Variant in Audio.streams_of(sound):
			var share: float = _sub80(_pcm_of(stream))
			n += 1
			if share > worst_share:
				worst_share = share
				worst = sound
			if share >= 0.3:
				fail_test("%s: %.0f%% of it is under 80 Hz" % [sound, share * 100.0])
	assert_gt(n, 100, "the built-in sounds were measured (%d takes)" % n)
	assert_lt(worst_share, 0.3, "the deepest sound (%s) still reads on small speakers" % worst)


## Raw single-sample steps are crackle. The arm's servo was a hard sawtooth (40-150 steps a
## second, on every scooped piece), the detector's dig set a new level on every sample, the beep
## jumped where its note changed.
func test_work_sounds_have_no_raw_spikes() -> void:
	for sound: String in ["servo", "dig", "beep", "clunk", "thunk", "hydraulic", "crunch", "bin_spill", "robot_start"]:
		for stream: AudioStreamWAV in Audio.streams_of(sound):
			assert_lt(_spikes_per_s(_pcm_of(stream)), 10.0, "%s has no crackle" % sound)


func _turns_reset() -> void:
	Audio._sting_last.clear()
	Audio._turn_wait = {}
	Audio._turn_free_s = -100.0


func _turn(event: String, t: float) -> bool:
	return Audio._turn_ask(event, t, {"sound": event, "pitch": 1.0, "db": 0.0})


func _played(t: float) -> String:
	return str(Audio._turn_due(t).get("event", ""))


## Seven upgrades bought in a row played seven stingers on top of each other.
func test_one_stinger_of_a_kind_at_a_time() -> void:
	_turns_reset()
	assert_true(_turn("upgrade", 100.0))
	assert_eq(_played(100.05), "", "it waits a moment for a bigger ask of the same instant")
	assert_eq(_played(100.2), "upgrade")
	assert_false(_turn("upgrade", 100.3), "the same stinger a moment later is dropped")
	assert_gte(SoundCfg.sting_gap("upgrade"), 0.5)
	assert_false(_turn("upgrade", 100.2 + SoundCfg.sting_gap("upgrade") + 0.01), "again inside its own turn: dropped, not played late")
	var after: float = 100.2 + float(SoundCfg._d("sting_turns")["gap_s"]) + 0.01
	assert_true(_turn("upgrade", after), "after the turn it may play again")
	assert_eq(_played(after + 0.2), "upgrade")
	_turns_reset()


## A base wakes just after Lumi lands: the arrival motif, a hex-clean stinger, a fanfare and the
## wake's own stinger came inside eight seconds. One musical event per turn (4 s).
func test_one_musical_event_per_turn_and_the_bigger_moment_is_kept() -> void:
	_turns_reset()
	var gap: float = float(SoundCfg._d("sting_turns")["gap_s"])
	assert_gte(gap, 4.0)
	# The first hex: its stinger and its fanfare are asked in the same instant. One plays: the fanfare.
	assert_true(_turn("hex_clean", 200.0))
	assert_true(_turn("fanfare", 200.0), "the bigger one takes the place of the smaller")
	assert_false(_turn("chime", 200.05), "a smaller one does not")
	assert_eq(_played(200.2), "fanfare")
	assert_eq(_played(200.3), "", "and only that one")
	# During the fanfare's turn: a chime, then the arrival motif, then a hex-clean stinger.
	assert_false(_turn("chime", 201.0), "a smaller one inside the turn is dropped (it would come seconds late, belonging to nothing)")
	assert_true(_turn("motif", 202.0), "a bigger moment is kept")
	assert_false(_turn("hex_clean", 203.0))
	assert_eq(_played(203.5), "", "nothing plays inside the turn")
	assert_eq(_played(200.2 + gap + 0.01), "motif", "the motif plays when the turn ends: late by a moment, never lost")
	# The wake's level-up, asked a second after the motif, plays one turn later; the level-ups the
	# wake itself causes round the base are the same stinger inside its own gap.
	var t_motif: float = 200.2 + gap + 0.01
	assert_false(_turn("wake", t_motif + 1.0), "(a wake asked inside the arrival motif's turn is the smaller of the two)")
	assert_true(_turn("wake", t_motif + gap + 0.5), "the wake's own stinger")
	assert_eq(_played(t_motif + gap + 0.7), "wake")
	assert_false(_turn("level_up", t_motif + gap + 2.0), "the hex levels a wake raises do not sound on it")
	_turns_reset()


## The milestone fanfare and the goal and far-base chimes landed in the same seconds as a stinger.
func test_fanfares_and_chimes_take_their_turn_with_the_stingers() -> void:
	var rank: Array = SoundCfg._d("sting_turns").get("rank", [])
	assert_true(rank.has("chime") and rank.has("fanfare"), "both have a rank")
	for f: String in ["res://scenes/slice_orbit.gd", "res://story/goals.gd", "res://planet/sites/far_yard.gd", "res://automation/outpost.gd", "res://story/bloom_finale.gd", "res://plants/hex_levels.gd", "res://story/objectives.gd"]:
		assert_true(FileAccess.get_file_as_string(f).contains("Audio.play_turn"), "%s plays its reward sound in turn" % f)


## A sound that waited for its turn plays later, from Audio's own _process: the sound log must
## still name the line that asked for it, or a hunt for a repeating sound finds no code.
func test_the_sound_log_keeps_the_asking_line_of_a_turn_taking_sound() -> void:
	var log: Node = (load("res://audio/sound_log.gd") as GDScript).new()
	autofree(log)
	log.from_override = "goals.gd:244"
	assert_eq(log._caller(), "goals.gd:244", "the line Audio noted when the sound was asked for")
	log.from_override = ""
	assert_ne(log._caller(), "goals.gd:244")


## The streak chime sounded on every renewal of a step (58 in a 15-minute scoop walk).
func test_the_streak_chime_is_for_a_new_step_only() -> void:
	var code: String = FileAccess.get_file_as_string("res://systems/events.gd")
	assert_true(code.contains("if tier > _streak_heard:"), "a step the running streak already reached does not chime again")
	assert_true(code.contains("_streak_heard = 0"), "a new streak chimes from its first step")


## The three big moments of the first hour each have a sound of their own: the workbench coming
## alive (it was the general chime, with the checklist's ding on top), a robot built, a base woken
## (it was the stinger of a hex levelling up).
func test_the_big_moments_have_a_sound_of_their_own() -> void:
	assert_gte(Audio.streams_of("bench_on").size(), 3, "the workbench coming alive")
	assert_gte(Audio.streams_of("robot_start").size(), 3, "a robot built")
	var rank: Array = SoundCfg._d("sting_turns").get("rank", [])
	assert_gt(rank.find("wake"), rank.find("level_up"), "a base waking ranks over a hex levelling up")
	assert_gt(rank.find("bench_on"), rank.find("chime"))
	assert_true(FileAccess.get_file_as_string("res://audio/music_director.gd").contains("\"wake\":"), "the wake has its own stinger")
	assert_true(FileAccess.get_file_as_string("res://planet/sites/hub_purpose.gd").contains("music_sting(\"wake\")"))
	assert_false(FileAccess.get_file_as_string("res://systems/camp/camp.gd").contains("Audio.play(\"chime\""), "the bench fix no longer plays the general chime")
	# The sound hangs on the lamp's own signal, so a far base's bench has it too.
	var hooks := MusicHooks.new()
	autofree(hooks)
	_turns_reset()
	hooks._on_bench_lit(null)
	assert_eq(Audio._turn_event, "bench_on", "a bench coming alive takes the turn with its own sound")
	var voices: int = Audio._voices_of(Audio.streams_of("bench_on"))
	hooks._on_bench_lit(null)
	assert_eq(Audio._voices_of(Audio.streams_of("bench_on")), voices, "asked twice for one beat: played once")
	assert_true(FileAccess.get_file_as_string("res://planet/sites/far_yard.gd").contains("play_turn_now(\"bench_on\""), "a far base's workbench has it too")
	assert_true(FileAccess.get_file_as_string("res://audio/music_hooks.gd").contains("YardArt.events.bench_lit.connect(_on_bench_lit)"))
	# The bench takes the turn at once: the checklist's ding, asked in the same instant before or
	# after it, does not sound.
	_turns_reset()
	assert_true(_turn("chime", 400.0), "the ding asked a frame before the bench")
	Audio.play_turn_now("bench_on", 1.0, -80.0)
	assert_true(Audio._turn_wait.is_empty(), "the bench took the turn: the waiting ding is gone")
	assert_false(_turn("chime", Time.get_ticks_msec() * 0.001 + 0.5), "and a ding just after it is dropped")
	_turns_reset()
	# The lamp is steady from 1.15 s: the bench's two notes start there, not before.
	var pcm: PackedFloat32Array = _pcm_of(Audio.streams_of("bench_on")[0])
	var quiet: float = 0.0
	for i: int in range(int(0.12 * RATE), int(0.48 * RATE)):
		quiet = maxf(quiet, absf(pcm[i]))
	var notes: float = 0.0
	for i: int in range(int(1.15 * RATE), int(1.6 * RATE)):
		notes = maxf(notes, absf(pcm[i]))
	assert_lt(quiet, 0.02, "dark and still between the latch and the lamp's first flicker")
	assert_gt(notes, 0.1, "the two notes come as the light holds")


## The world keeps running behind the ending film: a milestone fanfare, a CD-found beep and hotbar
## chimes sounded over WREN's last lines (the film track's find from the ending walk's log).
func test_reward_sounds_keep_quiet_while_the_ending_film_plays() -> void:
	VerdanceEnding.playing = true
	_turns_reset()
	var fan: int = Audio._voices_of(Audio.streams_of("fanfare"))
	Audio.game_t += 20.0
	Audio.play("fanfare", 1.0, -40.0)
	Audio.play("detector", 1.0, -40.0)
	assert_eq(Audio._voices_of(Audio.streams_of("fanfare")), fan, "no fanfare over the film")
	assert_eq(Audio._voices_of(Audio.streams_of("detector")), 0, "no CD beep over the film")
	Audio.music_sting("hex_clean")
	assert_true(Audio._turn_wait.is_empty(), "no stinger from the world")
	Audio.music_sting("first_sprout")
	assert_eq(str(Audio._turn_wait.get("event", "")), "first_sprout", "the film's own stinger plays")
	assert_false(Audio.film_holds("speech"), "WREN's blips stay")
	assert_false(Audio.film_holds("clink"), "the world's work sounds stay")
	VerdanceEnding.playing = false
	_turns_reset()
	Audio.game_t += 20.0
	Audio.play("fanfare", 1.0, -40.0)
	assert_gt(Audio._voices_of(Audio.streams_of("fanfare")), fan, "after the film the fanfare is back")


func test_flight_and_memory_cues_have_the_floor_until_the_pilot_lands() -> void:
	_turns_reset()
	Audio.game_t += 20.0
	assert_true(Audio._turn_ask("level_up", 10.0, {"sting": "level_up"}))
	Subtitles.film_hold(true)
	assert_eq(_played(10.2), "", "a level earned as Lumi boards cannot sound over the engines")
	assert_false(_turn("fanfare", 10.3), "work continues without incidental rewards")
	Audio.music_sting("robot_built")
	assert_true(Audio._turn_wait.is_empty())
	for sound: String in ["detector", "chime", "fanfare"]:
		Audio.play(sound, 1.0, -40.0)
		assert_ne(Audio._last_play.get(sound), Audio.game_t)
	for sound: String in ["blip", "charge", "roar", "whoosh", "thud", "steam", "clunk", "beep"]:
		assert_false(Audio.film_holds(sound), sound)
	for sound: String in ["chime", "fanfare"]:
		Audio.film_cue(sound, 1.0, -40.0)
		assert_eq(Audio._last_play.get("film:" + sound), Audio.game_t, "Core and Homecoming cues keep their beat")
	assert_true(Audio._turn_ask("motif", 10.4, {"sting": "motif"}))
	assert_eq(_played(10.6), "motif")
	Subtitles.film_hold(false)
	Audio.play("chime", 1.0, -40.0)
	assert_eq(Audio._last_play.get("chime"), Audio.game_t, "touchdown can sound on the release frame")
	_turns_reset()


## The envelope's strongest 15-45 Hz component, relative to its mean (a steady chop's depth).
static func _chop_depth(b: PackedFloat32Array) -> float:
	var hop: int = int(RATE / 400.0)
	var env := PackedFloat32Array()
	for i: int in int(b.size() / float(hop)):
		var s: float = 0.0
		for j: int in hop:
			s += b[i * hop + j] * b[i * hop + j]
		env.append(sqrt(s / hop))
	var mean: float = 0.0
	for e: float in env:
		mean += e
	mean /= maxf(1.0, env.size())
	var best: float = 0.0
	for f: int in range(15, 46):
		var re: float = 0.0
		var im: float = 0.0
		for i: int in env.size():
			var ph: float = TAU * f * i * hop / RATE
			re += (env[i] - mean) * cos(ph)
			im += (env[i] - mean) * sin(ph)
		best = maxf(best, 2.0 * sqrt(re * re + im * im) / env.size() / maxf(mean, 1e-9))
	return best


## [v10snd] Owner, third report: "cats still sound like helicopter". The purr (noise pulsed 25
## times a second) is gone; a petted cat gives a soft mew. No cat sound may beat steadily at
## 15-45 Hz (what a rotor is, whatever its pitch), and none is loud.
func test_cat_sounds_are_not_a_helicopter() -> void:
	var sounds: Dictionary = {}
	FaunaSounds._synth_all(sounds)
	assert_false(sounds.has("purr"), "the purr is gone")
	assert_true(sounds.has("mew") and sounds.has("meow"))
	for nm: String in ["mew", "meow"]:
		for st: AudioStreamWAV in sounds[nm]:
			var b: PackedFloat32Array = _pcm_of(st)
			assert_lt(_peak_dc(b).x, 0.2, "%s is soft" % nm)
			assert_lt(_sub80(b), 0.05, "%s has no sub-bass" % nm)
			assert_lt(_chop_depth(b), 0.15, "%s has no steady 15-45 Hz beat" % nm)
	# The check itself: the old purr's recipe (band noise, 25 Hz pulse at +-30%) must fail it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	var old := PackedFloat32Array()
	old.resize(int(1.2 * RATE))
	var lp: float = 0.0
	for i: int in old.size():
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.27
		old[i] = lp * (0.7 + 0.3 * sin(TAU * 25.0 * i / RATE))
	assert_gt(_chop_depth(old), 0.2, "the check catches a 25 Hz pulsed noise (the old purr)")
	assert_gte(SoundCfg.min_gap("mew"), 4.0, "mashing E can't make a cat mew non-stop")
	assert_eq(SoundCfg.bus_of("mew"), "Ambience")


## [wildlife] Verdance's own animals: rare, quiet, varied, no rumble and no rotor (the owner's
## history: rattling wind, a helicopter cat, too many birds, the same chirp over and over).
func test_native_animal_sounds_are_soft_and_varied() -> void:
	var sounds: Dictionary = {}
	FaunaNativeSounds.synth_all(sounds)
	var want: Dictionary = {"glasswing_call": 5, "skipper_click": 6, "mossback_tuck": 4, "longback_breath": 4}
	for nm: String in want:
		assert_true(nm in FaunaNativeSounds.NAMES, "%s is registered on Audio" % nm)
		var list: Array = sounds.get(nm, [])
		assert_gte(list.size(), int(want[nm]), "%s takes" % nm)
		var sigs: Dictionary = {}
		for st: AudioStreamWAV in list:
			sigs[hash(st.data)] = true
			var b: PackedFloat32Array = _pcm_of(st)
			assert_lt(_peak_dc(b).x, 0.13, "%s is soft" % nm)
			assert_lt(_sub80(b), 0.05, "%s has no sub-bass" % nm)
			if nm in ["glasswing_call", "longback_breath"]:  # the sustained ones (a tock or a patter is a transient)
				assert_lt(_chop_depth(b), 0.15, "%s has no steady 15-45 Hz beat" % nm)
			else:  # shorter than check_audio.py's ROTOR_STEADY_S: too short to be a steady beat
				assert_lt(st.get_length(), 1.2, "%s is short" % nm)
		assert_eq(sigs.size(), list.size(), "%s: every take differs" % nm)
		assert_eq(SoundCfg.bus_of(nm), "Ambience", "%s follows the Ambience slider" % nm)
		assert_gte(SoundCfg.min_gap(nm), 10.0, "%s can never sound often" % nm)
	assert_false(sounds.has("driftbell"), "driftbells are silent")
	assert_gte(SoundCfg.min_gap("longback_breath"), 60.0, "a longback breathes very rarely")


## The samples at RATE, mono: the synthesized sounds as they are, a recorded one (44.1 kHz WAV, or
## stereo Ogg) mixed down.
static func _pcm_of(st: AudioStream) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if not (st is AudioStreamWAV):
		var pb: AudioStreamPlayback = st.instantiate_playback()
		pb.start()
		var frames: PackedVector2Array = pb.mix_audio(1.0, int(st.get_length() * AudioServer.get_mix_rate()))
		for i: int in range(0, frames.size() - 1, 2):
			out.append((frames[i].x + frames[i].y + frames[i + 1].x + frames[i + 1].y) * 0.25)
		return out
	if (st as AudioStreamWAV).mix_rate == RATE * 2:
		for i: int in range(0, st.data.size() - 3, 4):
			out.append((st.data.decode_s16(i) + st.data.decode_s16(i + 2)) / 65536.0)
		return out
	out.resize(st.data.size() / 2)
	for i: int in out.size():
		out[i] = st.data.decode_s16(i * 2) / 32768.0
	return out


func test_master_has_a_small_speaker_high_pass() -> void:
	var found: bool = false
	for i: int in AudioServer.get_bus_effect_count(0):
		var fx: AudioEffect = AudioServer.get_bus_effect(0, i)
		if fx is AudioEffectHighPassFilter:
			found = true
			assert_between((fx as AudioEffectHighPassFilter).cutoff_hz, 30.0, 120.0, "master high-pass sits under the bass")
	assert_true(found, "Master has the high-pass from data/sound.json master_highpass_hz")


func test_cradle_drive_has_a_continuous_clean_loop() -> void:
	var voices := Audio.streams_of("cradle_drive")
	assert_eq(voices.size(), 1)
	if voices.is_empty():
		return
	var drive := voices[0] as AudioStreamWAV
	assert_eq(drive.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(drive.loop_begin, 0)
	var samples := _pcm_of(drive)
	assert_almost_eq(float(drive.loop_end) / drive.mix_rate, float(samples.size()) / RATE, 0.001)
	_check_bed("cradle_drive", samples)
