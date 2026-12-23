extends Node3D
## A job of the outer islands that is more than spots to press E at (a "job" step with "play" in
## planet.json hubs[].chain): the terns' way home (tern_walk.gd), the cannery's valves
## (valve_play.gd), the Far Light's crane (crane_play.gd). island_jobs.gd makes it when Lumi lands,
## asks it where the spots go, and passes the card's and the test player's questions on.

const Props := preload("res://planet/planets/tidewell/outer_props.gd")

var jobs: Node3D  # island_jobs.gd
var world: Node
var step: Dictionary
var field: SphereField
var lumi: Patch


func setup(from: Node3D, of: Dictionary) -> void:
	jobs = from
	step = of
	world = from.get_parent()
	field = world.get("field") as SphereField
	lumi = world.get("patch") as Patch


## The spots of the job, to be saved: [[x, y, z, hex]]. Laid like any other job's unless the play
## needs a place of its own.
func plan() -> Array:
	return await jobs.call("_plan_spots")


## The spots are known: put up what stands there.
func lay_out() -> void:
	pass


## See HubPurpose.job_focus.
func focus() -> Dictionary:
	return {}


## For the test player: what E does at the focus.
func use_focus() -> void:
	pass


func state() -> Dictionary:
	return jobs.call("_state")


func due() -> bool:
	return jobs.call("_is_due")


func done(k: int) -> bool:
	return jobs.call("_is_done", k)


func count() -> int:
	return (state().get("spots", []) as Array).size()


func spot_at(k: int) -> Vector3:
	return jobs.call("_spot_at", k)


func spot_hex(k: int) -> int:
	return int(state()["spots"][k][3])


func says(text: String) -> String:
	return jobs.call("_counted", text)


## The card while a hex is in the way.
func clear_first(hex: int, text: String) -> Dictionary:
	return {"pos": field.terrain.ground(field.hex_center(hex).normalized()), "text": tr(text), "hex": hex,
		"have": mini(floori((field as HexField).removed_fraction(hex) * 100.0), 99), "need": 100}


func clean(hex: int) -> bool:
	return (field as HexField).is_clean(hex)


## Something with E at it. Free of heaps, and before a bale that lies there.
func usable(n: Node3D, reach: float, words: Callable, on_use: Callable, open: Callable) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	use.mark_build(use.register(n, reach, words, on_use, open), true)


func read(title: String, body: String) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	var orbit: Node = world.get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	Audio.play("sweep", 1.3, -4.0)
	viewer.show_doc({"kind": "letter", "header": "A   N O T I C E", "title": title, "body": body})


## Land, or the sea's surface over it.
func top(dir: Vector3, hex: int) -> Vector3:
	var at: Vector3 = field.terrain.ground(dir.normalized())
	return at - at.normalized() * SphereWater.BELOW_LAND if field.is_water(hex) else at
