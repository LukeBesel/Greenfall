extends RefCounted
## [F147] Follow a bearing with Lumi's own horizontal motor rule instead of metre steps.
##
## The speed rule is SphereMotor.step's horizontal part with data/patch.json "move" (accel, decel,
## ease, boost ramp), at 60 steps a second. The player model holds the stick along the arrow he saw
## `react_s` ago, and holds boost throughout when `boost` is set. Water stops him dead as the shore
## rule does; leaving the deck sideways counts as a rail contact.
##
## A reversal is the arrow itself swinging more than 120 degrees between two frames while Lumi is
## moving: the cue a player reads as "turn back".

const DT := 1.0 / 60.0
const REVERSE_DOT := -0.5

var globe: OrbitPlanet
var pad: Vector3
var arrive_m: float = 150.0
var speed: float = 4.6
var accel: float = 15.0
var decel: float = 20.0
var ease_rate: float = 11.0
var ease_floor: float = 1.5
var boost_mult: float = 4.0
var boost_ramp: float = 0.8
## Lumi's ground speed on the frame being stepped, for a bearing that wants it.
var speed_now: float = 0.0


func _init(p_globe: OrbitPlanet, p_pad: Vector3) -> void:
	globe = p_globe
	pad = p_pad
	var mv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/patch.json")).get("move", {})
	accel = float(mv.get("accel", accel))
	decel = float(mv.get("decel", decel))
	ease_rate = float(mv.get("ease_rate", ease_rate))
	ease_floor = float(mv.get("ease_floor", ease_floor))
	boost_mult = float(mv.get("boost_mult", boost_mult))
	boost_ramp = float(mv.get("boost_ramp", boost_ramp))


func floor_at(p: Vector3) -> Variant:
	if Bellford.deck_at(p):
		var span := Bellford.inst.bridge
		var local := span.to_local(p)
		local.y = span.deck_h(local.x)
		return span.to_global(local)
	if globe.cells.state[globe.grid.cell_at_exact(p)] == 5:
		return null
	return globe.terrain.ground(p.normalized())


## {end, secs, walked_m, top_mps, reversals: [{t, at, turn_deg, speed}], rail, shore, bends}
func run(start: Vector3, heading: Callable, boost: bool, react_s: float, max_s: float) -> Dictionary:
	var pos := start
	var hv := Vector3.ZERO
	var boost_t := 0.0
	var seen: Array[Vector3] = []
	var lag := maxi(0, roundi(react_s / DT))
	var last_dir := Vector3.ZERO
	var last_aim := Vector3.INF
	var reversals: Array[Dictionary] = []
	var rail := 0
	var shore := 0
	var bends := 0
	var walked := 0.0
	var top_seen := 0.0
	var t := 0.0
	var end := "long"
	var quiet := 0.0
	while t < max_s:
		if globe.terrain.on_service_road(pos) or pos.distance_to(pad) < arrive_m:
			end = "lane"
			break
		var up := pos.normalized()
		speed_now = hv.length()
		var aim: Vector3 = heading.call(pos)
		var dir := (aim - pos).slide(up).normalized()
		if last_aim != Vector3.INF and aim.distance_to(last_aim) > 3.0:
			bends += 1
		last_aim = aim
		quiet -= DT
		if last_dir != Vector3.ZERO and dir != Vector3.ZERO and last_dir.dot(dir) < REVERSE_DOT and hv.length() > 1.0 and quiet <= 0.0:
			reversals.append({"t": t, "at": pos, "turn_deg": rad_to_deg(last_dir.angle_to(dir)), "speed": hv.length()})
			quiet = 0.5
		if dir != Vector3.ZERO:
			last_dir = dir
		seen.append(dir)
		var w: Vector3 = seen[maxi(0, seen.size() - 1 - lag)]
		w = w.slide(up).normalized() if w != Vector3.ZERO else w
		hv = hv.slide(up)
		# SphereMotor.step, horizontal part.
		boost_t = move_toward(boost_t, 1.0 if boost and w.length() > 0.1 else 0.0, DT / maxf(boost_ramp, 0.01) * (1.0 if boost else 2.0))
		var ease_b := boost_t * boost_t * (3.0 - 2.0 * boost_t)
		var top := speed * lerpf(1.0, boost_mult, ease_b)
		var target := w * top
		var accelerating := target.length_squared() > hv.length_squared()
		var rate := accel if accelerating else decel
		if ease_b > 0.0 and accelerating:
			var walk := w * speed
			if hv.dot(walk) < walk.length_squared():
				rate = accel if walk.length_squared() > hv.length_squared() else decel
			elif ease_b > 0.01:
				rate = accel * 0.6
			if ease_b > 0.01:
				rate = maxf(rate, (top - speed) / maxf(boost_ramp, 0.01))
		if ease_rate > 0.0:
			rate = minf(rate, maxf((target - hv).length() * ease_rate, ease_floor))
		hv = hv.move_toward(target, rate * DT)
		var to: Variant = floor_at(pos + hv * DT)
		if to == null:
			if Bellford.deck_at(pos):
				rail += 1
			else:
				shore += 1
			# Patch's shore rule: keep the part of his speed that points along a free way.
			var kept := Vector3.ZERO
			for turn: float in [0.5, -0.5, 1.0, -1.0, 1.45, -1.45]:
				var slid := hv.rotated(up, turn) * cos(turn)
				var free: Variant = floor_at(pos + slid * DT)
				if free != null:
					kept = slid
					to = free
					break
			hv = kept
		if to != null:
			walked += pos.distance_to(to)
			pos = to
		top_seen = maxf(top_seen, hv.length())
		t += DT
	return {"end": end, "secs": t, "walked_m": walked, "top_mps": top_seen, "reversals": reversals, "rail": rail, "shore": shore, "bends": bends, "at": pos}
