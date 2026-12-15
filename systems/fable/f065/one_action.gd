extends RefCounted
## [F065] One action and one target out of three kinds of advice:
## - the primary goal: the card's step. It persists; nothing here ever replaces its id;
## - invitations: optional offers that stay open (a second Scoopie or a Haul Bug at the Bot Bay);
## - timed discoveries: offers with a window (a part signal, Juno's "we could fly to ...").
##
## decide() is a pure function of what is true now plus a small memo that is saved with the game,
## so an interruption (a menu, a flight, Continue) cannot leave a different answer behind: when it
## ends, the answer is the one an uninterrupted game gives at the same play time.
##
## Rules, in order:
## 1. While a menu is open, a flight runs or the game loads: nothing is shown ("hold"); the answer
##    that comes back afterwards is in `resume`.
## 2. An offer the player took (take()) is the action while it is open and available.
## 3. A timed discovery that is open, not declined and not taken shows as the target only while the
##    primary step is open-ended ("hex": clean anywhere). The one that closes first wins. Against a
##    primary step with a place of its own it is a note (`also`), never the target.
## 4. An invitation is a note until it is taken.
## 5. Otherwise the primary step.
## Windows are measured on the play clock the caller passes in (GameState.stats.time_played, saved),
## from the first moment the offer was seen (memo.seen), never on the engine's tick clock.
##
## primary: {id, action, to, pos, row}. to: "bench" "hex" "bin" "depot" "place" "bay" "rocket" "".
## offer: {id, kind: "invite" | "timed", action, to, pos, row, lasts: seconds (timed), available: bool}
## memo: {taken: id, seen: {id: play seconds}, declined: {id: true}, timed: {id: true}} (JSON-safe).

const HOLD: Array[String] = ["modal", "flight", "loading"]
const OPEN_ENDED: Array[String] = ["hex", ""]


static func new_memo() -> Dictionary:
	return {"taken": "", "seen": {}, "declined": {}, "timed": {}}


## Notes what is on offer now (the first sighting starts a timed window) and forgets what is gone.
## Call it once per check, before decide(), also while held: seeing is not showing.
static func observe(memo: Dictionary, offers: Array, now: float, busy: String = "") -> void:
	var live: Dictionary = {}
	for o: Dictionary in offers:
		live[str(o.id)] = o
		# A window starts when the offer could first be shown, not behind a menu.
		if bool(o.get("available", true)) and not (memo.seen as Dictionary).has(str(o.id)) and busy not in HOLD:
			memo.seen[str(o.id)] = now
	var taken := str(memo.get("taken", ""))
	if taken != "" and (not live.has(taken) or not is_open(live[taken], memo, now)):
		memo.taken = ""
	# An invitation that is withdrawn loses its marks, so it can be made again later. A timed
	# discovery keeps its mark: its window never starts twice (give a new discovery a new id).
	for id: String in (memo.seen as Dictionary).keys():
		if not live.has(id) and not str(id) in (memo.get("timed", {}) as Dictionary):
			memo.seen.erase(id)
			memo.declined.erase(id)
	for o: Dictionary in offers:
		if str(o.get("kind", "")) == "timed" and (memo.seen as Dictionary).has(str(o.id)):
			memo.timed[str(o.id)] = true


static func closes_at(o: Dictionary, memo: Dictionary) -> float:
	if str(o.get("kind", "")) != "timed" or not (memo.seen as Dictionary).has(str(o.id)):
		return INF
	return float(memo.seen[str(o.id)]) + float(o.get("lasts", 0.0))


static func is_open(o: Dictionary, memo: Dictionary, now: float) -> bool:
	if not bool(o.get("available", true)) or (memo.declined as Dictionary).has(str(o.id)):
		return false
	if not (memo.seen as Dictionary).has(str(o.id)):
		return false
	return now < closes_at(o, memo)


static func take(memo: Dictionary, offers: Array, id: String, now: float) -> bool:
	for o: Dictionary in offers:
		if str(o.id) == id and is_open(o, memo, now):
			memo.taken = id
			return true
	return false


## The player turned it down (dismissed it, or did the primary step's own work instead).
static func decline(memo: Dictionary, id: String) -> void:
	memo.declined[id] = true
	if str(memo.get("taken", "")) == id:
		memo.taken = ""


static func decide(primary: Dictionary, offers: Array, busy: String, now: float, memo: Dictionary) -> Dictionary:
	var answer := _answer(primary, offers, now, memo)
	if busy in HOLD:
		return {"source": "hold", "id": str(primary.get("id", "")), "primary": str(primary.get("id", "")), "action": "", "to": "",
			"pos": null, "row": [], "also": [], "resume": answer}
	return answer


static func _answer(primary: Dictionary, offers: Array, now: float, memo: Dictionary) -> Dictionary:
	var notes: Array[String] = []
	var pick: Dictionary = {}
	var taken := str(memo.get("taken", ""))
	var timed: Dictionary = {}
	for o: Dictionary in offers:
		if not is_open(o, memo, now):
			continue
		if str(o.id) == taken:
			pick = o
		elif str(o.get("kind", "")) == "timed" and (timed.is_empty() or closes_at(o, memo) < closes_at(timed, memo)
				or (closes_at(o, memo) == closes_at(timed, memo) and str(o.id) < str(timed.id))):
			timed = o
	if pick.is_empty() and not timed.is_empty() and str(primary.get("to", "")) in OPEN_ENDED and not primary.is_empty():
		pick = timed
	for o: Dictionary in offers:
		if is_open(o, memo, now) and (pick.is_empty() or str(o.id) != str(pick.id)):
			notes.append(str(o.id))
	notes.sort()
	var from: Dictionary = primary if pick.is_empty() else pick
	return {"source": "primary" if pick.is_empty() else "%s:%s" % [pick.kind, pick.id], "id": str(from.get("id", "")),
		"primary": str(primary.get("id", "")), "action": str(from.get("action", "")), "to": str(from.get("to", "")),
		"pos": from.get("pos", null), "row": from.get("row", []), "also": notes, "resume": {}}


## The same answer as text, for comparing two runs.
static func line(d: Dictionary) -> String:
	var r: Dictionary = d.get("resume", {})
	return "%s|%s|%s|%s|%s|%s|%s%s" % [d.get("source", ""), d.get("id", ""), d.get("primary", ""), d.get("action", ""), d.get("to", ""),
		str(d.get("pos", null)), ",".join(PackedStringArray(d.get("also", []))), "" if r.is_empty() else " >> " + line(r)]
