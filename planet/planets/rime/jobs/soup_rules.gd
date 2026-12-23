extends RefCounted
## The Mess Hall's soup without the world (soup.gd): what goes in when, what Lumi has in his arms and what
## lies on the kitchen bench, and when a hint is due. `s` is the job's saved state; whole numbers in it may
## be floats after a load. Nothing here can get stuck: a thing is at its source, in his arms, on the bench
## or in the pot, and from each of them there is a way on.

const ORDER: PackedStringArray = ["carrots", "onions", "water", "potatoes", "herring", "jar"]
const BELL: int = 6  # the last piece of work, after the six things in the pot
## What each source asks for before it gives its thing away: presses, or pushes that add up.
const WORK: Dictionary = {"carrots": 4, "onions": 5, "water": 5, "potatoes": 3, "herring": 1, "jar": 0}
const STIRS: int = 3
const SWEEPS: int = 3
const LOG := "log"

var s: Dictionary
var hint_after: int = 2
var right_jar: String = "dill"


func _init(state: Dictionary, of: Dictionary = {}) -> void:
	s = state
	hint_after = int(of.get("hint_after", 2))
	right_jar = str(of.get("right", "dill"))


func num(key: String) -> int:
	return int(s.get(key, 0))


func pot() -> Array:
	return s.get_or_add("pot", [])


func bench() -> Array:
	return s.get_or_add("bench", [])


func hand() -> String:
	return str(s.get("hand", ""))


## The next thing by the board, "" when all six are in.
func next() -> String:
	return ORDER[pot().size()] if pot().size() < ORDER.size() else ""


func work(id: String) -> int:
	return int((s.get("work", {}) as Dictionary).get(id, 0))


func is_ready(id: String) -> bool:
	return work(id) >= int(WORK[id])


func at_source(id: String) -> bool:
	return hand() != id and id not in bench() and id not in pot()


## One press at a source (or a push of `by`). true when the thing is loose now.
func toil(id: String, by: int = 1) -> bool:
	var done: Dictionary = s.get_or_add("work", {})
	done[id] = mini(work(id) + by, int(WORK[id]))
	return is_ready(id)


func take(id: String, jar: String = "") -> bool:
	if hand() != "" or (id != LOG and (id in pot() or not is_ready(id))):
		return false
	bench().erase(id)
	s["hand"] = id
	if id == "jar" and jar != "":
		s["jar"] = jar
	return true


## Out of his arms onto the bench. A log goes back to the pile.
func park() -> void:
	if hand() != "" and hand() != LOG:
		bench().append(hand())
	s["hand"] = ""


func jar() -> String:
	return str(s.get("jar", ""))


## The jar goes back to its place on the shelf.
func shelve() -> void:
	bench().erase("jar")
	if hand() == "jar":
		s["hand"] = ""
	s["jar"] = ""


func burning() -> bool:
	return bool(s.get("fire", false))


func wants_stir() -> bool:
	return next() == "water" and num("stir") < STIRS


## What E at the pot does now: "" nothing, "log", "cold" (the fire is out), "stir", "stir first", "right", "wrong".
func at_pot() -> String:
	if hand() == LOG:
		return "log"
	if next() == "":
		return ""
	if not burning():
		return "cold"
	if hand() == "":
		return "stir" if wants_stir() else ""
	if hand() != next() or (hand() == "jar" and jar() != right_jar):
		return "wrong"
	return "stir first" if wants_stir() else "right"


func feed_fire() -> void:
	s["hand"] = ""
	s["fire"] = true


## The thing in his arms goes in for good. Cold water takes the heat out of the fire.
func add() -> String:
	var id: String = hand()
	pot().append(id)
	s["hand"] = ""
	s["wrong"] = 0
	s["asked"] = false
	if id == "water":
		s["fire"] = false
	return id


## Fished out again, whole, and laid on the bench.
func refuse() -> String:
	var id: String = hand()
	s["wrong"] = num("wrong") + 1
	park()
	return id


## Whether the marker may show the way: the first round always, later after wrong tries or a second look.
func hint() -> bool:
	return pot().is_empty() or bool(s.get("asked", false)) or num("wrong") >= hint_after


## Both words about the last line are found: the table's and the shelf's.
func knows() -> bool:
	return num("swept") >= SWEEPS and bool(s.get("note", false))


## Where the card leads: "board", "pile", "pot", "bench", "table", "note", "shelf", "bell", or a source's id.
func goal() -> String:
	if not s.get("read", false):
		return "board"
	if hand() == LOG:
		return "pot"
	if next() == "":
		return "bell"
	if not burning():
		return "pile" if hand() == "" else "bench"
	if wants_stir():
		return "pot" if hand() == "" else "bench"
	if hand() != "":
		return "pot" if hand() != "jar" or jar() == right_jar or not hint() else "shelf"
	if not hint():
		return "board" if next() != "jar" or not knows() else "shelf"
	if next() == "jar":
		if num("swept") < SWEEPS:
			return "table"
		if not s.get("note", false):
			return "note"
		return "bench" if "jar" in bench() and jar() == right_jar else "shelf"
	return "bench" if next() in bench() else next()
