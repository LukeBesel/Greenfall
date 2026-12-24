extends GutTest
## The three machines of Anvil's casting yard (planet/planets/anvil/cast_crane.gd, cast_furnace.gd,
## cast_ladle.gd) with the yard's own models and a seat that only reports keys: every job of light.json
## is played to its end by the machine's own test player, saved and loaded in the middle through JSON,
## and stays sound at 20 fps, at 8x time, with a wrong crate, with no hands and with random hands.

const Props := preload("res://planet/planets/anvil/cast_props.gd")
const Crane := preload("res://planet/planets/anvil/cast_crane.gd")
const Furnace := preload("res://planet/planets/anvil/cast_furnace.gd")
const Ladle := preload("res://planet/planets/anvil/cast_ladle.gd")
const CONFIG: String = "res://planet/planets/anvil/light.json"
const RINGS: Array[String] = ["copper", "glass", "bronze", "cold", "steel"]
const FRAME: float = 1.0 / 60.0


## The seat as the machines see it (machine_seat.gd), without Lumi, camera and screen.
class FakeSeat extends Node:
	var bot_axis := Vector2.ZERO
	var press: bool = false
	var line: String = ""
	var keys: Array = []
	var looks: int = 0

	func axis() -> Vector2:
		return bot_axis.limit_length(1.0)

	func held(action: String) -> bool:
		return press and action == "interact"

	func pressed(action: String) -> bool:
		return held(action)

	func bot_press(action: String) -> void:
		press = press or action == "interact"

	func say(text: String) -> void:
		line = text

	func set_keys(k: Array) -> void:
		keys = k

	func look_at_part(_part: Node3D, _distance: float = -1.0) -> void:
		looks += 1

	func turn_view(_a: float) -> void:
		pass


var yard: Node3D
var seat: FakeSeat
var ends: int = 0


func before_each() -> void:
	yard = Node3D.new()
	add_child_autofree(yard)
	yard.global_transform = Transform3D(Basis(Vector3(1, 2, 0.5).normalized(), 0.7), Vector3(120, 1500, -300))
	seat = FakeSeat.new()
	add_child_autofree(seat)
	ends = 0


func _made(script: GDScript) -> Node3D:
	var m: Node3D = script.new()
	m.call("setup", yard, seat, Props)
	m.connect("finished", func() -> void: ends += 1)
	m.set_process(false)
	return m


func _jobs() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CONFIG))["rings"]


func _job(ring: String, what: String) -> Dictionary:
	var job: Dictionary = (_jobs()[ring][what] as Dictionary).duplicate(true)
	job["metal"] = ring
	if what == "load":
		job["to"] = "furnace"
	return job


func _mast_and_ring(i: int) -> Dictionary:
	if yard.get_node_or_null("Mast") == null:
		var mast: Node3D = Props.mast()
		mast.name = "Mast"
		mast.position = Vector3(17, 0, 0)
		yard.add_child(mast)
	var ring: Node3D = Props.ring(RINGS[i], i + 1) if i < 5 else Props.lamp()
	yard.add_child(ring)
	ring.position = Vector3(8, 0.5, 0)
	return {"lift": ring, "to": "mast", "seat": "Ring%d" % i if i < 5 else "LampSeat"}


## Lets the machine's own test player work until it is done; returns the seconds it took.
func _play(m: Node3D, step: float = FRAME, most: float = 400.0, until: float = 1.0) -> float:
	var t: float = 0.0
	var had: int = ends
	while t < most and ends == had and float(m.call("progress")) < until:
		seat.press = false
		seat.bot_axis = Vector2.ZERO
		m.call("bot", step)
		m.call("tick", step)
		t += step
	return t


func _sound(m: Node3D) -> bool:
	for n: Node in m.find_children("*", "Node3D", true, false):
		if not (n as Node3D).transform.is_finite():
			return false
	return is_finite(float(m.call("progress"))) and (m.call("mark") as Vector3).is_finite()



# --- Every job, to its end ----------------------------------------------------------------------------

func test_the_crane_loads_every_ring_and_only_what_it_needs() -> void:
	var crane: Node3D = _made(Crane)
	for ring: String in RINGS:
		ends = 0
		crane.call("begin", _job(ring, "load"))
		assert_eq(crane.call("progress"), 0.0, ring)
		var s: float = _play(crane)
		gut.p("load %s: %.0f s" % [ring, s])
		assert_eq(ends, 1, ring + " is loaded")
		assert_between(s, 30.0, 95.0, ring + " takes its time")
		assert_true(_sound(crane), ring)


func test_the_crane_sets_every_ring_and_the_lamp_on_the_mast() -> void:
	var crane: Node3D = _made(Crane)
	for i: int in 6:
		ends = 0
		var job: Dictionary = _mast_and_ring(i)
		crane.call("begin", job)
		var s: float = _play(crane)
		gut.p("lift %d: %.0f s" % [i, s])
		assert_eq(ends, 1, "ring %d is up" % i)
		assert_between(s, 20.0, 95.0)
		var at: Node3D = yard.find_child(str(job["seat"]), true, false)
		assert_almost_eq((job["lift"] as Node3D).global_position.distance_to(at.global_position), 0.0, 0.03, "it lies on its seat")
		(job["lift"] as Node3D).free()
		crane.call("_process", 0.1)
		for k: int in 40:  # the ring is the controller's: it may be gone while the crane comes to rest
			crane.call("_process", 0.1)
		assert_true(_sound(crane))


func test_the_ring_passes_clear_of_the_mast_and_its_rings() -> void:
	var crane: Node3D = _made(Crane)
	for i: int in 5:
		var job: Dictionary = _mast_and_ring(i)
		crane.call("begin", job)
		var ring: Node3D = job["lift"]
		var r: float = Props.Rings.RING_R[i]
		var had: int = ends
		var close: float = INF
		var low: float = INF
		var under: float = Crane.box_of(ring).position.y
		var t: float = 0.0
		while ends == had and t < 300.0:
			seat.press = false
			seat.bot_axis = Vector2.ZERO
			crane.call("bot", 0.05)
			crane.call("tick", 0.05)
			t += 0.05
			var p: Vector3 = yard.global_transform.affine_inverse() * ring.global_position
			low = minf(low, p.y + under)
			if p.y < 15.45:  # below the gallery's rail it is either beside everything or round the mast
				var off: float = Vector2(p.x - 17.0, p.z).length()
				if off > 0.05:
					close = minf(close, off - r - 2.9)
		assert_gt(close, 0.0, "ring %d goes up beside the mast" % i)
		assert_gt(low, 0.0, "ring %d never goes into the slab" % i)
		ring.free()


func test_the_furnace_melts_every_ring() -> void:
	var furnace: Node3D = _made(Furnace)
	for ring: String in RINGS:
		ends = 0
		furnace.call("begin", _job(ring, "heat"))
		var s: float = _play(furnace)
		gut.p("heat %s: %.0f s" % [ring, s])
		assert_eq(ends, 1, ring + " is melted")
		assert_between(s, 30.0, 95.0)


func test_the_furnace_works_through_a_melt_in_parts() -> void:
	var furnace: Node3D = _made(Furnace)
	furnace.call("begin", {"low": 0.5, "high": 0.6, "hold_s": 20.0, "drift": 0.05, "parts": [{"low": 0.4, "high": 0.55}, {"low": 0.7, "high": 0.85}, "tin"]})
	var seen: Array = []
	furnace.connect("stage_done", func(i: int) -> void: seen.append(i))
	_play(furnace)
	assert_eq(seen, [0, 1, 2])
	assert_eq(ends, 1)


func test_the_ladle_pours_and_cools_every_ring() -> void:
	var ladle: Node3D = _made(Ladle)
	for ring: String in RINGS:
		for what: String in ["pour", "cool"]:
			if not (_jobs()[ring] as Dictionary).has(what):
				continue
			ends = 0
			ladle.call("begin", _job(ring, what))
			var s: float = _play(ladle)
			gut.p("%s %s: %.0f s" % [what, ring, s])
			assert_eq(ends, 1, "%s %s" % [what, ring])
			assert_between(s, 30.0, 95.0, "%s %s" % [what, ring])
			assert_not_null(ladle.get("mould"))
			assert_true(_sound(ladle))


# --- Saved and loaded -----------------------------------------------------------------------------------

## Plays a job to `part`, takes its state through JSON into a new machine and plays that to the end.
func _reload(script: GDScript, job: Dictionary, part: float) -> void:
	var first: Node3D = _made(script)
	first.call("begin", job.duplicate())
	var what: String = "%s at %.2f" % [script.resource_path.get_file(), part]
	_play(first, FRAME, 400.0, part)
	for k: int in 40:  # a little on: something is in the air
		first.call("bot", FRAME)
		first.call("tick", FRAME)
	var had: float = first.call("progress")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(first.call("to_state")))
	first.free()
	ends = 0
	var second: Node3D = _made(script)
	second.call("begin", job.duplicate())
	second.call("from_state", kept)
	assert_almost_eq(float(second.call("progress")), had, 0.02, what)
	assert_eq(ends, 0, what + ": loading ends nothing")
	_play(second)
	assert_eq(ends, 1, what + " goes on to the end")
	second.free()


func test_a_save_in_the_middle_goes_on_where_it_was() -> void:
	for part: float in [0.0, 0.3, 0.6]:
		_reload(Crane, _job("bronze", "load"), part)
		_reload(Furnace, _job("steel", "heat"), part)
		for ring: String in ["copper", "bronze", "steel"]:
			_reload(Ladle, _job(ring, "pour"), part)
		_reload(Ladle, _job("cold", "cool"), part)
	for part: float in [0.0, 0.3, 0.45, 0.7]:
		var job: Dictionary = _mast_and_ring(2)
		_reload(Crane, job, part)
		(job["lift"] as Node3D).free()


## Saved in the moment before a ring lies on its seat: it is set down after the load, and counts.
func test_a_save_a_hand_above_the_seat_still_ends() -> void:
	var job: Dictionary = _mast_and_ring(2)
	var crane: Node3D = _made(Crane)
	crane.call("begin", job)
	_play(crane, FRAME, 400.0, 0.9995)
	assert_eq(ends, 0)
	assert_eq(crane.get("lift_state"), "wind")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(crane.call("to_state")))
	crane.free()
	var second: Node3D = _made(Crane)
	second.call("begin", job)
	second.call("from_state", kept)
	_play(second, FRAME, 60.0, 2.0)
	assert_eq(ends, 1, "the ring is up")
	(job["lift"] as Node3D).free()


# --- Slow frames, fast time -----------------------------------------------------------------------------

func test_large_steps_change_nothing() -> void:
	for step: float in [0.05, 8.0 / 60.0, 0.4]:
		for e: Array in [[Crane, _job("glass", "load")], [Furnace, _job("cold", "heat")], [Ladle, _job("copper", "pour")], [Ladle, _job("bronze", "pour")], [Ladle, _job("steel", "pour")], [Ladle, _job("cold", "cool")], [Crane, _mast_and_ring(4)]]:
			var m: Node3D = _made(e[0])
			m.call("begin", e[1])
			ends = 0
			var s: float = _play(m, step)
			assert_eq(ends, 1, "%s %s in steps of %.2f s (%.0f s, at %.2f)" % [(e[0] as GDScript).resource_path.get_file(), (e[1] as Dictionary).get("kind", ""), step, s, m.call("progress")])
			assert_true(_sound(m))
			m.free()


func test_the_same_hands_give_the_same_swing_at_any_frame_rate() -> void:
	var ends_at: Array[Vector2] = []
	for n: int in [120, 40, 5]:
		var crane: Node3D = _made(Crane)
		crane.call("begin", _job("copper", "load"))
		seat.press = false
		seat.bot_axis = Vector2(0, 1)
		for k: int in n:
			crane.call("tick", 2.0 / n)
		ends_at.append((crane.get("pos") as Vector2) + (crane.get("sway") as Vector2))
		crane.free()
	assert_almost_eq(ends_at[0].distance_to(ends_at[1]), 0.0, 0.03)
	assert_almost_eq(ends_at[0].distance_to(ends_at[2]), 0.0, 0.03)


# --- Feel -----------------------------------------------------------------------------------------------

func test_the_hook_swings_out_and_settles() -> void:
	var crane: Node3D = _made(Crane)
	crane.call("begin", _job("copper", "load"))
	seat.bot_axis = Vector2(0, 1)
	var widest: float = 0.0
	for k: int in 90:
		crane.call("tick", FRAME)
		widest = maxf(widest, (crane.get("sway") as Vector2).length())
	assert_gt((crane.get("pos") as Vector2).x, Crane.START.x + 2.0, "it answers the keys")
	assert_between(widest, 0.15, Crane.SWING_MAX, "the hook lags behind")
	seat.bot_axis = Vector2.ZERO
	for k: int in 60 * 5:
		crane.call("tick", FRAME)
	assert_lt((crane.get("sway") as Vector2).length(), 0.03, "it hangs still again")
	assert_lt((crane.get("vel") as Vector2).length(), 0.001)


func test_the_keys_follow_the_view() -> void:
	var cam := Camera3D.new()
	yard.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(yard.to_global(Vector3(0, 12, 18)), yard.to_global(Vector3(0, 0, 4)), yard.global_basis.y)
	var crane: Node3D = _made(Crane)
	crane.call("begin", _job("copper", "load"))
	seat.bot_axis = Vector2(1, 0)
	for k: int in 60:
		crane.call("tick", FRAME)
	assert_gt((crane.get("pos") as Vector2).x, Crane.START.x + 0.8, "right of this picture is along the rails")
	assert_almost_eq((crane.get("pos") as Vector2).y, 0.0, 0.05)
	ends = 0
	_play(crane)
	assert_eq(ends, 1, "the test player steers by the picture too")


func test_a_wrong_crate_goes_home_and_costs_nothing() -> void:
	var crane: Node3D = _made(Crane)
	crane.call("begin", _job("glass", "load"))
	var wrong: Dictionary = (crane.get("crates") as Array)[0]
	assert_false(bool(wrong["good"]))
	var home: Vector3 = wrong["home"]
	crane.set("pos", Vector2(home.x + 0.5, home.z - 0.3))
	var back: Array = []
	crane.connect("went_back", func(id: String) -> void: back.append(id))
	var said: bool = false
	crane.call("tick", FRAME)
	for k: int in 60 * 8:
		seat.press = back.is_empty()
		seat.bot_axis = Vector2.ZERO
		crane.call("tick", FRAME)
		said = said or (not back.is_empty() and seat.line.begins_with("~ Not for this ring"))
	assert_eq(back, [str(wrong["id"])])
	assert_true(said, "it says so")
	assert_almost_eq((wrong["node"] as Node3D).position.distance_to(home), 0.0, 0.001, "it stands where it stood")
	assert_eq(crane.call("progress"), 0.0)
	_play(crane)
	assert_eq(ends, 1)


func test_more_than_the_recipe_asks_goes_back_too() -> void:
	var crane: Node3D = _made(Crane)
	crane.call("begin", {"crates": [{"id": "a", "sign": "copper", "good": true}, {"id": "b", "sign": "copper", "good": true}, {"id": "c", "sign": "tin", "good": true}], "need": {"copper": 1, "tin": 5}, "to": "furnace"})
	_play(crane)
	assert_eq(ends, 1, "one tin is all there is, so one is enough")
	assert_eq(((crane.call("to_state") as Dictionary)["sent"] as Array).size(), 2)


func test_nothing_melts_outside_the_band_and_nothing_is_lost() -> void:
	var furnace: Node3D = _made(Furnace)
	furnace.call("begin", _job("copper", "heat"))
	for k: int in 60 * 20:
		furnace.call("tick", FRAME)
	assert_eq(furnace.call("progress"), 0.0, "a cold fire melts nothing")
	_play(furnace, FRAME, 400.0, 0.4)
	var had: float = furnace.call("progress")
	seat.bot_axis = Vector2(0, 1)
	for k: int in 60 * 30:
		furnace.call("tick", FRAME)
	assert_gt(float(furnace.get("temp")), float(furnace.get("high")), "far too hot")
	var hot: float = furnace.call("progress")
	assert_gte(hot, had)
	seat.bot_axis = Vector2(0, -1)
	for k: int in 60 * 30:
		furnace.call("tick", FRAME)
	assert_gte(float(furnace.call("progress")), hot, "what is melted stays melted")


func test_a_flood_spits_and_fills_slower_than_a_good_stream() -> void:
	var ladle: Node3D = _made(Ladle)
	ladle.call("begin", _job("copper", "pour"))
	assert_eq(ladle.call("good", 0.0), 0.0)
	assert_eq(ladle.call("good", 0.5), 1.0)
	assert_lt(float(ladle.call("good", 1.0)), 0.5)
	assert_gt(float(ladle.call("good", 1.0)), 0.0, "but it still fills")
	assert_lt(float(ladle.call("good", 0.1)), 0.6)


func test_no_metal_runs_beside_the_cup() -> void:
	var ladle: Node3D = _made(Ladle)
	ladle.call("begin", _job("copper", "pour"))
	seat.bot_axis = Vector2(0, 1)
	for k: int in 60 * 12:
		ladle.call("tick", FRAME)
	assert_eq(float(ladle.get("flow")), 0.0)
	assert_eq(ladle.call("progress"), 0.0)


func test_the_view_and_the_words_are_there_at_every_machine() -> void:
	for e: Array in [[Crane, _job("copper", "load")], [Furnace, _job("copper", "heat")], [Ladle, _job("copper", "pour")], [Ladle, _job("cold", "cool")]]:
		var m: Node3D = _made(e[0])
		m.call("begin", e[1])
		var view: Dictionary = m.call("view")
		assert_true(view["at"] is Node3D and view["look"] is Node3D and view["fwd"] is Vector3 and float(view["distance"]) > 5.0)
		assert_false((view["keys"] as Array).is_empty())
		m.call("tick", FRAME)
		assert_ne(seat.line, "")
		assert_false("!" in seat.line)
		assert_true(seat.line.begins_with("~ ") or seat.line.begins_with("E   "), seat.line)
		m.free()


# --- No hands, and any hands ------------------------------------------------------------------------------

func test_letting_go_of_everything_is_always_safe() -> void:
	for e: Array in [[Crane, _job("bronze", "load")], [Furnace, _job("steel", "heat")], [Ladle, _job("bronze", "pour")], [Ladle, _job("steel", "pour")], [Ladle, _job("cold", "cool")], [Crane, _mast_and_ring(3)]]:
		var m: Node3D = _made(e[0])
		m.call("begin", e[1])
		_play(m, FRAME, 400.0, 0.45)
		var had: float = m.call("progress")
		seat.press = false
		seat.bot_axis = Vector2.ZERO
		for k: int in 60 * 30:
			m.call("tick", FRAME)
		assert_gte(float(m.call("progress")), had - 0.001, "nothing is lost")
		for k: int in 60 * 20:  # and he walks away
			m.call("_process", FRAME)
		assert_gte(float(m.call("progress")), had - 0.001)
		assert_true(_sound(m))
		if ends == 0:
			_play(m)
		assert_gt(ends, 0, "it can be taken up again")
		ends = 0
		m.free()


func test_ten_minutes_of_random_keys_never_get_it_stuck() -> void:
	var rng := RandomNumberGenerator.new()
	for e: Array in [[Crane, _job("glass", "load")], [Furnace, _job("glass", "heat")], [Ladle, _job("bronze", "pour")], [Ladle, _job("steel", "pour")], [Ladle, _job("cold", "cool")], [Crane, _mast_and_ring(0)]]:
		var m: Node3D = _made(e[0])
		m.call("begin", e[1])
		ends = 0
		rng.seed = 41
		var t: float = 0.0
		var next: float = 0.0
		var best: float = 0.0
		while t < 600.0:
			if t >= next:
				next = t + rng.randf_range(0.1, 2.5)
				seat.press = rng.randf() < 0.45
				seat.bot_axis = Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			var step: float = rng.randf_range(0.02, 0.07)
			m.call("tick", step)
			t += step
			best = maxf(best, m.call("progress"))
			if float(m.call("progress")) < best - 0.001:
				fail_test("something was lost")
				break
		assert_true(_sound(m))
		if ends == 0:
			_play(m)
		assert_eq(ends, 1, "%s ends once, and can always be finished" % (e[0] as GDScript).resource_path.get_file())
		m.free()
