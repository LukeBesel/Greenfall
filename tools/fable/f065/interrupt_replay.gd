extends RefCounted
## [F065] Replays one stretch of play second by second through systems/fable/f065/one_action.gd,
## with and without an interruption, and compares what the player is told.
##
## A script: {primaries: [[from play second, primary]], offers: [{offer, from, to}],
## acts: [[play second, "take" | "decline", offer id]], breaks: [{at, kind, wall, play}]}.
## kind "modal": the play clock stands still for `wall` seconds. "reload": the same, and the memo
## goes through JSON text and back. "flight": nothing is shown for `play` seconds of play.
##
## clock "play" is the module as written. clock "ticks" replays the rule the game uses today for
## Juno's return invitation (Objectives.return_invite_until_ms against Time.get_ticks_msec(), the
## invitation held in GlimGuide and not saved): windows run on wall time and a reload forgets them.

const OneAction := preload("res://systems/fable/f065/one_action.gd")
const LENGTH := 120

var faults: Array[String] = []
var _kind: Dictionary = {}


func _primary_at(script: Dictionary, t: int) -> Dictionary:
	var out: Dictionary = {}
	for p: Array in script.primaries:
		if t >= int(p[0]):
			out = p[1]
	return out


func _offers_at(script: Dictionary, t: int) -> Array:
	var out: Array = []
	for o: Dictionary in script.get("offers", []):
		if t >= int(o.from) and t < int(o.to):
			out.append(o.offer)
	return out


## One run. Returns {lines: [text per play second], resumes: {play second: text}, memo}.
func run(script: Dictionary, clock: String = "play", with_breaks: bool = true) -> Dictionary:
	var memo := OneAction.new_memo()
	var wall := 0.0
	var lines: Array[String] = []
	var resumes: Dictionary = {}
	var first_seen: Dictionary = {}
	var gone: Dictionary = {}
	var hold_until := -1
	for t: int in LENGTH:
		var primary := _primary_at(script, t)
		var offers := _offers_at(script, t)
		if with_breaks:
			for b: Dictionary in script.get("breaks", []):
				if int(b.at) != t:
					continue
				var kind := str(b.kind)
				if kind == "flight":
					hold_until = t + int(b.play)
					continue
				# A menu or a load: the play clock stands still, the wall clock does not.
				var now0 := wall if clock == "ticks" else float(t)
				OneAction.observe(memo, offers, now0, "modal" if kind == "modal" else "loading")
				var held := OneAction.decide(primary, offers, "modal" if kind == "modal" else "loading", now0, memo)
				if str(held.source) != "hold" or str(held.to) != "" or str(held.action) != "":
					faults.append("t=%d: something is shown behind a %s" % [t, kind])
				wall += float(b.wall)
				if kind == "reload":
					if clock == "ticks":
						# Not saved: the window is gone, and the line once spoken is never spoken again.
						var fresh := OneAction.new_memo()
						for id: String in (memo.timed as Dictionary):
							fresh.seen[id] = -INF
							fresh.timed[id] = true
						memo = fresh
					else:
						memo = JSON.parse_string(JSON.stringify(memo))
		var busy := "flight" if t < hold_until else ""
		var now := wall if clock == "ticks" else float(t)
		OneAction.observe(memo, offers, now, busy)
		for a: Array in script.get("acts", []):
			if int(a[0]) == t and busy == "":
				if str(a[1]) == "take":
					OneAction.take(memo, offers, str(a[2]), now)
				else:
					OneAction.decline(memo, str(a[2]))
					gone[str(a[2])] = true
		var d := OneAction.decide(primary, offers, busy, now, memo)
		if clock == "play":
			_check(d, primary, offers, busy, t, first_seen, gone)
		if busy != "":
			resumes[t] = OneAction.line(d.resume)
			lines.append("hold")
		else:
			lines.append(OneAction.line(d))
		wall += 1.0
	return {"lines": lines, "resumes": resumes, "memo": memo}


## What must hold at every second, judged from the script alone (not from the memo).
func _check(d: Dictionary, primary: Dictionary, offers: Array, busy: String, t: int, first_seen: Dictionary, gone: Dictionary) -> void:
	var by_id: Dictionary = {}
	for o: Dictionary in offers:
		by_id[str(o.id)] = o
		_kind[str(o.id)] = str(o.get("kind", ""))
		if busy == "" and not first_seen.has(str(o.id)):
			first_seen[str(o.id)] = t
	for id: String in first_seen.keys():
		if not by_id.has(id) and str(_kind.get(id, "")) == "invite":
			first_seen.erase(id)
			gone.erase(id)
	if str(d.primary) != str(primary.get("id", "")):
		faults.append("t=%d: the primary step reads %s, the card says %s" % [t, d.primary, primary.get("id", "")])
	if busy != "":
		if str(d.source) != "hold" or str(d.to) != "" or not (d.also as Array).is_empty():
			faults.append("t=%d: something is shown during a %s" % [t, busy])
		d = d.resume
	var shown: Array[String] = []
	shown.append_array(d.also)
	if str(d.source) == "primary":
		if str(d.id) != str(primary.get("id", "")) or str(d.to) != str(primary.get("to", "")) or str(d.action) != str(primary.get("action", "")):
			faults.append("t=%d: source primary, but the action is not the card's" % t)
	else:
		var id := str(d.source).get_slice(":", 1)
		shown.append(id)
		if not by_id.has(id) or str(d.to) != str(by_id[id].to) or str(d.id) != id:
			faults.append("t=%d: the target is not the offer's own (%s)" % [t, d.source])
	for id: String in shown:
		if not by_id.has(id):
			faults.append("t=%d: %s is shown but not on offer" % [t, id])
			continue
		var o: Dictionary = by_id[id]
		var from := int(first_seen.get(id, 1 << 30))
		if t < from or float(t) >= float(from) + float(o.get("lasts", INF)) or gone.has(id):
			faults.append("t=%d: %s is shown outside its window or after it was declined" % [t, id])
	if shown.size() != _unique(shown):
		faults.append("t=%d: an offer is shown twice" % t)


static func _unique(a: Array[String]) -> int:
	var d: Dictionary = {}
	for s: String in a:
		d[s] = true
	return d.size()


## Seconds at which the interrupted run tells the player something else than the same play without
## the interruption. A menu or a load takes no play time, so every second is compared; of a
## flight, the seconds outside it, and inside it what would come back.
func differences(script: Dictionary, clock: String = "play") -> Array[int]:
	var plain: Dictionary = run(script, "play", false)
	var cut: Dictionary = run(script, clock, true)
	var out: Array[int] = []
	for t: int in LENGTH:
		var want := str((plain.lines as Array)[t])
		var got := str((cut.lines as Array)[t])
		if got == "hold":
			got = str((cut.resumes as Dictionary)[t])
		if got != want:
			out.append(t)
	return out


## True when an act of the script falls inside one of its flights (the player cannot act there, so
## the two runs are different plays and are not compared).
static func act_in_flight(script: Dictionary) -> bool:
	for b: Dictionary in script.get("breaks", []):
		if str(b.kind) != "flight":
			continue
		for a: Array in script.get("acts", []):
			if int(a[0]) >= int(b.at) and int(a[0]) < int(b.at) + int(b.play):
				return true
		# An offer first made during the flight starts its window on landing: a different play too.
		for o: Dictionary in script.get("offers", []):
			if int(o.from) >= int(b.at) and int(o.from) < int(b.at) + int(b.play):
				return true
	return false


static func offer_sets(bay: Dictionary, invite_back: Dictionary, signal_part: Dictionary) -> Dictionary:
	var short := signal_part.duplicate()
	short["id"] = "part_signal_2"
	short["lasts"] = 10.0
	return {
		"none": {"offers": [], "acts": []},
		"bay invitation": {"offers": [{"offer": bay, "from": 10, "to": 90}], "acts": []},
		"bay invitation taken": {"offers": [{"offer": bay, "from": 10, "to": 90}], "acts": [[15, "take", str(bay.id)]]},
		"return invitation": {"offers": [{"offer": invite_back, "from": 20, "to": LENGTH}], "acts": []},
		"return invitation taken": {"offers": [{"offer": invite_back, "from": 20, "to": LENGTH}], "acts": [[24, "take", str(invite_back.id)]]},
		"return invitation declined": {"offers": [{"offer": invite_back, "from": 20, "to": LENGTH}], "acts": [[25, "decline", str(invite_back.id)]]},
		"part signal": {"offers": [{"offer": signal_part, "from": 5, "to": LENGTH}], "acts": []},
		"all three": {"offers": [{"offer": bay, "from": 10, "to": 90}, {"offer": invite_back, "from": 20, "to": LENGTH}, {"offer": signal_part, "from": 5, "to": LENGTH}], "acts": [[50, "take", str(bay.id)]]},
		"two signals": {"offers": [{"offer": signal_part, "from": 18, "to": LENGTH}, {"offer": short, "from": 26, "to": LENGTH}], "acts": []},
	}


static func break_sets() -> Dictionary:
	var out := {"none": []}
	for at: int in [12, 21, 30, 44, 61]:
		out["menu at %d" % at] = [{"at": at, "kind": "modal", "wall": 40.0}]
		out["Continue at %d" % at] = [{"at": at, "kind": "reload", "wall": 60.0}]
		out["flight at %d" % at] = [{"at": at, "kind": "flight", "play": 10}]
		out["menu, then Continue at %d" % at] = [{"at": at, "kind": "modal", "wall": 20.0}, {"at": at + 3, "kind": "reload", "wall": 30.0}]
	return out
