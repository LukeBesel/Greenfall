class_name OldOrders
extends RefCounted
## [oldsaves] Every order Verdance's story steps ever had, by the marks a save of that day carries
## (GameState.flags.objectives_*). The save holds only a step NUMBER, and between two marks the list
## changed several times: read against one order of that time, a save could land past a step it never
## did ("Rebuild Landing Yard" in saves of 15 to 17 November, the first robot and the Bot Bay in
## saves of 9 to 12 November, ten clean hexes in saves of 26 November). So the number is read against
## all of them and the earliest unfinished step wins. What is already met passes silently right after
## (Objectives._catch_up), so nothing is asked for twice. Never edit a list here; add a new one.

const EARLY: String = "dump3 compartment scoop_size baler power tower "
const LATE: String = "hub_fly_3 hub_wake_3 haul tower2 research1 hex20 rocket_tier_2 base3 hub_fly_4 hub_wake_4"

## No mark: 7 and 8 November, before the four first steps.
const UNMARKED: Array[String] = [
	"power hex robot zone haul base2 seed base3",
	"power hex robot zone haul seed base2 base3",
	"power tower hex robot zone haul seed base2 tower2 base3"]
## objectives_v2: 8 to 13 November, with the zone step.
const V2: Array[String] = [
	EARLY + "hex robot zone haul seed base2 tower2 base3",
	EARLY + "hex bench2 robot zone haul seed base2 tower2 base3",
	EARLY + "hex hex3 bench2 robot zone haul seed base2 tower2 base3",
	EARLY + "hex hex2 hex3 bench2 robot zone haul seed base2 tower2 base3",
	EARLY + "hex hex2 hex3 bench2 robot zone haul seed hex10 base2 tower2 research1 hex20 base3",
	EARLY + "glim hex hex2 hex3 bench2 robot zone haul seed hex10 base2 tower2 research1 hex20 base3",
	EARLY + "hex hex2 hex3 bench2 robot zone seed hex10 base2 haul tower2 research1 hex20 base3",
	EARLY + "glim hex hex2 hex3 bench2 robot zone seed hex10 base2 haul tower2 research1 hex20 base3",
	EARLY + "glim hex hex2 hex3 bench2 robot zone hub_fly_2 hub_wake_2 seed hex10 base2 haul hub_wake_3 tower2 research1 hex20 rocket_mk2 hub_wake_4 base3",
	EARLY + "glim hex hex2 hex3 bench2 robot zone seed hub_fly_2 hub_wake_2 hex10 base2 haul hub_wake_3 tower2 research1 hex20 rocket_tier_2 hub_wake_4 base3",
	EARLY + "glim hex hex2 hex3 bench2 robot zone seed hub_fly_2 hub_wake_2 hex10 base2 haul hub_fly_3 hub_wake_3 tower2 research1 hex20 rocket_tier_2 hub_fly_4 hub_wake_4 base3",
	EARLY + "glim hex hex2 hex3 bench2 robot zone seed hub_fly_2 hub_wake_2 hex10 base2 haul hub_fly_3 hub_wake_3 tower2 research1 hex20 rocket_tier_2 base3 hub_fly_4 hub_wake_4",
	EARLY + "glim hex hex2 hex3 bench2 robot zone seed hub_fly_2 hub_wake_2 hex10 base2 " + LATE,
	EARLY + "glim hex hex2 bench2 robot zone hex3 seed hub_fly_2 hub_wake_2 hex10 base2 " + LATE,
	EARLY + "glim hex bench2 robot zone hex2 hex3 seed hub_fly_2 hub_wake_2 hex10 base2 " + LATE]
## objectives_v3: 13 to 15 November.
const V3: Array[String] = [EARLY + "glim hex bench2 robot hex2 hex3 seed hub_fly_2 hub_wake_2 hex10 base2 " + LATE]
## objectives_v4: 15 November to 9 December.
const V4_LATE: String = "hub_fly_3 hub_wake_3 tower2 research1 hex20 rocket_tier_2 base3 hub_fly_4 hub_wake_4"
const V4: Array[String] = [
	EARLY + "glim hex bench2 robot hex2 hex3 seed robot2 haul hex10 map shuttle hub_fly_2 hub_wake_2 base2 " + V4_LATE,
	EARLY + "glim hex bench2 robot hex2 hex3 seed robot2 haul hex10 map base2 shuttle hub_fly_2 hub_wake_2 " + V4_LATE]
## objectives_v4 and objectives_journey without objectives_v5: 8 to 11 December, the walk with the planting steps.
const V4_WALK: Array[String] = [EARLY + "glim hex bench2 robot hex2 hex3 seed robot2 haul hex10 map base2 hub_fly_2 hub_wake_2 shuttle " + V4_LATE]
## objectives_v5 without objectives_journey: 26 November to 11 December.
const V5: Array[String] = [
	"dump3 compartment baler power tower glim hex bench2 robot hex3 robot2 haul hex10 base2 shuttle hub_fly_2 hub_wake_2 " + V4_LATE,
	"dump3 compartment baler power tower glim hex bench2 robot hex3 robot2 hex10 haul base2 shuttle hub_fly_2 hub_wake_2 " + V4_LATE]


## Steps whose id changed while the step stayed the same.
const RENAMED: Dictionary = {"rocket_mk2": "rocket_tier_2"}


## The orders a save with these flags can have been written in ([] = today's marks: nothing to do).
static func of(flags: Dictionary) -> Array[String]:
	if not flags.has("objectives_v2"):
		return UNMARKED
	if not flags.has("objectives_v3"):
		return V2
	if not flags.has("objectives_v4"):
		return V3
	if not flags.has("objectives_v5"):
		return V4_WALK if flags.has("objectives_journey") else V4
	return [] if flags.has("objectives_journey") else V5


## Today's step number for a save at `step` with these flags, `ids` being today's chain.
static func place(step: int, flags: Dictionary, ids: Array[String]) -> int:
	var out: int = -1
	for order: String in of(flags):
		var before: Array[String] = []
		for id: String in order.split(" ", false):
			before.append(str(RENAMED.get(id, id)))
		var at: int = Objectives.remap_step(step, before, ids)
		out = at if out < 0 else mini(out, at)
	return step if out < 0 else out
