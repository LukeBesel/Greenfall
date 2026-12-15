extends RefCounted
## [F065] Reads the game's own card (Objectives.current()) and target (Objectives.step_target())
## into what one_action.gd takes. Read only: it calls nothing that changes the game.

## The primary step. The card's own interruption rules stay the card's: a carried bale turns a
## priced step into "sell" (Objectives._sell_card), an order at the Bot Bay into "collect".
static func primary(card: Dictionary, target: Dictionary = {}) -> Dictionary:
	if card.is_empty():
		return {}
	var to := str(target.get("to", ""))
	var action := "do"
	if card.has("_bay_order"):
		action = "collect"
		to = "bay"
	elif card.has("_assembly") or card.has("_research_active"):
		action = "wait"
	elif str(card.get("_bay_action", "")) == "sell":
		action = "sell"
		to = "depot"
	elif str(card.get("_bay_action", "")) in ["save", "unlock"] or card.has("_hire_gap"):
		action = "earn"
		to = "hex" if to == "" else to
	elif str(card.get("type", "")) == "river":
		action = str(card.get("bank", "river"))
	return {"id": str(card.get("id", "")), "action": action, "to": to, "pos": target.get("pos", null), "row": target.get("row", [])}


## The optional hires Objectives._first_crew_card puts on a cleanup step.
static func invitations(card: Dictionary, bay_pos: Variant = null) -> Array:
	var out: Array = []
	if card.has("_scoopie_offer"):
		out.append({"id": "hire_scoopie", "kind": "invite", "action": "hire", "to": "bay", "pos": bay_pos, "row": ["bots", "build_scoopie"], "available": true})
	if card.has("_haul_offer"):
		out.append({"id": "hire_haulbug", "kind": "invite", "action": "hire", "to": "bay", "pos": bay_pos, "row": ["bots", "build_haulbug"], "available": true})
	return out


## Juno's "we could fly to <town>" (GlimGuide: cue return_yard, Objectives.RETURN_INVITE_MS).
static func return_invite(town: String, rocket_pos: Variant = null) -> Dictionary:
	return {"id": "return_yard", "kind": "timed", "action": "fly", "to": "rocket", "pos": rocket_pos, "row": [town],
		"lasts": float(Objectives.RETURN_INVITE_MS) / 1000.0, "available": town != ""}


## A buried part's signal (Objectives.part_signal_available): open while the signal is there.
static func part_signal(available: bool, pos: Variant = null, lasts: float = INF) -> Dictionary:
	return {"id": "part_signal", "kind": "timed", "action": "dig", "to": "place", "pos": pos, "row": [], "lasts": lasts, "available": available}
