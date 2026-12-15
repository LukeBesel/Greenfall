extends "res://tools/fable/f067/attempt_model.gd"
## F070. A player who missed every spoken line, toast and one-time caption, and acts only on what
## stays on screen or in the save: the story card's text, the sign at a base's landmark
## (HubPurpose.step_text), the marked rocket spot (FarYard.rocket_wanted), the rocket list's rows
## (NEXT STOP, "Upgrade the rocket first") and the leave gate's line (Homeward.departure_blocker).
## next_move() reads those surfaces with the game's own functions and returns one action and the
## surface that named it, or says that nothing on screen names an action. play() follows it from any
## state the F067 model can reach until the leave gate opens.

## How firmly a surface names the action.
const NAMED := "named"            # the text names the action and the place
const POINTED := "pointed"        # a marker or a list tag points at it; the text alone does not name the place
const INFERRED := "inferred"      # the player must connect two surfaces
const GUESS := "guess"            # nothing persistent names an action that makes progress

## Tests switch a surface off to measure what rests on it: "list_tag" (the rocket list's NEXT STOP).
var off: Array[String] = []


## A card step that is not about a base (the second tower, research, the Workshop, a rocket tier ...).
func home_step() -> bool:
	var sid := step_id()
	return story.step < story.chain.size() and sid != "shuttle" and not sid.begins_with("hub_fly_") and not sid.begins_with("hub_wake_")


func actions() -> Array[String]:
	var out := super.actions()
	if home_step() and story.step >= idx("hub_fly_2"):
		out.append("card")
	return out


func act(a: String) -> void:
	if a == "card":
		# MIRROR: the step's own count is met by play the model does not follow (its text names the job).
		story.step += 1
		GameState.flags["objective_step"] = story.step
	else:
		super.act(a)


## The base the persistent surfaces send the player to, with the surface and how firm it is.
func destination() -> Dictionary:
	var sid := step_id()
	if sid == "hub_fly_2" and not HubPlan.seen(GARDEN):
		return {"site": GARDEN, "by": "card: " + str(story.chain[story.step]["text"]), "how": NAMED}
	if sid == "shuttle" and not Hub.rocket_built():
		# "Build the rocket · Fit the Windpump's lift coil at the marked launch pad": the pad's marker.
		return {"site": GARDEN, "by": "card: Build the rocket (the pad is named by its marker and the Windpump)", "how": POINTED}
	var gate := Homeward.departure_blocker(0)
	var owed := named_site(gate)
	if story.step >= story.chain.size():
		if owed >= 0:
			return {"site": owed, "by": "leave gate: " + gate, "how": NAMED}
		return {}
	if sid.begins_with("hub_fly_") or sid.begins_with("hub_wake_"):
		var want := story.plan_site(int(sid.get_slice("_", 2)))
		var text := str(story.chain[story.step].get("short", story.chain[story.step]["text"]))
		if at == want:
			return {"site": want, "by": "card: " + text, "how": NAMED}
		# "Fly to the next base" / "Wake base 3 of 6" do not name the town. The rocket list tags it.
		if not rocket_usable():
			# No rocket, so no list. Objectives._walk_site keeps the walk beam to Garden Row for this
			# step once the town was seen; the beam needs a scene and is not run here.
			return {"site": want, "by": "card: %s + the walk beam (not run in this model)" % text, "how": POINTED}
		if off.has("list_tag"):
			return {}
		var next := HubPlan.next_site(PLANET)
		if next == want:
			return {"site": want, "by": "card: %s + rocket list NEXT STOP" % text, "how": POINTED}
		return {"site": next, "by": "card: %s, rocket list tags another town" % text, "how": INFERRED}
	return {}


## {action, by, how} for the persisted-only player in this state.
func next_move() -> Dictionary:
	var open := actions()
	# Standing at a base that is not awake: its landmark sign is the instruction.
	if at != HOME and HubPlan.seen(at) and not HubPlan.woken(at):
		var d := yard.current_step(at)
		var sign := yard.step_text(at, d)
		if str(d.get("do", "")) == "wake" and yard.needs_supply_upgrade(at):
			if open.has("upgrade"):
				return {"action": "upgrade", "by": "sign: " + sign, "how": NAMED}
			# The sign says to upgrade a rocket that does not exist yet: fall through to the card.
		elif sign != "" and open.has("restore"):
			return {"action": "restore", "by": "sign: " + sign, "how": NAMED}
	if FarYard.rocket_wanted(PLANET, at) and open.has("rocket"):
		return {"action": "rocket", "by": "marked spot: Build the rocket here", "how": NAMED}
	if home_step() and open.has("card"):
		return {"action": "card", "by": "card: " + str(story.chain[story.step]["text"]), "how": NAMED}
	var dest := destination()
	if dest.is_empty() or int(dest.site) < 0:
		return {"action": "", "by": "nothing on screen names a base", "how": GUESS}
	var to := int(dest.site)
	if to == at:
		return {"action": "", "by": "%s, and nothing here can be done" % dest.by, "how": GUESS}
	if open.has("fly:%d" % to):
		return {"action": "fly:%d" % to, "by": dest.by, "how": dest.how}
	if rocket_usable() and at == rocket_site() and HubPlan.listed(PLANET, to) and open.has("upgrade"):
		return {"action": "upgrade", "by": "rocket list: Upgrade the rocket first", "how": NAMED}
	if rocket_usable() and at != rocket_site():
		# The card asks for a flight and the rocket stands elsewhere.
		return {"action": "walk:%d" % rocket_site(), "by": dest.by + ", back to the rocket first", "how": INFERRED}
	return {"action": "walk:%d" % to, "by": dest.by, "how": dest.how}


## Follow next_move() until the leave gate opens. Returns {ok, steps, trace: [..], stuck: {} or the move}.
func play(max_steps: int = 80) -> Dictionary:
	var trace: Array = []
	var seen := {}
	tick()
	for n: int in max_steps:
		if finished():
			return {"ok": true, "steps": n, "trace": trace, "stuck": {}}
		var k := key()
		if seen.has(k):
			return {"ok": false, "steps": n, "trace": trace, "stuck": {"action": "", "by": "the same state again", "how": "loop"}}
		seen[k] = true
		var mv := next_move()
		if str(mv.action) == "" or not actions().has(str(mv.action)):
			return {"ok": false, "steps": n, "trace": trace, "stuck": mv}
		trace.append(mv)
		act(str(mv.action))
		tick()
	return {"ok": finished(), "steps": max_steps, "trace": trace, "stuck": {}}
