extends "res://planet/planets/tidewell/island_jobs.gd"
## The work only one of Anvil's bases has: the points down Switchback Yard's bank, the numbered pots
## in Blackglass Cut, Pipe Orchard's fruit trees, Ribbon Mill's rolling stands, Edwin's logbooks at
## Tallstack, Lantern Court's lanterns and the slag gates at The Pour. Each is a "job" step of the
## base's chain (data/planets/anvil/planet.json hubs[].chain). How a job works, and what its keys
## mean: planet/planets/tidewell/island_jobs.gd. Looks: foundry_job_props.gd.


func _init() -> void:
	name = "FoundryJobs"
	planet = "anvil"
	props = preload("res://planet/planets/anvil/foundry_job_props.gd")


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
