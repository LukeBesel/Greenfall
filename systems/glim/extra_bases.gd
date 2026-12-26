extends RefCounted
## A sleeping town can't send a note. Once the story is over, Juno can name
## the crews missing from the usual invitations. GlimGuide keeps the receipt.
const PATH := "res://data/glim_extras.json"
static var _data: Dictionary = {}


static func cue(card: Objectives, k: int, said: Dictionary) -> Dictionary:
	if not card.revealed or card.chain.is_empty() or card.step < card.chain.size():
		return {}
	var planet := PlanetSteps.planet()
	var id := "extra_bases/" + planet
	if said.has(id) or planet != str(Homeward.planet_def(k).get("id", "")):
		return {}
	var book: Dictionary = {}
	match planet:
		"verdance":
			# The objective chain ends at base four. Two more bases, the
			# departure and the credits can all still lie ahead.
			if VerdanceEnding.owes_rest() or not (VerdanceEnding.onward_done() or VerdanceEnding.seen()):
				return {}
			book = FavourIndex._book(GameState.flags.get(FavourIndex.VERDANCE.FLAG))
		"rime":
			if not StoryArc.given(k):
				return {}
			book = FavourIndex._book(GameState.flags.get("rime_fun_favours"))
		"anvil":
			if int(GameState.stats.get("anvil_light_lit", 0)) < 1:
				return {}
			book = FavourIndex._book(FavourIndex._book(GameState.flags.get(AnvilFun.FLAG)).get("favours"))
		_:
			return {}
	var world := card.world
	if not is_instance_valid(world) or world.is_queued_for_deletion() or InputGuard.away:
		return {}
	var director := HomewardDirector.of(world)
	if director and (director._busy or not director._queue.is_empty()):
		return {}
	if HubPlan.restored_main(planet) < HubPlan.main_total(planet) or HubPlan.at_limit(planet):
		return {}
	if _data.is_empty():
		_data = Economy.read_json(PATH)
	var hosts: Dictionary = _data.get("hosts", {}).get(planet, {})
	var names: Array[String] = []
	for hub: Dictionary in HubPlan.entries(planet):
		var site := int(hub["site"])
		var job := str(hosts.get(hub["id"], ""))
		if job.is_empty() or HubPlan.woken(site) or FavourIndex._done(book, job):
			continue
		names.append(HubPlan.hub_name(planet, site))
	if names.is_empty() or Surprises.on(world) != "":
		return {}
	var line: String = _data["lines"][str(names.size())]["text"]
	return {"id": id, "text": TranslationServer.translate(line) % names, "settle_s": 15.0}
