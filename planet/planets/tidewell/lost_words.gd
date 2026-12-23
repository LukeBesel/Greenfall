extends RefCounted
## What the lost ferry says (lost_run.gd): the harbour master's page, the three lookouts' notes, what
## clings to the sounding lead, and the purser's list. Pim's letter has the family leave on the last
## ferry while Ruth stays at the light; the list tells how that night ended.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func log_page() -> Dictionary:
	return {"title": _t("The ferry's log, last page"),
		"body": _t("Saturday.\n\nThe Marigold cast off last night with everyone aboard, out to the big ship. At seven the fog came down. The big ship blew its horn until morning. The Marigold never came alongside.\n\nThree lookouts saw her lamp, once each. They wrote down what it stood behind. I have to leave at noon, so I can't go and ask them.\n\nWhoever reads this: take my spyglass and a boat. Three bearings, and where they cross, look for her.\n\nFenna, harbour master")}


## The lookouts, in the order of the round.
static func post_name(i: int) -> String:
	return [_t("Red Cape"), _t("Long Neck"), _t("Gull Head")][i]


static func note(i: int) -> String:
	return [
		_t("Fog like porridge. Saw her lamp once, right behind the red and white pole with the ball on top. Not the plain red one. Jonna"),
		_t("One light, low on the water, exactly halfway between the two white posts. Then the fog shut the door. Old Marten"),
		_t("Two fingers to the left of the leaning mast. We both measured. We have the same fingers. Ada and Wim"),
	][i]


## What the tallow in the foot of the lead brings up, by the metres to the wreck.
static func tallow(off_m: float) -> String:
	if off_m > 120.0:
		return _t("Grey sand, and nothing else.")
	if off_m > 80.0:
		return _t("Sand with a little coal dust in it.")
	if off_m > 40.0:
		return _t("A flake of dark green paint.")
	return _t("A curl of varnished wood. She's right here somewhere.")


static func list() -> Dictionary:
	return {"title": _t("The purser's list"),
		"body": _t("The Marigold, last crossing. 412 people, three dogs, one gull (no ticket).\n\nTouched the bank at half past eight. Nobody ran. Ruth sat at the light and called on channel 9 all night, and every boat on this sea came out to us, with lamps, in that fog.\n\nPim: Coral Reach boat, front seat.\nPim's grandad: same boat, under protest.\nThe gull: went by itself.\nRuth: staying at the light. Olga will fetch her.\n\nAll off. Counted twice. They took us straight to the big ship. Let the old girl have her rest.")}
