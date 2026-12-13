extends GutTest
## The sound of rain (audio/rain_bed.gd): a soft hiss and a thin patter that follow the Rainfall
## node, silent when it is dry or the drops are not drawn. Measured: nobody can listen here.


class FakeDrops:
	extends Node
	var emitting: bool = true


class FakeRain:
	extends Node
	var amount: float = 0.0
	var drops: FakeDrops


var _cfg: Dictionary


func before_each() -> void:
	_cfg = RainBed.load_cfg()


func _world(with_rain: bool) -> Node:
	var w := Node.new()
	add_child_autofree(w)
	if with_rain:
		var r := FakeRain.new()
		r.name = "Rainfall"
		r.drops = FakeDrops.new()
		r.add_child(r.drops)
		w.add_child(r)
	var bed := RainBed.new()
	w.add_child(bed)
	bed.setup(w)
	bed.set_process(false)
	return w


func _rms(b: PackedFloat32Array) -> float:
	var sq: float = 0.0
	for v: float in b:
		sq += v * v
	return linear_to_db(sqrt(sq / b.size()))


func test_dry_is_silent_and_a_shower_comes_in_gently() -> void:
	assert_eq(RainBed.gains(0.0, _cfg), Vector2.ZERO)
	var prev := Vector2.ZERO
	for i: int in range(1, 21):
		var g: Vector2 = RainBed.gains(i / 20.0, _cfg)
		assert_gte(g.x, prev.x, "the hiss only grows with the rain")
		assert_gte(g.y, prev.y, "so does the patter")
		assert_lt(g.x - prev.x, 0.3, "no jump")
		prev = g
	assert_almost_eq(prev.x, 1.0, 0.001)
	assert_almost_eq(prev.y, 1.0, 0.001)
	assert_eq(RainBed.gains(float(_cfg["near_from"]) * 0.9, _cfg).y, 0.0, "a thin shower has no patter yet")
	assert_gt(RainBed.gains(float(_cfg["near_from"]) * 0.9, _cfg).x, 0.2, "only its hiss")


func test_no_rain_node_means_no_sound() -> void:
	var bed: RainBed = _world(false).get_node("RainBed")
	assert_eq(bed.wanted(), 0.0, "a world without rain (this branch) stays silent")
	for i: int in 40:
		bed.step(0.25, bed.wanted())
	assert_eq(bed.amount, 0.0)


func test_visible_snow_does_not_trigger_liquid_rain_audio() -> void:
	var w := _world(false)
	var sky := SkyDirector.new()
	w.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky("rime")
	sky.clouds = 0.18
	sky.eye_fn = func() -> Vector3: return Vector3.UP * 1000.0
	var snow := Rainfall.attach(w, sky)
	snow._process(30.0)
	assert_true(snow.snowing and snow.drops.emitting)
	assert_eq((w.get_node("RainBed") as RainBed).wanted(), 0.0)


func test_it_follows_the_rain_and_stops_when_the_drops_do() -> void:
	var w: Node = _world(true)
	var bed: RainBed = w.get_node("RainBed")
	var rain: FakeRain = w.get_node("Rainfall")
	rain.amount = 0.8
	assert_almost_eq(bed.wanted(), 0.8, 0.001)
	bed.step(0.25, bed.wanted())
	assert_lt(bed.amount, 0.2, "eased, never a switch")
	for i: int in 60:
		bed.step(0.25, bed.wanted())
	assert_almost_eq(bed.amount, 0.8, 0.001)
	rain.drops.emitting = false  # in space or on the map the drops are not drawn
	assert_eq(bed.wanted(), 0.0, "no sound of rain that is not there to see")
	for i: int in 60:
		bed.step(0.25, bed.wanted())
	assert_eq(bed.amount, 0.0)


func test_the_loops_have_no_rumble_no_spikes_and_no_seam() -> void:
	var pcm: Dictionary = RainBed.build_pcm(_cfg)
	var far: PackedFloat32Array = pcm["far"]
	var near: PackedFloat32Array = pcm["near"]
	assert_almost_eq(_rms(far), -20.0, 0.6)
	assert_almost_eq(_rms(near), -26.0, 1.0)
	for b: PackedFloat32Array in [far, near]:
		var peak: float = 0.0
		var at: int = 0
		var lp: float = 0.0
		var sq: float = 0.0
		var sq_low: float = 0.0
		for i: int in b.size():
			if absf(b[i]) > peak:
				peak = absf(b[i])
				at = i
			lp += (b[i] - lp) * 0.04  # a one-pole low-pass at about 140 Hz
			sq += b[i] * b[i]
			sq_low += lp * lp
		var low: float = sq_low / sq
		assert_lt(peak, 0.97, "never at full scale")
		assert_lt(low, 0.02, "under 2%% of the energy below about 140 Hz (%.1f%%)" % (low * 100.0))
		# A raw single-sample spike (the old dust wind's fault) stands alone: nothing round it. A
		# drop is a few milliseconds of tone, so the 3 ms round the loudest sample carry energy too.
		var near_sq: float = 0.0
		for k: int in range(-33, 34):
			var v: float = b[posmod(at + k, b.size())]
			near_sq += v * v
		var body: float = sqrt(near_sq / 67.0) / peak
		assert_gt(body, 0.3, "the loudest moment is a grain, not a spike: %.2f of its peak over 3 ms" % body)
		assert_almost_eq(b[0], b[b.size() - 1], 0.6 * peak, "the loop's end meets its start")

func test_a_full_shower_sits_just_over_the_wind_and_far_under_the_songs() -> void:
	var pcm: Dictionary = RainBed.build_pcm(_cfg)
	var far: PackedFloat32Array = pcm["far"]
	var near: PackedFloat32Array = pcm["near"]
	var mix := PackedFloat32Array()
	mix.resize(far.size())
	for i: int in mix.size():
		mix[i] = far[i] * db_to_linear(float(_cfg["far_db"])) + near[i % near.size()] * db_to_linear(float(_cfg["near_db"]))
	var rms: float = _rms(mix)
	# The wind bed measures about -54 dBFS on the Ambience bus, the songs about -22 on theirs.
	assert_between(rms, -54.0, -46.0, "a full shower: %.1f dBFS" % rms)
	assert_lte(float(_cfg["drops_per_s"]), 8.0, "more drops than this a second and the patter starts to tick (see the data file)")
