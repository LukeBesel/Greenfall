class_name PuzzleHelp
## Settings > Puzzles. A puzzle asks here how forgiving it should be, and offers its own way to be
## finished for the player (docs/PUZZLE_HELP.md) with these on the node that runs it:
##   can_skip_step(def) -> bool    the card's step `def` is this puzzle's, unfinished and ready
##   skip_step(def) -> void        ends it the way playing it does: same rewards, same save
##   skip_text(def) -> String      optional: what is finished, when the step's own title says more
## The node is the one the card asks where to go: a base's jobs (HubPurpose.jobs), the planet's
## trail (PlanetSteps.trail), or the restart checklist.


static func easier() -> bool:
	return Settings.puzzle_help >= Access.Puzzles.EASIER


static func can_skip() -> bool:
	return Settings.puzzle_help == Access.Puzzles.SKIP


## A time window or a distance the player has to hit: `more` times as large when puzzles are easier.
static func wider(x: float, more: float = 1.75) -> float:
	return x * more if easier() else x


## The puzzle the story is at that can be finished for the player now: {"node", "def", "text"}, {} for none.
static func current(world: Node) -> Dictionary:
	if world == null:
		return {}
	var checklist: Tutorial = world.get("tutorial") as Tutorial
	if checklist != null and not checklist.done():
		return _ask(checklist, {})
	var steps: Objectives = world.get("objectives") as Objectives
	if steps == null or not steps.revealed:
		return {}
	var card: Dictionary = steps.current()
	var found: Dictionary = _ask(_runner(world, steps, card), card)
	if found.is_empty() and steps.step < steps.chain.size():  # the card may show an offer for a while
		var def: Dictionary = steps.chain[steps.step]
		if def.has("trail"):
			found = _ask(PlanetSteps.trail(world), def)
	return found


## Whether Juno offers to finish something: only when Settings allows it.
static func offers_skip(world: Node) -> bool:
	return can_skip() and not current(world).is_empty()


## Finishes the puzzle the story is at. False when there is none, or Settings does not allow it.
static func skip_current(world: Node) -> bool:
	if not can_skip():
		return false
	var at: Dictionary = current(world)
	if at.is_empty():
		return false
	(at["node"] as Node).call("skip_step", at["def"])
	return true


static func _runner(world: Node, steps: Objectives, def: Dictionary) -> Node:
	if def.has("trail"):
		return PlanetSteps.trail(world)
	var sites: OrbitSites = OrbitSites.of(world)
	if def.get("key") != "hubs_woken" or sites == null or not is_instance_valid(sites.purpose) \
			or not is_instance_valid(sites.purpose.jobs) or steps._other_base(def, sites):
		return null
	return sites.purpose.jobs


static func _ask(node: Node, def: Dictionary) -> Dictionary:
	if node == null or not node.has_method("can_skip_step") or not bool(node.call("can_skip_step", def)):
		return {}
	var text: String = str(node.call("skip_text", def)) if node.has_method("skip_text") else Objectives.task_title(def)
	return {"node": node, "def": def, "text": text}
