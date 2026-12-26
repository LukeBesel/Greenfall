extends RefCounted
## Suggest a place to visit after the story. After a full restoration,
## offer the replay or credits line first.
## GlimGuide owns the actual delivery, quiet checks and spoken cue history.
const ExtraBases := preload("res://systems/glim/extra_bases.gd")


static func offer(card: Objectives, cue: Dictionary, said: Dictionary) -> Dictionary:
	# A fresh guide cue, a chapter or a local job always goes first.
	if card.step < card.chain.size() or card._chapter_due >= 0 or card._visiting_yard >= 0:
		return cue
	var prior := str(cue.get("id", ""))
	if not cue.is_empty() and not said.has(prior) and not said.has(str(cue.get("topic", prior))):
		return cue
	var k := Homeward.current_planet()
	if k < 0:
		return cue
	var ending := k == 0 and (Homeward.done() or (VerdanceEnding.seen() and Homeward.ends_here()))
	var key := "credits" if ending else str(Homeward.planet_def(k).get("id", ""))
	var id := "wind_down/" + key
	var replay := ending or Homeward.restored(k)
	var extra: Dictionary = {}
	if not replay or said.has(id):
		extra = ExtraBases.cue(card, k, said)
		if extra.is_empty():
			return cue
	var world := card.world
	if not is_instance_valid(world) or Homeward.beat_done(Homecoming.CREDITS_DUE) or CreditsRoll.playing > 0:
		return cue
	if not ending and replay:
		# This is the pause menu's own test. Landing, the film and WREN's
		# title can still be ahead when a crew finishes the last hex off planet.
		if not LookBack.can_watch_again(world) or Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE):
			return cue
		if k == 0 and Homeward.beat_done(HomewardDirector.RENEWAL_VOICE_DUE):
			return cue
	if StoryScene.taken(world) or Races.on_screen(world) or Subtitles.chat_up:
		return cue
	var chat := world.get_node_or_null("Banter") as Banter
	if chat and (not chat.playing.is_empty() or not chat.scene_free()):
		return cue
	if not extra.is_empty():
		return extra
	var text := _line(key)
	if text.is_empty():
		return cue
	return {"id": id, "text": text, "settle_s": 15.0}


static func _line(key: String) -> String:
	match key:
		"verdance":
			return TranslationServer.translate("You can replay the lights along the river from the pause menu.")
		"ochre":
			return TranslationServer.translate("Let's go back to Spring Terraces for sunset, Lumi.")
		"tidewell":
			return TranslationServer.translate("Fancy a walk along North Quay, Lumi?")
		"rime":
			# Rime's lake film plays once. The before and after is repeatable.
			return TranslationServer.translate("The pause menu shows Rime the day we landed. Want a look?")
		"anvil":
			return TranslationServer.translate("Want to see the last pour again? It's in the pause menu.")
		"credits":
			return TranslationServer.translate("Let's look through our finds, Lumi. Try Codex in the pause menu.")
	return ""
