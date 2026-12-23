extends Control
## The small music player's line: how far the song is, drawn as a wave that moves with the music.
## Low notes swell it, the tune bends it and the high sounds ripple it. It listens to the Songs bus,
## before the volume slider, so quiet music moves it just as much. No sound: a straight, still line.

const BUS := "Songs"
## Per band: from Hz, to Hz, waves across the line, drift in radians a second, share of the height.
const BANDS := [
	[40.0, 220.0, 1.7, 1.9, 0.5],
	[220.0, 1600.0, 3.6, -2.7, 0.32],
	[1600.0, 9000.0, 7.5, 4.1, 0.18],
]
const STEP := 1.0 / 30.0  # smooth enough for a slow line, and half the drawing of every picture
const RISE := 0.09  # seconds; quick to swell, slow to settle, so it breathes and never twitches
const FALL := 0.42
const PEAK_S := 9.0  # how long a loud passage is remembered when judging what "loud" is
const FLOOR := 0.0012  # quieter than this is silence, not a quiet song
const SWELL := 0.16  # the least a playing song moves the line
const LIFT := 1.7  # makes everyday music fill the height; the loudest moments round off below it
const REST := 0.004
const POINT_GAP := 3.0

var levels := PackedFloat32Array([0.0, 0.0, 0.0])
var fraction := 0.0
var playing := false
var ink := Color("53f6ff")
var _peaks := PackedFloat32Array([FLOOR, FLOOR, FLOOR])
var _phase := PackedFloat32Array([0.0, 1.3, 2.6])
var _wait := 0.0
var _drawn := -1.0
var _tap: AudioEffectSpectrumAnalyzerInstance


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Where the song is. Draws only when the line would look different.
func show_song(at: float, on: bool, colour: Color) -> void:
	fraction = at
	playing = on
	if ink != colour:
		ink = colour
		queue_redraw()
	elif absf(fraction - _drawn) * size.x > 0.25:
		queue_redraw()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_wait -= dt
	if _wait > 0.0:
		return
	var step := minf(STEP - _wait, 0.1)
	_wait = STEP
	if Settings.reduced_motion:
		if not still():
			levels.fill(0.0)
			queue_redraw()
		return
	if playing or not still():
		advance(step, _hear() if playing else PackedFloat32Array([0.0, 0.0, 0.0]))


## One step of the line toward `heard`, the three bands' loudness.
func advance(step: float, heard: PackedFloat32Array) -> void:
	for i in BANDS.size():
		_peaks[i] = maxf(maxf(heard[i], FLOOR), _peaks[i] * exp(-step / PEAK_S))
		var want := sqrt(clampf(heard[i] / _peaks[i], 0.0, 1.0)) if heard[i] > FLOOR * 0.1 else 0.0
		if playing:
			want = lerpf(SWELL, 1.0, want)
		levels[i] = lerpf(levels[i], want, 1.0 - exp(-step / (RISE if want > levels[i] else FALL)))
		if not playing and levels[i] < REST:
			levels[i] = 0.0
		_phase[i] = fposmod(_phase[i] + float(BANDS[i][3]) * step, TAU)
	queue_redraw()


func still() -> bool:
	return levels[0] + levels[1] + levels[2] <= 0.0


## Height of the line at `x` (0 to 1), from -1 to 1. Both ends stay tied down.
func height_at(x: float, lag := 0.0) -> float:
	var y := 0.0
	for i in BANDS.size():
		y += sin(x * TAU * float(BANDS[i][2]) - _phase[i] + lag) * levels[i] * float(BANDS[i][4])
	return tanh(y * LIFT) * smoothstep(0.0, 0.14, x) * smoothstep(1.0, 0.86, x)


func _hear() -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 0.0, 0.0])
	if not _tap:
		_tap = _find_tap()
	if _tap:
		for i in BANDS.size():
			out[i] = _tap.get_magnitude_for_frequency_range(BANDS[i][0], BANDS[i][1]).length()
	return out


## The listener on the Songs bus. It only measures; the sound passes through unchanged.
static func _find_tap() -> AudioEffectSpectrumAnalyzerInstance:
	var bus := AudioServer.get_bus_index(BUS)
	if bus == -1:
		return null
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectSpectrumAnalyzer:
			return AudioServer.get_bus_effect_instance(bus, i) as AudioEffectSpectrumAnalyzerInstance
	var ear := AudioEffectSpectrumAnalyzer.new()
	ear.buffer_length = 0.5
	ear.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
	AudioServer.add_bus_effect(bus, ear)
	return AudioServer.get_bus_effect_instance(bus, AudioServer.get_bus_effect_count(bus) - 1) as AudioEffectSpectrumAnalyzerInstance


func _line(from: float, to: float, lag := 0.0) -> PackedVector2Array:
	var tall := size.y * 0.5 - 2.0
	var n := maxi(1, ceili((to - from) * size.x / POINT_GAP))
	if still():
		n = 1
	var out := PackedVector2Array()
	for i in n + 1:
		var x := lerpf(from, to, float(i) / n)
		out.append(Vector2(x * size.x, size.y * 0.5 + height_at(x, lag) * tall))
	return out


func _draw() -> void:
	_drawn = fraction
	if size.x < 8.0:
		return
	if not still():  # a soft second strand behind the line
		draw_polyline(_line(0.0, 1.0, 1.9), Color(ink, 0.3), 1.5, true)
	if fraction < 0.995:
		draw_polyline(_line(fraction, 1.0), Color(ink.lerp(Color.WHITE, 0.45), 0.55), 2.0, true)
	if fraction > 0.005:
		var played := _line(0.0, fraction)
		draw_polyline(played, Color(ink, 0.16), 5.0, true)
		draw_polyline(played, ink, 2.0, true)
	draw_circle(Vector2(fraction * size.x, size.y * 0.5 + height_at(fraction) * (size.y * 0.5 - 2.0)), 2.6, Color.WHITE, true, -1, true)
