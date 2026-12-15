extends RefCounted
## F061: every quest state the player can reach from a start, and what is wrong with any of them.
##
##  - dead end: a state from which "Build the rocket" can never be finished, by any moves;
##  - misdirected card: the card names a job whose own moves (plus walking) can never change the
##    card, although other moves could (the player who follows the card is stuck);
##  - step back: Continue lands on an earlier step than the save was on;
##  - backward trip: following the card takes Lumi over the river more than once.
## Each finding carries the shortest list of moves that reaches it from the start.

const Rig := preload("res://systems/fable/f061/story_rig.gd")

const TRAVEL: Array[String] = ["cross", "walk_round", "go_home", "to_garden"]
## Card id -> the moves that are that card's own job: [move, place ("" = wherever it is allowed)].
const SERVE: Dictionary = {
	"dump3": [["dump", ""]], "compartment": [["buy_chest", ""]], "baler": [["buy_baler", ""]], "power": [["sell", ""]],
	"tower": [["tower", ""]], "glim": [["juno", ""]], "hex": [["clean", ""]], "hex3": [["clean", ""]], "hex10": [["clean", ""]],
	"bench2": [["bay", ""]], "robot": [["hire", ""], ["hire_haul", ""]], "robot2": [["hire", ""], ["hire_haul", ""]],
	"haul": [["hire_haul", ""], ["wait", ""]], "base2": [["base2", ""]], "hub_fly_2": [["to_garden", ""]],
	"wend_approach": [["clean", "home"]], "wend_repair": [["repair", ""]], "wend_east": [["clean", "east"]],
	"wend_west": [["clean", "home"]], "hub_wake_2": [["to_garden", ""], ["garden_job", ""], ["wake", ""]],
	"shuttle": [["to_garden", ""], ["rocket", ""]],
}

var rig: Rig
var nodes: Dictionary = {}   # key -> {snap, card, step, at, done, parent, via, out: {move: key}}
var order: Array[String] = []
var start: String = ""
var max_nodes: int = 60000
var truncated: bool = false


func _init(p_rig: Rig) -> void:
	rig = p_rig


func _note(parent: String, via: String) -> String:
	var k := rig.key()
	if not nodes.has(k):
		nodes[k] = {"snap": rig.snapshot(), "card": rig.card_id(), "step": rig.o.step, "at": rig.at,
			"done": rig.finished(), "parent": parent, "via": via, "out": {}}
		order.append(k)
	return k


## Explores from the rig's present state. Moves that are the card's own job (and walking) are
## free; every other move costs one of `budget` out-of-order moves, so the search covers the
## card's route plus every way of doing up to `budget` things early or elsewhere along it.
## `with_continue` adds a save and Continue at every state.
func explore(with_continue: bool = true, budget: int = 2) -> void:
	nodes.clear()
	order.clear()
	truncated = false
	start = _note("", "")
	nodes[start]["dev"] = 0
	var level: Array[String] = [start]
	for dev: int in budget + 1:
		var next_level: Array[String] = []
		var head := 0
		while head < level.size():
			if order.size() > max_nodes:
				truncated = true
				return
			var k := level[head]
			head += 1
			var n: Dictionary = nodes[k]
			if n.done or int(n.dev) != dev or n.has("expanded"):
				continue
			n["expanded"] = true
			for m: String in Rig.MOVES:
				var own := _serves(str(n.card), m, str(n.at))
				if not own and dev >= budget:
					continue
				rig.restore(n.snap)
				if not rig.can(m):
					continue
				rig.do(m)
				var t := _note(k, m)
				n.out[m] = t
				var cost := dev if own else dev + 1
				if not nodes[t].has("dev") or int(nodes[t].dev) > cost:
					nodes[t]["dev"] = cost
					nodes[t].erase("expanded")
					if cost == dev:
						level.append(t)
					else:
						next_level.append(t)
			if with_continue:
				rig.restore(n.snap, true)
				var t2 := _note(k, "continue")
				n.out["continue"] = t2
				if not nodes[t2].has("dev") or int(nodes[t2].dev) > dev:
					nodes[t2]["dev"] = dev
					nodes[t2].erase("expanded")
					level.append(t2)
		level = next_level


func trace(k: String) -> Array[String]:
	var out: Array[String] = []
	while k != "" and nodes[k].via != "":
		out.push_front("%s -> %s" % [nodes[k].via, _label(k)])
		k = nodes[k].parent
	return out


func _label(k: String) -> String:
	var n: Dictionary = nodes[k]
	return "[%s at %s]" % [n.card if n.card != "" else "no card", n.at]


## States from which the finish cannot be reached at all.
func dead_ends() -> Array[String]:
	var back: Dictionary = {}
	for k: String in order:
		for m: String in nodes[k].out:
			var t: String = nodes[k].out[m]
			if not back.has(t):
				back[t] = []
			back[t].append(k)
	var ok: Dictionary = {}
	var queue: Array[String] = []
	for k: String in order:
		if nodes[k].done:
			ok[k] = true
			queue.append(k)
	while not queue.is_empty():
		var k: String = queue.pop_back()
		for p: String in back.get(k, []):
			if not ok.has(p):
				ok[p] = true
				queue.append(p)
	var out: Array[String] = []
	for k: String in order:
		if not ok.has(k):
			out.append(k)
	return out


func _serves(card: String, m: String, at: String) -> bool:
	if m in TRAVEL and m != "to_garden":
		return true
	for pair: Array in SERVE.get(card, []):
		if pair[0] == m and (pair[1] == "" or pair[1] == at):
			return true
	return false


## The moves a player who does only what the card says makes from k until the card changes.
## [] with `stuck` true when the card can never change that way.
func follow(k: String) -> Dictionary:
	var n0: Dictionary = nodes[k]
	var seen: Dictionary = {k: ""}
	var via: Dictionary = {}
	var queue: Array[String] = [k]
	var head := 0
	while head < queue.size():
		var c: String = queue[head]
		head += 1
		var n: Dictionary = nodes[c]
		if c != k and (n.done or n.card != n0.card or n.step != n0.step):
			var path: Array = []
			var x := c
			while x != k:
				path.push_front([via[x], x])
				x = seen[x]
			return {"stuck": false, "path": path, "to": c}
		for m: String in n.out:
			if m == "continue" or not _serves(str(n0.card), m, str(n.at)):
				continue
			var t: String = n.out[m]
			if not seen.has(t):
				seen[t] = c
				via[t] = m
				queue.append(t)
	return {"stuck": true, "path": [], "to": k}


## States whose card cannot be moved by its own job.
func misdirected(skip: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	for k: String in order:
		if nodes[k].done or skip.has(k):
			continue
		if bool(follow(k).stuck):
			out.append(k)
	return out


## Continue edges that land on an earlier step.
func steps_back() -> Array[String]:
	var out: Array[String] = []
	for k: String in order:
		var t: String = nodes[k].out.get("continue", k)
		if int(nodes[t].step) < int(nodes[k].step):
			out.append(k)
	return out


## The whole game played by the card from the start: the cards in order, the side of the river each
## job was done on, and how many times the route crossed it.
func card_route() -> Dictionary:
	var cards: Array[String] = []
	var sides: Array[String] = []
	var moves: Array[String] = []
	var k := start
	var guard := 0
	while not bool(nodes[k].done) and guard < 400:
		guard += 1
		var f := follow(k)
		if bool(f.stuck):
			return {"cards": cards, "sides": sides, "moves": moves, "crossings": maxi(0, sides.size() - 1), "stuck_at": k}
		cards.append("%s" % nodes[k].card)
		for hop: Array in f.path:
			moves.append(str(hop[0]))
			if str(hop[0]) in TRAVEL:
				continue
			var side := "west" if str(nodes[hop[1]].at) == "home" else "east"
			if sides.is_empty() or sides.back() != side:
				sides.append(side)
		k = f.to
	return {"cards": cards, "sides": sides, "moves": moves, "crossings": maxi(0, sides.size() - 1), "stuck_at": ""}
