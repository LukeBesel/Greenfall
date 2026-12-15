extends RefCounted
## [F227] One scratched-disc listen on the real deck running on the real clock (its own
## _process, real AudioStreamPlayers), with things going wrong on the way. A short stand-in
## recording (SECONDS long) replaces the song's file in the library's cache so a listen fits
## in a test; everything else is the game's own code.
##
## What is native on a headless box: the engine's Dummy driver IS the "no sound device" case,
## frozen frames are real (OS.delay_msec), the sliders are the game's own. What is simulated:
## a device being present (the witness's route is replaced), and a suspended process (the
## deck's last-frame time stamp is moved back).

const Director := preload("res://audio/tunes_director.gd")
const Witness := preload("res://systems/fable/f227/listen_witness.gd")
const ID := "dune_caravan"
const SECONDS := 8.0

var host: Node
var deck: Node
var witness: Witness
var device_present: bool = true
var _real: Node
var _keep: Dictionary = {}
var _old_stream: Variant = null
var _had_stream := false


static func recording(seconds: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * seconds) * 2)
	for i: int in int(rate * seconds):
		data.encode_s16(i * 2, int(sin(TAU * 330.0 * i / rate) * 6000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func begin(p_host: Node) -> void:
	host = p_host
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "music": Audio.music_enabled,
		"master": Settings.master_volume, "vol": Settings.music_volume, "duck": Audio._duck, "duck_until": Audio._duck_until_us}
	_real = Audio.get_node_or_null("TunesDirector")
	if _real:
		_real.name = "TunesDirectorAside"
	_had_stream = Tunes._streams.has(ID)
	_old_stream = Tunes._streams.get(ID)
	Tunes.cfg()
	Tunes._streams[ID] = recording(SECONDS)


func end() -> void:
	_drop()
	if _had_stream:
		Tunes._streams[ID] = _old_stream
	else:
		Tunes._streams.erase(ID)
	if _real:
		_real.name = "TunesDirector"
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	Audio.music_enabled = _keep["music"]
	Settings.master_volume = _keep["master"]
	Settings.music_volume = _keep["vol"]
	Audio._duck = _keep["duck"]
	Audio._duck_until_us = _keep["duck_until"]
	Audio._apply_volumes() if Audio.has_method("_apply_volumes") else null


func _drop() -> void:
	if deck:
		deck.set_context("none")
		Audio.remove_child(deck)
		deck.free()
		deck = null


## A save with the first CD found and one scratched copy in the case, a new deck in play.
func reset(device: bool) -> void:
	_drop()
	device_present = device
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true, "scratched": [ID]}}
	GameState.stats = {}
	deck = Director.new()
	deck.name = "TunesDirector"
	Audio.add_child(deck)
	deck.set_context("play")
	witness = Witness.new()
	witness.route = func() -> bool:
		return device_present and Audio.music_enabled and Settings.master_volume > 0.0001 and Settings.music_volume > 0.0001
	witness.watch(deck)


func copies() -> int:
	return Tunes.held().count(ID)


func spent() -> int:
	return Tunes.play_count(ID)


## Runs real frames until the disc has broken (or `limit` seconds). `at` maps a time into the
## listen to something to do once: {seconds: Callable}.
func listen(at: Dictionary = {}, limit: float = SECONDS + 12.0) -> void:
	var t0: int = Time.get_ticks_usec()
	var todo: Array = at.keys()
	todo.sort()
	while (Time.get_ticks_usec() - t0) / 1000000.0 < limit:
		await host.get_tree().process_frame
		witness.sample()
		var t: float = (Time.get_ticks_usec() - t0) / 1000000.0
		while not todo.is_empty() and t >= float(todo[0]):
			(at[todo.pop_front()] as Callable).call()
		if witness.broke_at >= 0.0 or (witness.id == "" and t > 1.5):
			break


func line(label: String) -> String:
	var w := witness
	return "%-30s spent %d, copies left %d | verdict %-7s | audible %.1f s, silent %.1f s of %.1f | deck broke it at %.1f s, stream stopped at %.1f s, dead air %.1f s | rewinds %d" % [
		label, spent(), copies(), w.verdict() if w.id != "" else "-", w.audible_s, w.silent_s, w.length, w.broke_at, w.stream_ended_at, w.dead_air(), w.rewinds]
