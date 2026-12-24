extends RefCounted
## A newly cleared debris hex gets one chance, shared by Lumi and the crew.
## SliceOrbit's saved first-clean ledger excludes re-clears and replayed events.
## The Locker owns a find immediately, even if the player leaves during its reveal.


static func chance(index: int, first: bool) -> float:
	var rule: Dictionary = Glim.data()["hat_finds"]["first" if first else "later"]
	if index < int(rule["minimum"]):
		return 0.0
	var limit := int(rule["guarantee"])
	if index >= limit:
		return 1.0
	var base := float(rule["chance"])
	var soft := int(rule["soft"])
	# Gradually increase the odds through the tail of a long dry spell.
	var progress := clampf(float(index - soft) / maxf(1.0, limit - soft), 0.0, 1.0)
	return minf(1.0, base * (1.0 + 12.0 * progress * progress))


static func on_clean(hid: int, center: Vector3, quiet: bool = false) -> String:
	if hid < 0 or not Glim.can_style():
		return ""
	var st := Glim.st()
	var families := Glim.hat_families()
	var casual: Array = Glim.data()["hat_finds"]["first_families"]
	var first := true
	var missing: Array[String] = []
	for family: String in families:
		if not Glim.hat_owned(families[family][0]):
			missing.append(family)
		elif family in casual:
			first = false
	if missing.is_empty():
		return ""
	var progress: Dictionary = st["hat_progress"] if st.get("hat_progress") is Dictionary else {}
	var count := int(progress.get("count", 0)) + 1
	progress["count"] = count
	st["hat_progress"] = progress
	var odds := chance(count - int(progress.get("last", 0)), first)
	if odds <= 0.0:
		return ""
	# A separate deterministic stream keeps other awards untouched and keeps
	# the same result when restoring a save just before this particular clean.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hat/%d/%s/%d/%d" % [SaveManager.profile_slot, PlanetCfg.current, CradleMode.world_seed(), hid])
	if odds < 1.0 and rng.randf() >= odds:
		return ""
	# Pick the shape first. A four-color cap is one collectible, just like
	# an original single-color hat.
	var choices: Array = casual if first else missing
	var colors: Array = families[choices[rng.randi_range(0, choices.size() - 1)]]
	var id: String = colors[rng.randi_range(0, colors.size() - 1)]
	progress["last"] = count
	st["owned"].append(Glim.key_of("hats", id))
	var title := TranslationServer.translate(str(Glim.look("hats", id)["name"]))
	# TRANSLATORS: %s is the name of a hat discovered in the debris.
	EventBus.toast.emit(TranslationServer.translate("Found %s for Juno. Try it on at the Locker.") % title, "story")
	Audio.play("find", 1.0, -6.0)
	if not quiet:
		Glim.hat_events.found_nearby.emit(id, center)
	return id
