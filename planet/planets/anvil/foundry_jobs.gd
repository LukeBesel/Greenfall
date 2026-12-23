extends "res://planet/planets/tidewell/island_jobs.gd"
## The work only one of Anvil's bases has: grass over Slagback's slag, Stillwater's valves, Barge
## Cut's mooring posts, the digger's lost buckets at Bucket Bend, Raincatch's small
## funnels, the potters' bricks in Kiln Street, engine wheels at Roundhouse End, the bridge's beams at
## Twin Flues, the points down Switchback Yard's bank, the numbered pots
## in Blackglass Cut, Pipe Orchard's fruit trees, Ribbon Mill's rolling stands, Edwin's logbooks at
## Tallstack, Lantern Court's lanterns and the slag gates at The Pour. Each is a "job" step of the
## base's chain (data/planets/anvil/planet.json hubs[].chain). How a job works, and what its keys
## mean: planet/planets/tidewell/island_jobs.gd. Looks: foundry_job_props.gd.


const ROCKET_M: float = 11.0


func _init() -> void:
	name = "FoundryJobs"
	planet = "anvil"
	props = preload("res://planet/planets/anvil/foundry_job_props.gd")


## Not under the rocket's wing: where the landmark stands close to the pad, a third of the way round it.
func _dock_point(foot: Vector3) -> Vector3:
	var pad: Vector3 = _purpose.sm.pad_xf(_site).origin
	var near: Vector3 = super(foot)
	if near.distance_to(pad) > ROCKET_M:
		return near
	var up: Vector3 = foot.normalized()
	var reach: TargetReach = TargetReach.for_world(get_parent(), true)
	for turn: float in [1.2, -1.2, 1.9, -1.9]:
		var at: Vector3 = reach.open_spot(foot + (pad - foot).slide(up).normalized().rotated(up, turn) * float(_step.get("dock", DOCK_M)))
		if at.distance_to(pad) > ROCKET_M:
			return at
	return near


func _done_with(k: int) -> void:
	var n: int = (_state()["done"] as Array).size()
	match str(_step["id"]):
		"points":
			Audio.play("thud", 1.15, -3.0)
		"pots":
			Audio.play("sweep", 1.25, -4.0)
		"orchard":
			Audio.play("sweep", 1.1, -3.0)
		"stands":
			Audio.play("thud", 0.75 - 0.03 * n, -2.0)  # each stand runs down a little lower
		"logbooks":
			Audio.play("pop", 0.8, -4.0)
		"lanterns":
			Audio.play("ding", 0.7 + 0.05 * n, -4.0)
		"gates":
			Audio.play("thud", 0.6, -1.0)
		"buckets", "beams":
			Audio.play("thud", 1.0, -4.0)
		"funnels":
			Audio.play("ding", 0.6 + 0.04 * n, -5.0)
		"bricks":
			Audio.play("thud", 1.3, -5.0)
		"wheels":
			Audio.play("sweep", 0.9, -4.0)
		"turf":
			Audio.play("sweep", 1.0, -3.0)
		"valves":
			Audio.play("ding", 0.6 + 0.05 * n, -6.0)
			Audio.play("sweep", 0.7, -4.0)
		"moorings":
			Audio.play("thud", 1.2, -5.0)
