class_name StoryArc
extends RefCounted
## The Homeward rocket needs fuel and drive power. Every planet in data/homeward.json's order has a story block in
## data/story_arc.json or data/planets/<id>/story.json: what it gives toward home, its one-line reason to go, its open question,
## and WREN's lines on arrival and on leaving. Read generically: no planet-specific code.
##
## A planet's gift is earned once, at its exit beat (the moment its way onward opens: the
## planet's leave gate in homeward.json, else its restoration reaching chart_at), stored as the
## Homeward beat "<id>_exit" (Verdance's is the older "verdance_exit", so old saves keep it).
## Pure helpers for tests: meter_of, format_meter, gives_of.

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = PlanetFiles.story()
	return _cfg


static func home() -> Dictionary:
	return cfg().get("home", {})


## The story block of planet k (by its homeward.json id), {} if none.
static func block(k: int) -> Dictionary:
	var id: String = str(Homeward.planet_def(k).get("id", ""))
	var v: Variant = (cfg().get("planets", {}) as Dictionary).get(id, {})
	return v if v is Dictionary else {}


## What home needs: x = fuel, y = power.
static func need() -> Vector2i:
	return Vector2i(int(home().get("fuel", 0)), int(home().get("power", 0)))


## What planet k gives toward home: x = fuel, y = power.
static func gives(k: int) -> Vector2i:
	return gives_of(block(k))


static func gives_of(b: Dictionary) -> Vector2i:
	var g: Variant = b.get("gives", {})
	if not (g is Dictionary):
		return Vector2i.ZERO
	return Vector2i(int((g as Dictionary).get("fuel", 0)), int((g as Dictionary).get("power", 0)))


static func exit_beat(k: int) -> String:
	return "%s_exit" % str(Homeward.planet_def(k).get("id", ""))


## True once planet k's exit beat has played (its fuel and power are in the meters), or the
## planet is fully restored (older saves from before the meters: 100% is past its way onward).
static func given(k: int) -> bool:
	return Homeward.beat_done(exit_beat(k)) or (Homeward.restored(k) and (k != 0 or Homeward.repair_blocker() == ""))


## Fuel and power gathered from the planets whose exit beat is done (pure on `done_ids`).
static func meter_of(done_ids: Array) -> Vector2i:
	var out := Vector2i.ZERO
	var ps: Dictionary = cfg().get("planets", {})
	for id: Variant in done_ids:
		var b: Variant = ps.get(str(id), {})
		if b is Dictionary:
			out += gives_of(b)
	return out


## Campaign planets only (data/homeward.json; dev planets from PlanetCfg never are there).
static func given_ids() -> Array:
	var ids: Array = []
	for k: int in Homeward.planets().size():
		if given(k):
			ids.append(str(Homeward.planet_def(k).get("id", "")))
	return ids


## The home meters now: x = fuel, y = power.
static func meter() -> Vector2i:
	return meter_of(given_ids())


static func full() -> bool:
	var m: Vector2i = meter()
	var n: Vector2i = need()
	return m.x >= n.x and m.y >= n.y


static func _vars(m: Vector2i) -> Dictionary:
	var n: Vector2i = need()
	return {"fuel": m.x, "power": m.y, "fuel_need": n.x, "power_need": n.y}


## "Home: fuel 2/10, power 2/10" (translated).
static func format_meter(m: Vector2i) -> String:
	return TranslationServer.translate(str(home().get("meter", ""))).format(_vars(m))


static func meter_text() -> String:
	return format_meter(meter())


## WREN's home line: "To go home we need 10 fuel and 10 power. We have 2 fuel and 2 power."
static func home_line(m: Vector2i) -> String:
	if m.x >= need().x and m.y >= need().y:
		return TranslationServer.translate(str(home().get("full", "")))
	return TranslationServer.translate(str(home().get("home_line", ""))).format(_vars(m))


## "Gives fuel 1 and power 3" (or "Gave ..." once earned) for the map card.
static func gives_text(k: int) -> String:
	var g: Vector2i = gives(k)
	var key: String = "gave_text" if given(k) else "gives_text"
	return TranslationServer.translate(str(home().get(key, ""))).format({"fuel": g.x, "power": g.y})


## The gift is earned at the travel gate, well before the cleanup is complete.
## Use the same persisted record as the drive lock, including on old saves.
static func route_hint() -> String:
	if Homeward.done():
		return TranslationServer.translate("Welcome home.")
	if Homeward.drive() >= 7:
		if Homeward.seed_planted():
			return TranslationServer.translate("Launch from Landing Yard on Verdance.")
		return TranslationServer.translate("Plant the last seed at Landing Yard on Verdance.")
	if not full():
		return TranslationServer.translate(str(home().get("why", "")))
	var next_world := next_unfinished()
	if next_world >= 0:
		var share := Homeward.stored_pct(next_world)
		# Away crews (and, on Verdance, the last tool) can raise another world's share
		# while Lumi is elsewhere. Match the map's survey until landing records it.
		if Homeward.current_planet() >= 0 and next_world != Homeward.current_planet():
			share = Homeward.clean_share(next_world)
			if share >= 1.0:
				# [O001 F1] Finished by its crews: landing records it, so say where to fly.
				if next_world == 0:
					return TranslationServer.translate("Return to Landing Yard on Verdance")
				return TranslationServer.translate("Fly to %s") % Homeward.planet_name(next_world)
		return TranslationServer.translate("Restore every planet. %s is %d%% clean.") % [Homeward.planet_name(next_world), floori(share * 100.0 + 1e-8)]
	return TranslationServer.translate("Build the Homeward rocket at Landing Yard on Verdance.")


## The compact card and the expanded explanation must agree on where to fly.
## Every tool comes from a later world, so a world that every tool already lifts (cap 100%) can
## be finished in one visit. Prefer those, lowest credit first, and keep Verdance for last: the
## Homeward rocket is built there. Otherwise the lowest credit, as before.
static func next_unfinished() -> int:
	var next_world: int = -1
	var ready: int = -1
	for k: int in Homeward.planets().size():
		if Homeward.restored(k):
			continue
		if next_world < 0 or Homeward.stored_pct(k) < Homeward.stored_pct(next_world):
			next_world = k
		if k > 0 and Homeward.cap_for(k) >= 1.0 and (ready < 0 or Homeward.stored_pct(k) < Homeward.stored_pct(ready)):
			ready = k
	return ready if ready >= 0 else next_world


## A visited world whose gate already reads open but whose gift never reached the meters: its
## crews crossed the gate while Lumi was away. Landing there plays its exit beat. -1 if none.
static func owed_gift(here: int) -> int:
	for k: int in Homeward.planets().size():
		if k != here and Homeward.world_of(k) >= 0 and not given(k) and leave_open(k):
			return k
	# [O237] A legacy save can owe a gift whose gate a later, higher threshold has not reached
	# yet (no exit beat, so no kept chart). That world still has work: send Lumi there.
	for k: int in Homeward.planets().size():
		if k != here and Homeward.world_of(k) >= 0 and not given(k) and Homeward.leave_pct(k) > 0.0 \
				and Homeward.cap_for(k) > Homeward.stored_pct(k) + Homeward.SHARE_EPS:
			return k
	return -1


static func reason(k: int) -> String:
	return TranslationServer.translate(str(block(k).get("reason", "")))


## The chart alone isn't a return trip. Keep the first departure's reason
## until Lumi has landed on Ochre and can actually fly back.
static func can_revisit_verdance() -> bool:
	return not OnePlanet.on() and Homeward.drive() >= 5 and Homeward.drive() < 7 \
			and Homeward.world_of(1) >= 0 and not Homeward.restored(0) and not Homeward.done()


## Shared by both maps so a limit always points to the same trip and target.
static func tool_goal(id: String) -> String:
	var tool := Homeward.tech_def(id)
	if tool.is_empty():
		return ""
	var source := Homeward.planet_index(str(tool.planet))
	return TranslationServer.translate("Earn %s at %d%% on %s.") % [
		Homeward.tech_name(id), roundi(float(tool.at) * 100.0), Homeward.planet_name(source)]


## The Heat Core caps Verdance at 90%, but Rime charts the way to
## Anvil. Point to the next trip in flight order while that route is
## locked. An older profile can already have visited the tool's source.
static func verdance_trip(share: float = -1.0) -> Dictionary:
	var cap := Homeward.cap_for(0)
	if cap >= 1.0 or Homeward.restored(0):
		return {}
	# A recorded limit needs no extra snapshot of a parked crew.
	if Homeward.stored_pct(0) < cap - Homeward.SHARE_EPS:
		if share < 0.0:
			share = Homeward.clean_share(0)
		if share < cap - Homeward.SHARE_EPS:
			return {}
	var tool := Homeward.blocking_tech(0)
	var source := Homeward.planet_index(str(Homeward.tech_def(tool).get("planet", "")))
	if source <= 0:
		return {}
	if Homeward.world_of(source) < 0:
		for pair: Array in Homeward.planet_def(0).get("needs_tech", []):
			var id := str(pair[0])
			if Homeward.has_tech(id) or Homeward.tech_closed(id):
				continue
			var k := Homeward.planet_index(str(Homeward.tech_def(id).get("planet", "")))
			if k > 0 and k < source:
				source = k
				tool = id
	var needs_drive := Homeward.drive() == 5 and int(Homeward.planet_def(source).get("nav", 0)) == 6 \
		and Homeward.world_of(source) < 0
	if needs_drive:
		# An older save can have the Tide Pump without the survey that
		# unlocks Mk VI. Point back to that survey before quoting the drive.
		var drive := Homeward.drive_def(6)
		var survey: Array = drive.get("requires_planet_pct", [])
		var why := Homeward.progress_blocker(drive)
		if survey.size() >= 2 and not why.is_empty():
			return {"source": int(survey[0]), "tool": "", "title": why, "needs_drive": false}
	var title: String = TranslationServer.translate("Build the Mk VI drive") if needs_drive else tool_goal(tool)
	return {"source": source, "tool": tool, "title": title, "needs_drive": needs_drive}


## The objective has a separate rocket path. Give the maps its destination too.
static func verdance_trip_hint(share: float = -1.0) -> String:
	var trip := verdance_trip(share)
	if trip.is_empty():
		return ""
	return "%s  ·  %s" % [trip.title, Homeward.planet_name(trip.source)] if trip.needs_drive else trip.title


## Keep the reason for the trip on the destination's maps and memo.
## A parked crew can reach a limit. Only a real unlock retires the hint.
static func local_tool_goal(k: int) -> String:
	if k <= 0 or k >= Homeward.planets().size() or OnePlanet.on():
		return ""
	if not Homeward.planet_open(k) or Homeward.restored(k):
		return ""
	var source := str(Homeward.planet_def(k).id)
	for i: int in k:
		if Homeward.world_of(i) < 0 or Homeward.restored(i):
			continue
		if i == 0:
			var trip := verdance_trip()
			if trip.get("source", -1) == k:
				return trip.title
			continue
		var tool := Homeward.blocking_tech(i)
		if tool.is_empty() or Homeward.tech_def(tool).get("planet", "") != source:
			continue
		# Once the limit is on record, the memo and local map do not
		# need to load another world's crew snapshot.
		var limit := Homeward.cap_for(i) - Homeward.SHARE_EPS
		if Homeward.stored_pct(i) >= limit or Homeward.clean_share(i) >= limit:
			return tool_goal(tool)
	return ""


## A later tool can already be in the hold when an earlier limit lifts.
## Read the real ceiling, including a jump straight from 90% to 100%.
static func verdance_return_hint() -> String:
	if not can_revisit_verdance():
		return ""
	var cap := Homeward.cap_for(0)
	if cap >= 1.0:
		return TranslationServer.translate("All tools ready. Finish restoring Verdance.")
	var share := Homeward.clean_share(0)
	if share >= cap - Homeward.SHARE_EPS:
		return verdance_trip_hint(share)
	var opened := ""
	var previous := 0.0
	for pair: Array in Homeward.planet_def(0).get("needs_tech", []):
		var limit := float(pair[1])
		if limit < cap and limit > previous and Homeward.has_tech(str(pair[0])):
			opened = str(pair[0])
			previous = limit
	if opened != "":
		return TranslationServer.translate("%s lets you restore up to %d%% here.") % [Homeward.tech_name(opened), roundi(cap * 100.0)]
	return TranslationServer.translate("Your crews can restore up to %d%% here.") % roundi(cap * 100.0)


## The reason to fly on from planet k, said once at its exit beat: the next planet's reason
## ("Ochre is next. Its sun and wind can fill up our power."), or the Cradle's after the last.
static func next_line(k: int) -> String:
	if k + 1 < Homeward.planets().size():
		var r: String = reason(k + 1)
		if r == "":
			return ""
		return TranslationServer.translate(str(home().get("next", ""))).format({"planet": Homeward.planet_name(k + 1), "reason": r})
	return TranslationServer.translate(str((cfg().get("cradle", {}) as Dictionary).get("reason", "")))


static func _lines(k: int, key: String) -> Array[String]:
	var out: Array[String] = []
	for l: Variant in block(k).get(key, []):
		if str(l) != "":
			out.append(TranslationServer.translate(str(l)))
	return out


static func arrive_lines(k: int) -> Array[String]:
	var lines := _lines(k, "arrive")
	if lines.is_empty():
		return lines
	# Part of the existing once-per-planet welcome. A silent tower still
	# owes the whole welcome. Quote the local starting rate, before bonuses.
	var rate := Hub.own_bale() if k == Homeward.current_planet() else float(Hub.far_cfg(k).get("own_bale", 1.0))
	if rate < 1.0:
		lines.append(TranslationServer.translate("Scrap is worth less here, Lumi, so your bales start at %d%% of the usual price before bonuses.") % roundi(100.0 * rate))
	return lines


## Play the first departure line during the last cleanup stretch. If the
## radio is busy until launch, keep that line in the exit scene.
static func preview_leave(k: int, wr: Wren) -> void:
	if not wr or not wr.awake() or Homeward.ends_here() or Homeward.current_planet() != k:
		return
	var key := exit_beat(k) + "_preview"
	if Homeward.beat_done(key) or Homeward.beat_done(exit_beat(k)) or Homeward.leave_ready(k) or not Homeward.leave_story_told(k):
		return
	var lines := _lines(k, "leave")
	if not lines.is_empty():
		wr.speak(lines[0], wr.stage(), false,
			func() -> bool: return Homeward.current_planet() == k and not Homeward.leave_ready(k) \
				and not Homeward.beat_done(key) and not Homeward.beat_done(exit_beat(k)),
			func() -> void: Homeward.mark_beat(key))


## Everything WREN says at planet k's exit beat after the planet's leave toast, in order:
## the home line (with the meters after this planet's gift), the planet's leave lines, and the
## reason to fly on. `m` = the meters to report.
static func exit_lines(k: int, m: Vector2i) -> Array[String]:
	var out: Array[String] = [home_line(m)]
	var leave := _lines(k, "leave")
	if not leave.is_empty() and Homeward.beat_done(exit_beat(k) + "_preview"):
		leave.pop_front()
	out.append_array(leave)
	var nl: String = next_line(k)
	if nl != "":
		out.append(nl)
	return out


## The planet's way onward is open (generic): its leave gate in homeward.json (hubs at a level,
## or a base level, while Lumi is there), or its stored restoration at chart_at.
static func leave_open(k: int) -> bool:
	if k < 0:
		return false
	if Homeward.leave_pct(k) > 0.0:
		return Homeward.departure_blocker(k) == ""
	if k == Homeward.current_planet():
		var lh: Vector2i = Homeward.leave_hubs(k)
		if lh.x > 0:  # [v7play] a planet with a station gate leaves by it alone: at 50% Bloom Core with
			return Homeward.hubs_at_level(lh.y) >= lh.x  # 5 stations WREN said "Six stations awake" a minute early
		var ob: int = Homeward.leave_base_level(k)
		if ob > 0 and (int(GameState.world.get("hub_level", 1)) >= ob or Frontiers.bases_at_level(ob) > 0):
			return true
	return Homeward.stored_pct(k) >= float(Homeward.cfg().get("chart_at", 0.5)) - 0.0001


## Queues lines for WREN (forced past the signal gate: these are story beats), or toasts them
## when she is not there. Returns how many were queued.
static func speak(w: Node, lines: Array[String]) -> int:
	var wv: Variant = w.get("wren") if w else null
	var wr: Wren = wv as Wren if wv is Wren else null
	for l: String in lines:
		if wr != null:
			wr.speak(l, wr.stage(), true)
		else:
			EventBus.toast.emit(l, "story")
	return lines.size()
