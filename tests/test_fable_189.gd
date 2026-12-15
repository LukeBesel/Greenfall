extends GutTest

const Bugs := preload("res://planet/sites/scrap_beetles.gd")


# A recorded forward pass toward a piece of scrap or the beetle.
# The camera is aimed along -Z. Each frame records the offset to the beetle.
func trace(rate: int, side: float, speed: float) -> PackedVector3Array:
	var samples := PackedVector3Array()
	for frame in rate * 2:
		var t := float(frame) / rate
		samples.append(Vector3(side, -0.23 + sin(3.0 * t) * 0.05, -12 + speed * t))
	return samples


func throws(samples: PackedVector3Array, rate: int, threshold: float) -> int:
	var recovery := 0.0
	var flight := -1.0
	var hits := 0
	var delta := 1.0 / rate
	for offset in samples:
		recovery = maxf(0.0, recovery - delta)
		if flight >= 0.0:
			flight += delta / Bugs.TOSS_S
			if flight >= 1.0:
				hits += 1
				if hits == 2:
					break
				flight = -1.0
				recovery = 0.32
		elif recovery <= 0 and Bugs.in_reach(offset, Vector3.FORWARD) and Vector3.FORWARD.dot(offset.normalized()) > threshold:
			flight = 0.0
	return hits


func test_two_hit_aim() -> void:
	var stats: Dictionary = Economy.read_json("res://data/patch.json").stats
	for rate in [30, 60, 120]:
		var recordings := []
		for side in range(-40, 41):
			recordings.append(trace(rate, side * 0.1, float(stats.move_speed)))
		for gate: float in [0.72, 0.95, 0.97, 0.98, 0.99]:
			var wins := 0
			var accidental := 0
			var false_kills := 0
			for j in recordings.size():
				var distance := absi(j - 40)
				var hits := throws(recordings[j], rate, gate)
				if distance <= 15:
					wins += int(hits == 2)
				elif distance >= 30:
					accidental += int(hits > 0)
					false_kills += int(hits == 2)
			print("F189 hz=", rate, " threshold=", gate, " intended=", wins, "/31 stray_hits=", accidental, "/22 stray_kills=", false_kills)
			if gate == 0.98:
				assert_eq(wins, 31)
				assert_eq(accidental, 0)
			if gate == 0.72:
				assert_gt(false_kills, 0)
