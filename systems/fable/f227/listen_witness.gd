extends RefCounted
## [F227] Watches one scratched-disc listen from outside the deck and says what the player got.
##
## The deck (audio/tunes_director.gd) spends the disc when AudioStreamPlayer.play() reports
## `playing`, and breaks it when its own clock reaches the song's length. Neither says whether
## sound left the machine: with no sound device the engine still reports `playing` and a moving
## position. The witness samples every frame of the listen:
##   - the real stream position of the deck's player (not the deck's clock),
##   - whether there was an audible route: a real driver, a device, Master and Songs buses open,
##     the game's own sliders up.
## and ends with one verdict:
##   "heard"    the stream ran to (nearly) its end with an audible route all the way
##   "partial"  some of it was audible
##   "unheard"  none of it was: a failed start in the player's sense, though a disc was spent
## Not wired in. `can_start()` is the proposed extra guard for Tunes.scratch_muted().

const HEARD_SHARE := 0.9

## Tests replace this to stand in for a device that is there or gone. Returns true when sound
## can reach the player. The default asks the engine.
var route: Callable = audible_route

var id: String = ""
var length: float = 0.0
var audible_s: float = 0.0
var silent_s: float = 0.0
var stream_ended_at: float = -1.0   # seconds into the listen (wall clock) the real stream stopped
var broke_at: float = -1.0          # seconds into the listen the deck broke the disc
var deck_clock_at_break: float = 0.0
var furthest: float = 0.0           # furthest real stream position seen
var rewinds: int = 0
var _last_pos: float = 0.0
var _t0: int = 0
var _last_us: int = 0
var _deck: Node


static func audible_route() -> bool:
	if AudioServer.get_driver_name() == "Dummy" or AudioServer.get_output_device_list().is_empty():
		return false
	for bus: String in ["Master", "Songs"]:
		var i: int = AudioServer.get_bus_index(bus)
		if i >= 0 and (AudioServer.is_bus_mute(i) or AudioServer.get_bus_volume_db(i) <= -60.0):
			return false
	return Audio.music_enabled and Settings.master_volume > 0.0001 and Settings.music_volume > 0.0001


## The proposed start guard: do not let a one-play disc start into silence.
func can_start() -> bool:
	return bool(route.call())


func watch(deck: Node) -> void:
	_deck = deck
	deck.scratch_started.connect(_on_start)
	deck.scratch_finished.connect(_on_finish)


func _on_start(p_id: String) -> void:
	id = p_id
	length = float(_deck.track_length())
	audible_s = 0.0
	silent_s = 0.0
	stream_ended_at = -1.0
	broke_at = -1.0
	furthest = 0.0
	rewinds = 0
	_last_pos = 0.0
	_t0 = Time.get_ticks_usec()
	_last_us = _t0


## Call once a frame while the listen runs.
func sample() -> void:
	if id == "" or broke_at >= 0.0:
		return
	var now: int = Time.get_ticks_usec()
	var player: AudioStreamPlayer = _deck._p[_deck._main]
	var is_this: bool = str(_deck._slot[_deck._main]["id"]) == id
	var pos: float = player.get_playback_position() if is_this and player.playing else _last_pos
	if is_this and player.playing and not player.stream_paused:
		var moved: float = pos - _last_pos
		if moved < -0.05:
			rewinds += 1
		elif moved > 0.0:
			if bool(route.call()) and player.volume_db > -60.0:
				audible_s += moved
			else:
				silent_s += moved
		furthest = maxf(furthest, pos)
	elif stream_ended_at < 0.0 and is_this and not player.playing and not player.stream_paused:
		stream_ended_at = (now - _t0) / 1000000.0
	_last_pos = pos
	_last_us = now


func _on_finish(p_id: String) -> void:
	if p_id != id:
		return
	broke_at = (Time.get_ticks_usec() - _t0) / 1000000.0
	deck_clock_at_break = float(_deck.get("_scratch_t"))


func verdict() -> String:
	if audible_s <= 0.05:
		return "unheard"
	return "heard" if audible_s >= length * HEARD_SHARE - 3.0 and audible_s >= length * 0.5 else "partial"


## How late the deck broke the disc against its own rule (1.5 s before the end of the song),
## measured on the wall clock with pauses taken out by the caller.
func late_by(paused_s: float = 0.0) -> float:
	return broke_at - paused_s - (length - 1.5) if broke_at >= 0.0 else 0.0


## Seconds of quiet between the real stream stopping and the deck breaking the disc (the
## game's other music stays hushed for that long). 0 when the deck broke first.
func dead_air() -> float:
	return maxf(0.0, broke_at - stream_ended_at) if stream_ended_at >= 0.0 and broke_at >= 0.0 else 0.0
