extends RefCounted
## F117: runs the climber from every sampled standing point on the real ground and adds it up.

const Compare := preload("res://tools/fable/f116/compare.gd")
const Climber := preload("res://systems/fable/f117/climber.gd")

var c: Compare
var climber: Climber


func build() -> void:
	c = Compare.new()
	c.build()
	climber = Climber.new(c.clue, c.g.globe.terrain)


func free_all() -> void:
	c.free_all()


## `dug_out`: every part Lumi could walk to from the start within its signal reach is already
## found (the late game on a cleared bank), so only parts over water are left in range.
func run(level: int, stride: int, cue: bool, dug_out: bool = false) -> Dictionary:
	climber.range_m = c.range_at(level)
	var out := {"level": level, "walks": 0, "dig": 0, "silent": 0, "stuck": 0, "off": 0, "long": 0, "steps": 0, "straight": 0.0, "probes": 0,
		"other_part": 0, "worst_ratio": 1.0, "cued_steps": 0, "stuck_reading_max": 0.0, "stuck_example": {}}
	for k: int in range(0, c.shore.size(), stride):
		for pos: Vector3 in c.points(c.shore[k]):
			var hidden := PackedInt32Array()
			if dug_out:
				hidden = _hide_reachable(pos)
			var r := climber.walk(pos, cue)
			for i: int in hidden:
				c.field.part_found[i] = 0
			if int(r.first_part) < 0:
				continue
			out.walks += 1
			out[str(r.end)] += 1
			out.probes += int(r.probes)
			out.cued_steps += int(r.cued_steps)
			if str(r.end) == "dig":
				out.steps += int(r.steps)
				out.straight += maxf(0.0, float(r.first_d) - Climber.DIG_M)
				if int(r.part) != int(r.first_part):
					out.other_part += 1
				if float(r.first_d) > 4.0:
					out.worst_ratio = maxf(float(out.worst_ratio), float(r.steps) * Climber.STEP_M / (float(r.first_d) - Climber.DIG_M))
			elif str(r.end) == "stuck":
				if float(r.reading) > float(out.stuck_reading_max):
					out.stuck_reading_max = float(r.reading)
					out.stuck_example = {"cell": c.shore[k], "reading": snappedf(float(r.reading), 0.01), "steps": int(r.steps),
						"water_next_to_lumi": _wet_near(r.pos)}
	return out


func _hide_reachable(pos: Vector3) -> PackedInt32Array:
	var r := climber.range_m
	var dist := c.clue.walk_field(pos, r * 1.6 + 2.0 * GlobeSpec.HEX_M)
	var grid := c.g.globe.grid
	var hidden := PackedInt32Array()
	for cell: int in grid.cells_around(grid.cell_at(pos), int(ceil(r * 1.6 / 17.3)) + 2):
		for i: int in c.field.parts_in(cell):
			if c.field.part_found[i] == 1:
				continue
			var sig := float(Economy.rarity(c.field.part_rarity[i]).get("signal", 1.0))
			# Same test as F116: a part counts as reachable when its walk fits its own signal reach.
			if c.clue.walk_to_part(i, pos, dist) <= r * sig:
				c.field.part_found[i] = 1
				hidden.append(i)
	return hidden


func _wet_near(pos: Vector3) -> bool:
	var grid := c.g.globe.grid
	for n: int in grid.cells_around(grid.cell_at_exact(pos), 1):
		if c.g.globe.cells.state[n] == 5:
			return true
	return false


static func line(o: Dictionary, what: String) -> String:
	var digs := maxi(1, int(o.dig))
	return "%s coil %d: %d walks | dug %d, stuck %d, lamp off %d, silent %d, too long %d | %.2f m walked per straight metre (worst %.2f), %.1f readings taken per metre | ended at another part %d | cue steps %d | strongest reading when stuck %.2f %s" % [
		what, int(o.level), int(o.walks), int(o.dig), int(o.stuck), int(o.off), int(o.silent), int(o.long),
		float(o.steps) / maxf(1.0, float(o.straight)), float(o.worst_ratio), float(o.probes) / maxf(1.0, float(o.steps)),
		int(o.other_part), int(o.cued_steps), float(o.stuck_reading_max), str(o.stuck_example)]
