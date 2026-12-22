extends RefCounted
## [F172] Every order of the Night Ferry finds, a USB clue, the player's own map pin and the clued
## CD being collected, with Continue at every point, on fresh and older flag sets. The rewards are
## the game's own calls: FieldRelics.reward (Codex "relics:*", 30 Parts for the fare box),
## UsbClues.remember / update_pin (flags verdance_usb, verdance_usb_pin, the personal map pin) and
## Tunes.grant. The lasting effects are read where the game reads them: PartDetector.range_m (+5 m
## with the fog radio) and Codex "relics:lenses" (SphereCommand adds 40 m of signal with it).
## Continue is the saved flags through JSON text and back.
##
## Call open() first and close() after: they swap GameState's flags, currencies and stats.

const Ferry := preload("res://systems/field_relics.gd")
const Usb := preload("res://systems/usb_clues.gd")
const EVENTS: Array[String] = ["lenses", "fare", "echo", "usb", "pin", "cd"]
const CLUE_AT := Vector3(120.0, 1830.0, 40.0)
const OWN_PIN := Vector3(-300.0, 1800.0, 90.0)

var faults: Array[String] = []
var sequences := 0
var steps := 0
var song := ""
var detector: PartDetector
var base_range := 0.0
var _kept: Array = []


func open() -> void:
	_kept = [GameState.flags, GameState.currencies, GameState.stats]
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {}
	detector = PartDetector.new()
	base_range = detector.range_m()
	var cds := Treasures.cds("verdance")
	song = str(cds[0].cd) if not cds.is_empty() else ""


func close() -> void:
	detector.free()
	GameState.flags = _kept[0]
	GameState.currencies = _kept[1]
	GameState.stats = _kept[2]


## Older and odd saves the rewards must cope with. Each returns a flags dictionary.
static func starts() -> Dictionary:
	return {
		"new game": {},
		"save from before the Codex": {"bench_tier": 2},
		"Codex with other entries": {"codex": ["eggs:duck"]},
		"Codex flag of the wrong kind": {"codex": "relics:fare"},
		"USB flag of the wrong kind": {"verdance_usb": "yes", "verdance_usb_pin": [1, 2, 3]},
		"a USB pin left without its map pin": {"verdance_usb_pin": {"id": "gone", "at": [1.0, 2.0, 3.0]}},
		"a map pin with two numbers": {"map_pin_0": [4.0, 5.0]},
	}


func continue_game() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


## Does one event the way the game does it. Returns what the call reported (true = newly granted).
func act(event: String) -> bool:
	match event:
		"lenses", "fare", "echo":
			return Ferry.reward(event)
		"usb":
			return Usb.remember(song, CLUE_AT)
		"pin":
			Waypoint.set_personal(OWN_PIN)
			return true
		"cd":
			var got := Tunes.grant(song, true)
			# UsbClues._process does this on its next poll.
			var pin: Variant = GameState.flags.get(Usb.PIN)
			if pin is Dictionary:
				Usb.update_pin(str(pin.get("id", "")), CLUE_AT, Tunes.is_found(str(pin.get("id", ""))))
			return got
	return false


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## What must be true after `done` (events so far, in order), judged from the events alone.
func check(done: Array, where: String) -> void:
	steps += 1
	var want_parts := 30.0 if "fare" in done else 0.0
	if not is_equal_approx(_parts(), want_parts):
		faults.append("%s: %.0f Parts, expected %.0f" % [where, _parts(), want_parts])
	for id: String in ["lenses", "fare", "echo"]:
		if Codex.is_unlocked("relics:" + id) != (id in done):
			faults.append("%s: Codex relics:%s is %s" % [where, id, Codex.is_unlocked("relics:" + id)])
	var want_range := base_range + (5.0 if "echo" in done else 0.0)
	if not is_equal_approx(detector.range_m(), want_range):
		faults.append("%s: scanner range %.1f, expected %.1f" % [where, detector.range_m(), want_range])
	# A clue read after the CD was collected is no clue.
	var clue := "usb" in done and done.find("usb") < (done.find("cd") if "cd" in done else 99)
	if Usb.found(song) != clue:
		faults.append("%s: USB clue remembered is %s, expected %s" % [where, Usb.found(song), clue])
	if Tunes.is_found(song) != ("cd" in done):
		faults.append("%s: the CD is %s" % [where, "owned" if Tunes.is_found(song) else "not owned"])
	# The map pin: the player's own pin wins whenever it was set; a clue's pin stands only while
	# the CD is out there and the player set none; collecting the CD takes a clue's pin away.
	var want_pin := Vector3.ZERO
	var owner := ""
	for e: String in done:
		if e == "pin":
			want_pin = OWN_PIN
			owner = "player"
		elif e == "usb" and want_pin == Vector3.ZERO and not ("cd" in done and done.find("cd") < done.find("usb")):
			want_pin = CLUE_AT
			owner = "clue"
		elif e == "cd" and owner == "clue":
			want_pin = Vector3.ZERO
			owner = ""
	if not Waypoint.personal_point().is_equal_approx(want_pin):
		faults.append("%s: map pin %s, expected %s" % [where, Waypoint.personal_point(), want_pin])


## One order of events with Continue after `reload_after` events (-1: never), then every reward
## asked for a second time, then Continue again and a third time.
func run(start_name: String, start: Dictionary, order: Array, reload_after: int) -> void:
	sequences += 1
	GameState.flags = start.duplicate(true)
	GameState.currencies = {}
	var done: Array = []
	var where := "%s | %s | Continue after %d" % [start_name, ",".join(PackedStringArray(order)), reload_after]
	if reload_after == 0:
		continue_game()
	for i: int in order.size():
		var first := act(str(order[i]))
		var expect_first := true
		if str(order[i]) == "usb" and "cd" in done:
			expect_first = false
		if first != expect_first:
			faults.append("%s: %s reported %s the first time" % [where, order[i], first])
		done.append(order[i])
		check(done, where + " | after " + str(order[i]))
		if reload_after == i + 1:
			continue_game()
			check(done, where + " | after Continue")
	for pass_no: int in 2:
		for e: String in ["lenses", "fare", "echo", "usb", "cd"]:
			if e in done and act(e):
				faults.append("%s: %s was granted again (pass %d)" % [where, e, pass_no + 2])
		check(done, where + " | asked again %d" % (pass_no + 2))
		continue_game()


static func permutations(items: Array) -> Array:
	if items.size() <= 1:
		return [items.duplicate()]
	var out: Array = []
	for i: int in items.size():
		var rest := items.duplicate()
		rest.remove_at(i)
		for p: Array in permutations(rest):
			out.append([items[i]] + p)
	return out


func run_all() -> void:
	var orders := permutations(EVENTS)
	var all := starts()
	for name: String in all:
		for order: Array in orders:
			for cut: int in range(-1, order.size() + 1):
				run(name, all[name], order, cut)
