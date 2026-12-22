extends RefCounted
## F208. Who owns the violet pin? A search over every short order of the things that touch it,
## on the game's own functions: UsbClues.remember / update_pin (the clue that sets Juno's pin),
## Waypoint.set_personal / personal_point (the stored pin), the Command view's waypoint key
## (SphereCommand._set_pin: the same block again clears it; repeated here because it needs the
## live map), Tunes (a CD collected), and Continue (flags through JSON).
##
## Places: X the CD of clue A (where Juno's pin goes), CX the middle of X's block (what the
## waypoint key stores when the player points at that block), Q another block. `x_on_centre`
## makes X equal CX (a CD lying exactly on a block's middle).
##
## The model keeps what the game does not store: who put the pin there ("player" or "juno").

const Clues := preload("res://systems/usb_clues.gd")

const X := Vector3(1500.25, -4.5, 101.75)
const CX := Vector3(1501.0, -4.0, 102.0)
const Q := Vector3(-300.5, 1200.25, 40.0)
const ACTIONS: Array[String] = ["read_a", "read_b", "key_x", "key_q", "key_clear", "collect_a", "poll", "continue"]

var cd_a := ""
var cd_b := ""
var x_on_centre := false
var owner := ""          # "", "player", "juno"
var owner_cd := ""       # the CD Juno's pin is for
var spent: Array[String] = []   # clues read
var _keep: Array = []


func setup() -> void:
	var cds: Array = Treasures.cds("verdance")
	cd_a = str(cds[0].cd)
	cd_b = str(cds[1].cd)
	_keep = [GameState.flags, (Tunes.st()["found"] as Array).duplicate()]


func give_back() -> void:
	GameState.flags = _keep[0]
	Tunes.st()["found"] = _keep[1]


func start() -> void:
	GameState.flags = {}
	var found: Array = (_keep[1] as Array).duplicate()
	found.erase(cd_a)
	found.erase(cd_b)
	Tunes.st()["found"] = found
	owner = ""
	owner_cd = ""
	spent = []


func x() -> Vector3:
	return CX if x_on_centre else X


func key_point(block: String) -> Vector3:
	return CX if block == "x" else Q


## The block a point lies in, as SphereCommand.pin_cell would say.
func block_of(p: Vector3) -> String:
	if p == Vector3.ZERO:
		return ""
	return "x" if p.is_equal_approx(X) or p.is_equal_approx(CX) else "q"


func act(a: String) -> void:
	match a:
		"read_a", "read_b":
			var id := cd_a if a == "read_a" else cd_b
			var at := x() if a == "read_a" else Q + Vector3(900, 0, 0)
			var free := Waypoint.personal_point() == Vector3.ZERO
			if Clues.remember(id, at):
				spent.append(id)
				if free:
					owner = "juno"
					owner_cd = id
		"key_x", "key_q":
			# SphereCommand._set_pin: the pinned block again clears, any other block sets.
			var block := "x" if a == "key_x" else "q"
			if block_of(Waypoint.personal_point()) == block:
				Waypoint.set_personal(Vector3.ZERO)
				owner = ""
				owner_cd = ""
			else:
				Waypoint.set_personal(key_point(block))
				owner = "player"
				owner_cd = ""
		"key_clear":
			Waypoint.set_personal(Vector3.ZERO)
			owner = ""
			owner_cd = ""
		"collect_a":
			if not Tunes.is_found(cd_a):
				(Tunes.st()["found"] as Array).append(cd_a)
		"poll":
			# UsbClues._process, the pin part.
			var pin: Variant = GameState.flags.get(Clues.PIN)
			if pin is Dictionary:
				var id := str(pin.get("id", ""))
				Clues.update_pin(id, x() if id == cd_a else Vector3.ZERO, Tunes.is_found(id))
		"continue":
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


func key() -> String:
	return "%s|%s|%s|%s|%s|%s" % [Waypoint.personal_point(), GameState.flags.get(Clues.PIN, {}), owner, owner_cd, Tunes.is_found(cd_a), spent]


## What is wrong now, after the game has had its half-second poll. [] when nothing.
func faults(before_owner: String, before_point: Vector3, last: String) -> Array[String]:
	var out: Array[String] = []
	var p := Waypoint.personal_point()
	var player_acted := last.begins_with("key_")
	if before_owner == "player" and not player_acted and not p.is_equal_approx(before_point):
		out.append("the player's own waypoint was moved or cleared by the game")
	if owner == "player" and GameState.flags.get(Clues.PIN) is Dictionary and last == "poll":
		out.append("the player's own waypoint is still recorded as Juno's clue pin")
	if owner == "juno" and last == "poll" and Tunes.is_found(owner_cd) and p != Vector3.ZERO:
		out.append("Juno's pin still points at a CD that was collected")
	if owner == "juno" and last == "poll" and not Tunes.is_found(owner_cd) and not (GameState.flags.get(Clues.PIN) is Dictionary):
		out.append("Juno's pin lost its tie to the clue: it will not clear when the CD is collected")
	if last == "poll" and p == Vector3.ZERO and spent.size() > 0:
		for id: String in spent:
			if not Tunes.is_found(id):
				out.append("a clue was read, its CD is not collected, and no pin points at it")
				break
	return out


func snapshot() -> Dictionary:
	return {"flags": GameState.flags.duplicate(true), "found": (Tunes.st()["found"] as Array).duplicate(), "owner": owner, "cd": owner_cd, "spent": spent.duplicate()}


func restore(s: Dictionary) -> void:
	GameState.flags = (s.flags as Dictionary).duplicate(true)
	Tunes.st()["found"] = (s.found as Array).duplicate()
	owner = s.owner
	owner_cd = s.cd
	spent.assign(s.spent)


## Breadth-first over orders of actions. Returns {states, edges, first: {fault: shortest trace},
## continue_diff: traces where Continue changed what the next actions do}.
func search(max_depth: int = 7) -> Dictionary:
	start()
	var seen := {key(): true}
	var frontier: Array = [[snapshot(), PackedStringArray()]]
	var first := {}
	var edges := 0
	for depth: int in max_depth:
		var next: Array = []
		for item: Array in frontier:
			for a: String in ACTIONS:
				restore(item[0])
				var bo := owner
				var bp := Waypoint.personal_point()
				act(a)
				edges += 1
				var tr: PackedStringArray = (item[1] as PackedStringArray).duplicate()
				tr.append(a)
				for f: String in faults(bo, bp, a):
					if not first.has(f):
						first[f] = tr
				var k := key()
				if not seen.has(k):
					seen[k] = true
					next.append([snapshot(), tr])
		frontier = next
		if frontier.is_empty():
			break
	return {"states": seen.size(), "edges": edges, "first": first}
