extends Node3D
## Plays the harbour band's tunes (tide_band.gd) note by note, each from its own instrument, with the
## samples the game's score is made of: no sound file. Only the parts that are back in the band sound.
## It follows the Music slider ("Jukebox" bus) and the score is hushed while it plays.
##
## Parts, in the order of the instruments: 0 drum, 1 tuba, 2 plank piano, 3 bottles, 4 steel pan.

## An instrument has just sounded.
signal struck(part: int)
## The tune has come to its end (not when it was stopped).
signal ended

const HUSH: String = "tide_band"
const VOICES: int = 10
const REF_DRUM: int = 69
const MAX_STEP_S: float = 0.1  # after a long frame the band waits instead of playing all at once

var cfg: Dictionary = {}
var at: Array[Node3D] = []      # where each part sounds from
var parts: Array[int] = []      # who plays
var _notes: Array = []
var _next: int = 0
var _beat: float = 0.0
var _beats: float = 0.0
var _bpm: float = 100.0
var _left: int = 0              # passes still to come, this one included
var _pool: Array[AudioStreamPlayer3D] = []
var _turn: int = 0


func _ready() -> void:
	for k: int in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.name = "Voice%d" % k
		p.bus = "Jukebox"
		p.unit_size = 7.0
		p.max_distance = 60.0
		add_child(p)
		_pool.append(p)


## The notes of a tune in the order they are played: [beat, part, midi, drum skin or -1].
static func score(tune: Dictionary) -> Array:
	var out: Array = []
	var bar: float = float(tune["bar"])
	var bars: Array = tune["bars"]
	for k: int in bars.size():
		var from: float = k * bar
		for hit: Array in tune["drum"]:
			out.append([from + float(hit[0]), 0, REF_DRUM, int(hit[1])])
		var chord: Dictionary = tune["chords"][str(bars[k])]
		for row: Array in [["bass", 1], ["chord", 2], ["run", 3]]:
			for note: Array in chord[row[0]]:
				out.append([from + float(note[0]), int(row[1]), int(note[1]), -1])
	for note: Array in tune["melody"]:
		out.append([float(note[0]), 4, int(note[1]), -1])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]) if a[0] != b[0] else int(a[1]) < int(b[1]))
	return out


static func length(tune: Dictionary) -> float:
	return float(tune["bar"]) * (tune["bars"] as Array).size()


func is_playing() -> bool:
	return _left > 0


func play(tune: int, who: Array[int], passes: int = 1) -> void:
	if who.is_empty():
		return
	var t: Dictionary = cfg["tunes"][posmod(tune, (cfg["tunes"] as Array).size())]
	parts = who
	_notes = score(t)
	_beats = length(t)
	_bpm = float(t["bpm"])
	_beat = 0.0
	_next = 0
	_left = maxi(passes, 1)
	Audio.hush_music(HUSH)


func stop() -> void:
	_left = 0
	Audio.unhush_music(HUSH)


func _process(delta: float) -> void:
	if _left <= 0:
		return
	_beat += minf(delta, MAX_STEP_S) * _bpm / 60.0
	while _next < _notes.size() and float(_notes[_next][0]) <= _beat:
		var n: Array = _notes[_next]
		_next += 1
		if int(n[1]) in parts:
			strike(int(n[1]), int(n[2]), int(n[3]))
	if _beat < _beats:
		return
	_beat -= _beats
	_next = 0
	_left -= 1
	if _left <= 0:
		stop()
		ended.emit()


## One note of one instrument, from where it hangs or from `where`.
func strike(part: int, midi: int, skin: int = -1, where: Variant = null) -> void:
	if where == null:
		struck.emit(part)
		if part >= at.size() or not is_instance_valid(at[part]):
			return
		where = at[part].global_position
	if _pool.is_empty():
		return
	var voice: Array = cfg["voices"][part]
	var s: Dictionary = _sample(str(cfg["drums"][skin]) if skin >= 0 else str(voice[0]))
	if s.is_empty():
		return  # the score's samples are not made yet: the instrument only moves
	var p: AudioStreamPlayer3D = _pool[_turn]
	_turn = (_turn + 1) % _pool.size()
	p.stream = s["stream"]
	p.pitch_scale = pow(2.0, float(midi - int(s["ref"])) / 12.0)
	p.volume_db = float(voice[1])
	p.global_position = where
	if not Audio.holds(p):
		p.play()


## Three notes of one instrument, as it is found.
func taste(part: int, where: Vector3) -> void:
	var hits: Array = [[74, -1], [78, -1], [81, -1]]
	if part == 0:
		hits = [[REF_DRUM, 0], [REF_DRUM, 1], [REF_DRUM, 1]]
	elif part == 1:
		hits = [[38, -1], [45, -1], [50, -1]]
	for h: Array in hits:
		strike(part, int(h[0]), int(h[1]), where)
		await get_tree().create_timer(0.17, false).timeout


func _sample(id: String) -> Dictionary:
	var have: Variant = Audio.get("_music_samples")
	if not have is Dictionary:
		return {}
	return (have as Dictionary).get(id, {})


func _exit_tree() -> void:
	stop()  # never leave the score hushed
