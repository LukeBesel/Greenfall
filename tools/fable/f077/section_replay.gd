extends "res://tools/fable/f076/slot_swap.gd"
## F077 harness: a painted Command area (a "section") finished by the real crew in the
## real game, with the save file captured around the final clear and replayed.
##
## What must happen once per section, and where the game does it:
##   reward   scenes/slice_orbit.gd on_hex_clean: the hex bonus and salvage Parts, once
##            per hex ever (GameState.orbit.hexes_paid)
##   notice   SphereCrew.area_finished -> "Area clean!" (planet/orbit/orbit_crews.gd)
##   next     the robots of the section get "sweep_near" and take new hexes close by
## The ledger counts all three from the game's own signals.

const AREA_LINE := "Area clean!"

var patch: Array[int] = []
var ledger: Dictionary = {}


func reset_ledger() -> void:
	ledger = {"area_signal": 0, "area_notice": 0, "paid": {}, "hex_events": {}, "cleaned": {}}


## Counts on the open game's crew and bus. Call after every build.
func watch() -> void:
	crew().area_finished.connect(func(_n: int) -> void: ledger["area_signal"] += 1)
	crew().cell_cleaned.connect(func(c: int) -> void: ledger["cleaned"][c] = int(ledger["cleaned"].get(c, 0)) + 1)
	if not EventBus.toast.is_connected(_on_toast):
		EventBus.toast.connect(_on_toast)
		EventBus.hex_cleaned.connect(_on_hex)


func unwatch() -> void:
	if EventBus.toast.is_connected(_on_toast):
		EventBus.toast.disconnect(_on_toast)
		EventBus.hex_cleaned.disconnect(_on_hex)


func _on_toast(text: String, _kind: String) -> void:
	if text.begins_with(TranslationServer.translate(AREA_LINE).left(11)):
		ledger["area_notice"] += 1


func _on_hex(hid: int, _center: Vector3, bonus: BigNum) -> void:
	ledger["hex_events"][hid] = int(ledger["hex_events"].get(hid, 0)) + 1
	if bonus != null and bonus.to_float() > 0.0:
		ledger["paid"][hid] = int(ledger["paid"].get(hid, 0)) + 1


## Three touching junk hexes near home, each worked down to `left` (as a crew that has
## nearly finished would leave them), painted as one Clean area, and `robots` Scoopies.
func stage(left: float = 0.056, robots: int = 3) -> void:
	var c := crew()
	var home: int = c.hub_cell
	patch = []
	for cell: int in c.grid.cells_around(home, 6):
		if not c.cells.is_dirty(cell) or cell == home:
			continue
		var nbs: Array[int] = []
		for nb: int in c.grid.neighbors(cell):
			if c.cells.is_dirty(nb) and nb != home:
				nbs.append(nb)
		if nbs.size() >= 2:
			patch = [cell, nbs[0], nbs[1]]
			break
	for cell: int in patch:
		c.work_cell(cell, left)
		c.set_zone_cell("clean", cell, true)
	for i: int in robots:
		c.spawn("scoopie", 0, home, home, "F077-%d" % i)


func dirty_left() -> Array[int]:
	var out: Array[int] = []
	for cell: int in patch:
		if crew().cells.is_dirty(cell):
			out.append(cell)
	return out


func painted() -> int:
	return (crew().zones.get("clean", {}) as Dictionary).size()


## Puts `d` in the profile's slot and continues it, as if the game had been closed at
## that save. The ledger keeps counting across the load.
func replay(d: Dictionary) -> void:
	await quit(false)
	SaveManager.write_dict(SaveManager.slot_path(), d)
	await continue_game(SaveManager.profile_slot)
	watch()


## What the open game has paid for the section's hexes, from the save data itself.
func paid_in_save() -> int:
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	var n := 0
	for cell: int in patch:
		if paid.has(str(cell)):
			n += 1
	return n


## Jobs right now: {robot: cell}. No cell may appear twice.
func jobs() -> Dictionary:
	var out := {}
	for u: Dictionary in crew().units:
		out[str(u["name"])] = int(u["job"])
	return out


## How far (in hexes of 10 m) each robot's current job is from the section.
func job_distance_m() -> Array:
	var out: Array = []
	var g := crew().grid
	for u: Dictionary in crew().units:
		if int(u["job"]) < 0:
			continue
		var best := INF
		for cell: int in patch:
			best = minf(best, g.centers[int(u["job"])].angle_to(g.centers[cell]) * g.radius_m)
		out.append(snappedf(best, 0.1))
	return out
