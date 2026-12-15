extends RefCounted
## [F147] The same starts at four ways of moving, judged against each other.

const Fixture := preload("res://systems/fable/f146/journey_fixture.gd")
const Bearing := preload("res://systems/fable/f146/bearing_probe.gd")
const LaneField := preload("res://systems/fable/f146/lane_field.gd")
const Oracle := preload("res://systems/fable/f146/dry_oracle.gd")
const LineUp := preload("res://systems/fable/f147/ramp_line_up.gd")
const Follower := preload("res://systems/fable/f147/speed_follower.gd")

const MODES := [
	{"name": "walk", "boost": false, "react": 0.0},
	{"name": "walk +0.25 s", "boost": false, "react": 0.25},
	{"name": "boost", "boost": true, "react": 0.0},
	{"name": "boost +0.25 s", "boost": true, "react": 0.25},
]


static func run(fx: Fixture, stride: int = 1, use_field: bool = false, bank: String = "east", line_up: bool = false) -> Array[Dictionary]:
	var heading: Callable = Bearing.game_heading(fx)
	if use_field:
		heading = Bearing.field_heading(fx, LaneField.new(fx.globe, fx.town, fx.home))
	var follower := Follower.new(fx.globe, fx.pad)
	if line_up:
		var inner := heading
		heading = func(here: Vector3) -> Vector3:
			return LineUp.aim(fx.town, here, false, follower.speed_now, inner.call(here))
	var oracle := Oracle.new(fx.globe, fx.town, fx.home)
	oracle.solve(Bellford.bridge_fixed())
	var starts := PackedInt32Array()
	for c: int in fx.bank_edges()[bank]:
		if oracle.metres(c) < INF:  # F146: four river islands have no dry way at all
			starts.append(c)
	var out: Array[Dictionary] = []
	for mode: Dictionary in MODES:
		var sum := {"mode": mode.name, "starts": 0, "lane": 0, "reversals": 0, "walks_reversed": 0, "rail": 0, "shore": 0, "secs": 0.0, "metres": 0.0, "events": []}
		for i: int in range(0, starts.size(), stride):
			var got: Dictionary = follower.run(fx.ground(starts[i]), heading, mode.boost, mode.react, 900.0)
			sum.starts += 1
			sum.lane += 1 if got.end == "lane" else 0
			if got.end != "lane":
				var a: Vector3 = heading.call(got.at)
				print("[f147]     not arrived: cell %d from site %s, stopped at site %s (bridge local %s), aim at site %s, %d shore contacts" % [starts[i], fx.site_m(fx.ground(starts[i])).round(), fx.site_m(got.at).round(), fx.town.bridge.to_local(got.at).round(), fx.site_m(a).round(), got.shore])
			sum.reversals += (got.reversals as Array).size()
			sum.walks_reversed += 1 if not (got.reversals as Array).is_empty() else 0
			sum.rail += got.rail
			sum.shore += got.shore
			sum.secs += got.secs
			sum.metres += got.walked_m
			for r: Dictionary in got.reversals:
				(sum.events as Array).append({"cell": starts[i], "site": fx.site_m(r.at), "turn": r.turn_deg, "speed": r.speed, "deck": fx.town.bridge.to_local(r.at)})
		out.append(sum)
	return out


static func report(fx: Fixture, rows: Array[Dictionary]) -> void:
	for r: Dictionary in rows:
		print("[f147]  %-14s %d starts, %d reached the lane, %d reversals on %d walks, %d rail and %d shore contacts, mean %.0f s and %.0f m" % [r.mode, r.starts, r.lane, r.reversals, r.walks_reversed, r.rail, r.shore, r.secs / maxf(r.starts, 1), r.metres / maxf(r.starts, 1)])
		var where: Dictionary = {}
		for e: Dictionary in r.events:
			var key := "bridge x %d m, z %d m" % [roundi(e.deck.x / 4.0) * 4, roundi(e.deck.z / 4.0) * 4]
			where[key] = int(where.get(key, 0)) + 1
		var keys: Array = where.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return where[a] > where[b])
		for k: String in keys.slice(0, 6):
			print("[f147]     %d at %s" % [where[k], k])
