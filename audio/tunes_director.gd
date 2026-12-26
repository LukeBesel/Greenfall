extends Node
## [tunes] Plays the owner's songs (systems/tunes.gd) on their own "Songs" bus, next to the synth
## score (audio/music_director.gd). A child of the Audio autoload ("TunesDirector").
##
## Contexts (set_context):
## - "menu": the title playlist, crossfading between different tracks.
## - "intro": The Fall of LM-1 from the intro's first frame (intro_start), paused with the
##   cinematic (set_paused), faded out at the landing (intro_land).
## - "play": the background shuffle. Owned songs that fit the planet and the moment, one at a time,
##   with quiet gaps (only the ambience bed) between them. Story moods (cinematic, homecoming) hand
##   the music back to the synth score. The radio (set_radio) overrides it: one song on repeat,
##   or the whole collection shuffled back to back with crossfades. A repeat fades at the seam
##   without overlapping its own tail. [v10snd] Before the first CD
##   is found (Tunes.first_cd_found) only the landing radio's own CD plays (Tunes.radio_disc); finding it plays its song at once (play_now).
## While a song plays or the shuffle owns the silence, the synth score is hushed
## (Audio.tunes_hush), so the two never play over each other. When no song file fits, nothing is
## hushed and the synth score plays as before (the fallback).
## Real time, so the autoplay time scale never speeds songs up. Nothing plays while the loading
## screen is up.

signal song_started(id: String)
## A scratched CD spends its one listen on start. The finish signal plays the break effect.
signal scratch_started(id: String)
signal scratch_finished(id: String)

const BUS: String = "Songs"
const SONG_DB: float = -7.0  # fallback for cfg "song_db": the songs are mastered much louder than the synth score
const END_FADE_S: float = 0.25
const THEMED: Array[String] = ["explore", "base", "night"]

var context: String = "none"
var radio: String = ""  # "" (background), "shuffle", "off" (stopped) or a song id
var paused: bool = false
# Independent of the intro pauser and Audio's world/menu holds.
var listening_paused := false
var _resume_after_menu := false
## Pre-Glim: the CD player's songs come from the CD player, softer far from it.
# A world can unload while the shared music deck keeps playing. CD finds
# can set the listener even in a yard with no radio to clear it on exit.
var radio_source: Node3D:
	get:
		return radio_source if is_instance_valid(radio_source) else null
var listener: Node3D:
	get:
		return listener if is_instance_valid(listener) else null
var gap_left: float = 0.0
var recent: Array[String] = []
var rng := RandomNumberGenerator.new()
## Tests drive tick() by hand and run without the loading screen.
var manual: bool = false
var hush: bool = false
var scratch: String = ""  # the scratched CD playing its one play
## The title screen's songs (set_menu_pool): a random one each time, crossfading to the next.
var menu_pool: Array[String] = []
var menu_first: String = ""  # plays first (the main theme on the very first launch)
var menu_main_weight: float = 1.0
var _scratch_t: float = 0.0
var _scratch_waiting := ""
var _scratch_in_rubble := false
var _scratch_owner: Dictionary = {}
var _case_in_transit := false
var _first_waiting := ""
var _intro_waiting := ""
## [v6sound] A story moment's song ("launch", "ending", "base_restored") playing once over the shuffle.
var moment: String = ""
var _moment_id: String = ""
var _ending_played: bool = false
var _crackle: AudioStreamPlayer

var _p: Array[AudioStreamPlayer] = []
var _slot: Array[Dictionary] = []  # per player: id, t, len, gain, target, rate, db
var _main: int = 0
var _last_us: int = 0
var _was_loading: bool = false
var _pool_t: float = 0.0
var _pool_ok: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DevHooks.seed_rng(rng, "tunes")
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.name = "Song%d" % i
		add_child(p)
		_p.append(p)
		_slot.append(_empty())
	_crackle = AudioStreamPlayer.new()
	_crackle.bus = BUS
	_crackle.name = "Crackle"
	_crackle.stream = crackle_stream()
	add_child(_crackle)
	_last_us = Time.get_ticks_usec()


## A gentle disc crackle: a soft hiss with a few pops and two skips (the scratched CD starting).
static func crackle_stream() -> AudioStreamWAV:
	var rate: int = 22050
	var n: int = int(rate * 1.6)
	var rng_ := RandomNumberGenerator.new()
	rng_.seed = 7171
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / rate
		lp += (rng_.randf_range(-1.0, 1.0) - lp) * 0.3
		var env: float = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(1.1, 1.6, t))
		var v: float = lp * 0.05 * env
		if rng_.randf() < 0.0016:
			v += rng_.randf_range(-0.55, 0.55) * env
		for skip: float in [0.42, 0.78]:
			if t > skip and t < skip + 0.03:
				v += sin(TAU * 1900.0 * t) * 0.12 * (1.0 - (t - skip) / 0.03)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


## A scratched CD's one play: the other music fades out, a crackle, the song once, then it breaks.
func play_once(id: String, in_rubble: bool = false) -> bool:
	if context != "play" or scratch_busy() or Tunes.scratch_muted():
		return false
	if not Tunes.can_play_scratched(id, in_rubble) or Tunes.stream(id) == null:
		return false
	_listen(false)
	_scratch_in_rubble = in_rubble
	_scratch_owner = Tunes.st()
	_scratch_waiting = id
	return _start_blocked() or _start_scratch()


func scratch_busy() -> bool:
	return scratch != "" or _scratch_waiting != ""


## Only a successful rocket handoff can move a request to a different
## library. The locker carries the physical case, never a find left in
## rubble. Nothing is spent or written to the save until the stream starts.
func carry_case_request(source: Variant) -> void:
	if _scratch_waiting.is_empty():
		return
	if _scratch_in_rubble or not is_same(source, _scratch_owner) or not Tunes.can_play_scratched(_scratch_waiting):
		_finish_scratch()
		return
	_scratch_owner = Tunes.st()
	_case_in_transit = true  # includes the frame before the deferred loader


func _start_scratch() -> bool:
	var id := _scratch_waiting
	_scratch_waiting = ""
	# A line, pause or loading screen can outlive the world that requested the listen.
	var same_world := is_same(_scratch_owner, Tunes.st())
	_scratch_owner = {}
	if not same_world or Tunes.scratch_muted() or not Tunes.can_play_scratched(id, _scratch_in_rubble):
		return false
	scratch = id
	if not _start(id, 1.6):
		scratch = ""
		return false
	if scratch != id:
		return true  # a song_started listener already stopped it
	moment = ""
	_moment_id = ""
	_first_waiting = ""
	_scratch_t = 0.0
	_crackle.play()
	print("[tunes] scratched CD: %s (last play)" % scratch)
	scratch_started.emit(scratch)
	# The copy is spent. Write that now (on the autosave's worker thread): a crash before
	# the next minute's autosave must not hand back a disc that has already been heard.
	if not manual and scratch == id:
		SaveManager.save_game(true, true)
	return true


func _finish_scratch() -> void:
	_case_in_transit = false
	_scratch_waiting = ""
	_scratch_owner = {}
	if scratch == "":
		return  # cancelling a request never spends the CD or plays a break effect
	var id: String = scratch
	scratch = ""
	_crackle.stop()
	_fade_all(1.2)
	print("[tunes] scratched CD broke: %s" % id)
	scratch_finished.emit(id)
	if context == "play" and radio == "":
		_start_gap(false)


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _p:
		p.stop()
		p.stream = null
	Tunes.clear_cache()  # static caches would outlive the scene tree at quit


static func _empty() -> Dictionary:
	return {"id": "", "t": 0.0, "len": 0.0, "gain": 0.0, "target": 0.0, "rate": 1.0}


# --- Public ------------------------------------------------------------------------------

## "menu", "intro", "play" or "none".
func set_context(c: String) -> void:
	if c == context:
		return
	_listen(false)
	context = c
	if c != "intro":
		_intro_waiting = ""
	if c != "play":
		_first_waiting = ""
		if c != "none" or not _case_in_transit:
			_finish_scratch()
	print("[tunes] context %s" % c)
	if c == "play":
		_case_in_transit = false
		_start_gap(true)  # [v10snd] after the landing no song at all until the first CD (Tunes.pick_next)
	elif c != "intro":
		_fade_all(1.5)


## The CD player / Glim: "" (background), "shuffle" or an owned song id.
func set_radio(mode: String, restoring: bool = false) -> void:
	if restoring and not _scratch_waiting.is_empty():
		# Unbinding and restoring a yard's deck are not player selections.
		radio = mode
		return
	_listen(false)
	if mode == radio and not scratch_busy():
		return
	radio = mode
	print("[tunes] CD player: %s" % (mode if mode != "" else "off"))
	_finish_scratch()
	# An explicit radio choice takes over from the first-CD or story cue immediately.
	moment = ""
	_moment_id = ""
	_first_waiting = ""
	if mode == "":
		_fade_all(2.0)
		_start_gap(true)
	elif mode == Tunes.OFF:  # [v10snd] Stop
		_fade_all(1.5)
	elif mode == current():
		return  # keep the same playhead even if the user selected it in a paused menu
	elif context != "play" or _start_blocked():
		_fade_all(0.3)  # _drive_radio will start the selected mode once clear
	else:
		var id: String = Tunes.pick_any(recent, rng) if mode == Tunes.SHUFFLE else mode
		_select_radio_song(id)


func _select_radio_song(id: String) -> void:
	# A song may still be fading from the last selection. Bring that player back up in place.
	for i: int in _slot.size():
		var slot: Dictionary = _slot[i]
		if id != "" and slot["id"] == id:
			_fade_all(1.5)
			slot["target"] = 1.0
			_main = i
			# Heard again: the shuffle must not pick it straight after.
			if recent.is_empty() or recent[recent.size() - 1] != id:
				recent.append(id)
			while recent.size() > 6:
				recent.remove_at(0)
			if recent.is_empty() or recent[recent.size() - 1] != id:
				recent.append(id)  # heard again: the shuffle must not pick it next
			return
	_start(id, 1.5)


## The intro's first frame: The Fall of LM-1 from the top.
func intro_start() -> void:
	_finish_scratch()
	_listen(false)
	context = "intro"
	moment = ""  # the first CD may still have its turn: the end of that would fade out the film's song
	_moment_id = ""
	paused = false
	var pool: Array[String] = Tunes.moment_songs("intro", _planet())
	if not pool.is_empty():
		if _start_blocked():
			_intro_waiting = pool[0]
		else:
			_start(pool[0], 0.25)


## [v6sound] Plays a song marked for a story moment ("launch", "ending", "base_restored") once,
## whatever the shuffle is doing. False when no song with a file is marked for it here.
func play_moment(m: String) -> bool:
	if m == "launch" and scratch != "":
		_finish_scratch()
	if scratch != "" or (not _scratch_waiting.is_empty() and m not in ["launch", "ending"]):
		return false
	if not Tunes.first_cd_found() or _start_blocked(true):
		return false
	var pool: Array[String] = Tunes.moment_songs(m, _planet())
	while not pool.is_empty():
		var id: String = Tunes._weighted(pool, recent, rng, func(x: String) -> float: return float(Tunes.song(x).get("weight", 1.0)))
		if _start(id, 2.0):
			moment = m
			_moment_id = id
			return true
		pool.erase(id)
	return false


## [v10snd] The first CD: its song plays now, once, whatever the shuffle was doing; then the
## usual quiet and the random songs. False when the file will not load.
func play_now(id: String) -> bool:
	if scratch_busy() or not Tunes.has_file(id):
		return false
	_listen(false)  # the landing radio may have been paused: a find still plays
	if _start_blocked():
		_first_waiting = id
		return true
	if not _start(id, 1.5):
		return false
	moment = "first_cd"
	_moment_id = id
	return true


## The pod lands: the score fades out.
func intro_land(fade: float = 4.0) -> void:
	_intro_waiting = ""
	_fade_all(fade)


## Returning to the title, changing songs, and landing cannot inherit a
## paused speaker. Pausing a single-use disc holds its stream, never replays it.
func _listen(hold: bool) -> void:
	if listening_paused == hold:
		return
	listening_paused = hold
	_resume_after_menu = not hold and (get_tree().paused or Audio.is_world_paused())
	if not _resume_after_menu:
		_sync_players()


func toggle_listening() -> bool:
	if context != "play" or current().is_empty() or paused or _scratch_waiting != "":
		return false
	_listen(not listening_paused)
	return true


func _sync_players() -> void:
	for p: AudioStreamPlayer in _p:
		if p.stream:
			p.stream_paused = paused or listening_paused
	_crackle.stream_paused = paused or listening_paused


## Suppress the transport for a distant local deck, an intro or a silent gap.
func on_air() -> bool:
	if context != "play" or current().is_empty() or Tunes.scratch_muted():
		return false
	return radio == "" or moment != "" or scratch != "" or _radio_falloff() > 0.001


## The song Lumi can really hear now: on, not paused or fading out, and with at least `share` of a far
## CD player's loudness left. "" = none.
func reaches(share: float) -> String:
	if paused or listening_paused or not on_air() or float(_slot[_main]["gain"]) < 0.3:
		return ""
	if radio != "" and moment == "" and scratch == "" and _radio_falloff() < share:
		return ""
	return current()


## Where the recording itself is (s). position() counts the game's own time and can drift from it.
func sounding_at() -> float:
	return _p[_main].get_playback_position() + AudioServer.get_time_since_last_mix()


func track_length() -> float:
	return float(_slot[_main]["len"]) if current() != "" else 0.0


func set_paused(on: bool) -> void:
	if on == paused:
		return
	paused = on
	_sync_players()


## The song audible now ("" in a gap or when nothing plays).
func current() -> String:
	var s: Dictionary = _slot[_main] if not _slot.is_empty() else {}
	return str(s.get("id", "")) if float(s.get("target", 0.0)) > 0.0 else ""


func position() -> float:
	return float(_slot[_main]["t"]) if current() != "" else 0.0


# --- Loop --------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var dt: float = clampf((now - _last_us) / 1000000.0, 0.0, 0.25)
	_last_us = now
	if not manual:
		tick(dt)


func tick(dt: float) -> void:
	var loading: bool = _loading()
	if loading and not _was_loading:
		_listen(false)
		if scratch != "":
			_finish_scratch()
		_crackle.stop()
		for i: int in _slot.size():
			_clear_slot(i)
		moment = ""
		_moment_id = ""
	if _was_loading and not loading and context == "play":
		_start_gap(true)
	_was_loading = loading
	if not Audio.is_world_paused() and not get_tree().paused:
		if _resume_after_menu or (listening_paused and _p[_main].playing and not _p[_main].stream_paused):
			_resume_after_menu = false
			_sync_players()
	if not loading and not paused and not listening_paused and not Audio.is_world_paused():
		_drive(dt)
		_advance(dt)
	var want: bool = loading or _wants_hush()
	if want != hush:
		hush = want
		if Audio.has_method("tunes_hush"):
			Audio.call("tunes_hush", want)


func _loading() -> bool:
	if manual:
		return false
	var ld: Node = get_node_or_null("/root/Loader")
	return ld != null and ld.has_method("busy") and bool(ld.call("busy"))


func _film_active() -> bool:
	return context == "play" and (Subtitles.film_holds_toasts or Audio.get_music_mood() == "homecoming")


func _start_blocked(film_cue: bool = false) -> bool:
	# The player can open and confirm a menu before Audio's next process tick.
	var menu := get_tree().paused and not Audio.film_plays
	if _case_in_transit or (not film_cue and _film_active()):
		return true
	return paused or listening_paused or menu or Audio.is_world_paused() or _loading() or Audio.voice_busy() or Audio.is_music_hushed()


func _drive(dt: float) -> void:
	# WREN can already be speaking as the film starts. Allow the radio
	# to fade for the Homecoming score even while new songs must wait.
	if context == "play" and Audio.get_music_mood() == "homecoming" and scratch == "" and moment == "" and current() != "":
		_fade_all(2.0)
	if _start_blocked(true):
		return
	var film := _film_active() or moment in ["launch", "ending"]
	if _intro_waiting != "" and context == "intro":
		_start(_intro_waiting, 0.25)
		_intro_waiting = ""
		return
	if _first_waiting != "" and context == "play" and not film:
		var id := _first_waiting
		_first_waiting = ""
		play_now(id)
		return
	if _scratch_waiting != "" and context == "play" and not film:
		_start_scratch()
		return
	var s: Dictionary = _slot[_main]
	var playing: bool = str(s["id"]) != "" and float(s["target"]) > 0.0
	var xf: float = float(Tunes.cfg().get("crossfade_s", 4.0))
	if scratch != "":
		_scratch_t += dt
		if _scratch_t > 1.0 and (str(s["id"]) != scratch or float(s["t"]) >= float(s["len"]) - 1.5):
			_finish_scratch()
		return
	if moment != "":  # [v6sound] a story moment's song plays to its end, then the usual quiet
		if str(s["id"]) == _moment_id and playing and float(s["t"]) < float(s["len"]) - 3.0:
			return
		moment = ""
		_moment_id = ""
		_fade_all(3.0)
		_start_gap(false)
		return
	match context:
		"menu":
			if not playing or float(s["t"]) >= float(s["len"]) - xf:
				var id: String = _pick_menu()
				if id != "" and (not playing or id != str(s["id"])):
					_start(id, xf if playing else 2.5)
		"play":
			if not THEMED.has(Audio.get_music_mood()):
				if Audio.get_music_mood() == "homecoming" and not _ending_played:  # [v6sound]
					_ending_played = true
					if play_moment("ending"):
						return
				if playing:
					_fade_all(2.0)
				gap_left = maxf(gap_left, 4.0)
				return
			if film:
				return
			if radio != "":
				_drive_radio(s, playing, xf)
				return
			if playing:
				if float(s["t"]) >= float(s["len"]) - 3.0:
					_fade_all(3.0)
					_start_gap(false)
				return
			gap_left -= dt
			if gap_left > 0.0:
				return
			_recall_last()
			var id: String = Tunes.pick_next(_planet(), Audio.get_music_mood(), Audio.get_restoration(), recent, rng)
			if id == "" or not _start(id, 2.0):
				gap_left = 5.0  # nothing fits (yet), or the file would not load: look again soon


## The game was closed and opened: the song that played last time must not open this one too.
func _recall_last() -> void:
	var last: String = str(Tunes.st().get("last", ""))
	if recent.is_empty() and last != "":
		recent.append(last)


func _drive_radio(s: Dictionary, playing: bool, xf: float) -> void:
	if radio == Tunes.OFF:
		return
	if radio == Tunes.SHUFFLE:
		if not playing or float(s["t"]) >= float(s["len"]) - xf:
			_recall_last()
			var id: String = Tunes.pick_any(recent, rng)
			if id != "" and (not playing or id != str(s["id"])):
				_start(id, xf if playing else END_FADE_S)
	elif radio == Tunes.radio_disc() and Tunes.first_cd_found() and _radio_falloff() <= 0.0:
		Radio.play("")  # walked away from the landing radio: the random songs take over
	elif not playing:
		_start(radio, END_FADE_S)


## Songs for the title screen. `first` plays first if set; `main_weight` favours the main theme.
func set_menu_pool(pool: Array[String], first: String = "", main_weight: float = 1.0) -> void:
	menu_pool = pool.duplicate()
	menu_first = first
	menu_main_weight = main_weight


func _pick_menu() -> String:
	var pool: Array[String] = []
	for id: String in menu_pool:
		if Tunes.has_file(id):
			pool.append(id)
	if pool.is_empty():
		return Tunes.main_id() if Tunes.has_file(Tunes.main_id()) else ""
	if menu_first != "" and menu_first in pool:
		var f: String = menu_first
		menu_first = ""
		return f
	return Tunes.pick_main_rule(pool, recent, rng, func(_id: String) -> float: return 1.0)  # [v1menu]


func _planet() -> String:
	return str(Audio.call("get_planet_id")) if Audio.has_method("get_planet_id") else Audio.get_planet_theme()


func _advance(dt: float) -> void:
	var mul: float = 1.0 if Audio.music_enabled else 0.0
	if radio != "" and context == "play" and scratch == "" and moment == "":
		mul *= _radio_falloff()
	for i: int in _p.size():
		var s: Dictionary = _slot[i]
		if str(s["id"]) == "":
			continue
		if not paused:
			s["t"] = float(s["t"]) + dt
		s["gain"] = move_toward(float(s["gain"]), float(s["target"]), dt * float(s["rate"]))
		var remaining: float = float(s["len"]) - float(s["t"])
		if (float(s["gain"]) <= 0.0 and float(s["target"]) <= 0.0) or remaining <= 0.0:
			_clear_slot(i)
			continue
		var gain: float = minf(float(s["gain"]), remaining / END_FADE_S)
		AudioVol.set_db(_p[i], float(s.get("db", SONG_DB)) + linear_to_db(maxf(gain * mul, 0.0001)))


func _clear_slot(i: int) -> void:
	_p[i].stop()
	_p[i].stream = null
	_slot[i] = _empty()


## Apart from the first CD, the deck is local until Glim downloads the collection.
func _radio_falloff() -> float:
	if radio == Tunes.first_cd_id() or (Tunes.glim_music() and (radio != Tunes.radio_disc() or Tunes.can_play_anywhere(radio))):
		return 1.0
	if not is_instance_valid(radio_source) or not radio_source.is_visible_in_tree() \
			or not is_instance_valid(listener) or not listener.is_inside_tree():
		return 0.0
	var d: float = radio_source.global_position.distance_to(listener.global_position)
	return 1.0 - smoothstep(4.0, 20.0, d)


func _wants_hush() -> bool:
	if scratch != "" or moment != "":
		return true
	for s: Dictionary in _slot:
		if float(s["gain"]) > 0.0 or float(s["target"]) > 0.0:
			return true
	match context:
		"menu":
			return not Tunes.available().is_empty()
		"intro":
			return not Tunes.moment_songs("intro", _planet()).is_empty()
		"play":
			if not THEMED.has(Audio.get_music_mood()):
				return false
			if radio != "":
				return not Tunes.found().is_empty()
			return not Tunes.first_cd_found() or _pool_has_any()  # [v10snd] quiet before the first CD
	return false


## Cached for ~2 s: does any owned song fit the moment (else the synth score fills in)?
func _pool_has_any() -> bool:
	if _pool_t <= 0.0 or manual:
		_pool_t = 2.0
		_pool_ok = false
		for id: String in Tunes.shuffle_pool():
			if Tunes.fits(id, _planet(), Audio.get_music_mood(), Audio.get_restoration()):
				_pool_ok = true
				break
	else:
		_pool_t -= 0.016
	return _pool_ok


func _start_gap(first: bool) -> void:
	_start_gap_cfg("first_gap_s" if first else "gap_s", [20, 45] if first else [75, 180])


func _start_gap_cfg(key: String, fallback: Array) -> void:
	var r: Array = Tunes.rule(key, _planet(), fallback)  # [v6sound] a planet may set its own gaps
	gap_left = rng.randf_range(float(r[0]), float(r[1]))


func _fade_all(fade: float) -> void:
	for s: Dictionary in _slot:
		if str(s["id"]) != "":
			s["target"] = 0.0
			s["rate"] = 1.0 / maxf(fade, 0.05)


## Starts `id` on the free player and crossfades the old one out over `fade` seconds. False when
## the song has no file or it will not load (Tunes then skips it from now on).
func _start(id: String, fade: float) -> bool:
	if id == "":
		return false
	var st: AudioStream = Tunes.stream(id)
	if st == null:
		return false
	_fade_all(fade)
	var k: int = 1 - _main
	# A third pick inside one crossfade: reuse the quieter player, so the cut is barely heard.
	if str(_slot[k]["id"]) != "" and str(_slot[_main]["id"]) != id and float(_slot[_main]["gain"]) < float(_slot[k]["gain"]):
		k = _main
	# The intro and story cues deliberately restart at zero. Drop any old copy first.
	for i: int in _slot.size():
		if _slot[i]["id"] == id:
			_clear_slot(i)
	if str(_slot[k]["id"]) != "":
		_clear_slot(k)
	_main = k
	var len_s: float = st.get_length()
	_slot[k] = {"id": id, "t": 0.0, "len": len_s if len_s > 1.0 else 180.0, "gain": 0.0, "target": 1.0,
		"rate": 1.0 / maxf(fade, 0.05),
		"db": float(Tunes.cfg().get("song_db", SONG_DB)) + Tunes.trim_db(id)}
	_p[k].stream = st
	_p[k].stream_paused = paused
	_p[k].volume_db = -80.0
	_p[k].play()
	# The player has accepted the stream. Spend the physical disc before either
	# start signal, since listeners may save or leave the world synchronously.
	if scratch == id and (not _p[k].playing or not Tunes.spend_scratched(id, _scratch_in_rubble)):
		_clear_slot(k)
		return false
	# A scratched CD stays out of the list, or the song before it could come straight back after it.
	if scratch != id:
		if recent.is_empty() or recent[recent.size() - 1] != id:
			recent.append(id)
			Tunes.note_play(id)
		if context == "play":
			Tunes.st()["last"] = id
	while recent.size() > 6:
		recent.remove_at(0)
	print("[tunes] now playing %s (%s%s)" % [id, context, (", CD player " + radio) if radio != "" and context == "play" else ""])
	song_started.emit(id)
	return true
