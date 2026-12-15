class_name FilmRewatch
extends RefCounted
## GF-040: the story films that can be watched again from the Codex once they have played (the
## opening has its own button). Each rewatch plays only the film: no flag, credits, toast or beat
## is written, so the save is as it was.
##   memory   the Bloom Core 25% memory (story/core_charge.gd)
##   ending   the Cradle comes home (story/verdance_ending.gd)
##   finale   the ark finale of the open campaign (story/bloom_finale.gd)
## The failed first launch is part of a real rocket flight (planet/sites/hub_hop.gd) and is not
## offered: watching it again would need a stand-in flight.


static func available() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if CoreCharge.memory_seen():
		out.append({"id": "memory", "label": TranslationServer.translate("The garden deck (a memory)")})
	if VerdanceEnding.seen():
		out.append({"id": "ending", "label": TranslationServer.translate("The Cradle comes home")})
	if BloomFinale.seen():
		out.append({"id": "finale", "label": TranslationServer.translate("The Cradle over Verdance")})
	return out


## Starts film `id` in world `w`. False when it can't play now (another film or a screen is up).
static func play(id: String, w: Node) -> bool:
	if w == null:
		return false
	match id:
		"memory":
			var cc: Variant = w.get("core_charge")
			if cc is CoreCharge and (cc as CoreCharge).can_replay_memory():
				(cc as CoreCharge).replay_memory()
				return true
		"ending":
			return VerdanceEnding.rewatch(w) != null
		"finale":
			return BloomFinale.rewatch(w) != null
	return false
