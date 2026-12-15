extends "res://tools/fable/f076/slot_swap.gd"
## F079 harness: a fully staffed Verdance in the real game, and what its crew costs at
## Continue, on every frame, on the far step and at a save.
##
## "Fully staffed" is the Bot Fabricator's own limit for the planet
## (BotFabricator.cap_for_cells: 98 robots on Verdance), spread over the ten bases as
## six Scoopies, two Haul Bugs and two Skimmers each, less two. Lumi stands at home, so
## the home crew are live bodies and the other nine crews are records.

const FRAME := 1.0 / 60.0

var hubs: Array[int] = []


func cap() -> int:
	return BotFabricator.cap_for_cells(orbit().globe.grid.cell_count())


## Hires up to `total` robots, base by base (call again with a higher total to add).
func staff(total: int) -> void:
	var c := crew()
	hubs = []
	for site: Dictionary in orbit().globe.sites:
		hubs.append(int(site["cell"]))
	var order: Array = ["scoopie", "haulbug", "skimmer", "scoopie", "scoopie", "haulbug", "scoopie", "skimmer", "scoopie", "scoopie"]
	var i := c.units.size()
	while c.units.size() < total:
		var hub: int = hubs[i % hubs.size()]
		c.spawn(str(order[(i / hubs.size()) % order.size()]), 0, hub, hub)
		i += 1


## Cleans everything a base's crew can reach, through the game's one cell writer.
func finish(hub: int) -> void:
	var c := crew()
	var g := orbit().globe
	var lim := c.region_m() + 40.0
	for cell: int in g.grid.cells_around(hub, c.rings * 2 + 10):
		if g.grid.centers[cell].angle_to(g.grid.centers[hub]) * g.grid.radius_m <= lim and SphereWork._dirty(g.cells, cell):
			SphereWork.write_cell(g.cells, g.field, cell, 0.0)


func far_count() -> int:
	return crew().units.filter(func(u: Dictionary) -> bool: return u["bot"] == null).size()


## `frames` of play with the crew's tick timed. With `gate` the far step is the gate's.
## Returns microseconds: {frames, far (the frames that held a far step), plain (the others)}.
func measure(frames: int, gate: RefCounted = null) -> Dictionary:
	var c := crew()
	c.set_process(false)
	var keep := c.far_every
	var acc := 0.0
	if gate != null:
		c.far_every = 1e12
	var all: Array = []
	var far: Array = []
	var plain: Array = []
	for k: int in frames:
		await host.get_tree().physics_frame
		var before := c._far_acc
		var t0 := Time.get_ticks_usec()
		c.tick(FRAME)
		var stepped := c._far_acc < before
		if gate != null:
			acc += FRAME
			if acc >= keep:
				gate.call("step_far", acc)
				acc = 0.0
				stepped = true
		var us := float(Time.get_ticks_usec() - t0)
		all.append(us)
		if stepped:
			far.append(us)
		else:
			plain.append(us)
	if gate != null:
		c._far_acc = 0.0
	c.far_every = keep
	c.set_process(true)
	return {"frames": all, "far": far, "plain": plain}


static func mean(a: Array) -> float:
	var s := 0.0
	for v: float in a:
		s += v
	return s / maxf(1.0, float(a.size()))


static func median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2]) if not b.is_empty() else 0.0


## What a far step adds to a frame: the typical far-step frame less the typical other frame.
static func far_extra(m: Dictionary) -> float:
	return median(m["far"]) - median(m["plain"])


static func top(a: Array) -> float:
	var m := 0.0
	for v: float in a:
		m = maxf(m, v)
	return m


## Continue and save, timed once each: milliseconds.
func save_and_restore() -> Dictionary:
	var c := crew()
	var crews := orbit().crews
	var t0 := Time.get_ticks_usec()
	var d := crews.save_crew()
	var t1 := Time.get_ticks_usec()
	crews.region_summary(orbit().globe.site_manager)
	var t2 := Time.get_ticks_usec()
	var back: Dictionary = JSON.parse_string(JSON.stringify(d))
	var t3 := Time.get_ticks_usec()
	c.from_dict(back)
	var t4 := Time.get_ticks_usec()
	c.tick(FRAME)
	var t5 := Time.get_ticks_usec()
	return {"save_crew": (t1 - t0) / 1000.0, "region_summary": (t2 - t1) / 1000.0, "restore": (t4 - t3) / 1000.0, "first_tick": (t5 - t4) / 1000.0}
