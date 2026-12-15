extends RefCounted
## [F204] A waiting room in front of the one message bar. Domain code only; nothing uses it.
##
## The live bar (ui/subtitles.gd) takes every message at once and orders them by kind. It does
## not know how long a message stays true or whether the player must act on it, so a story line
## is never dropped however late, and a warning of kind "info" is dropped after 20 s like any
## other. This holds messages until the bar is free and hands over one at a time, using two
## facts the sender gives: `valid_s` (how long the message is still true) and `critical` (the
## player has to act before it stops being true).
##
## Policies (pass to pop):
##   "deadline"  critical messages first, the one that runs out soonest ahead; then by kind;
##               anything that is no longer true when its turn comes is dropped, whatever its kind.
##   "topic"     the same, and a newer message on the same topic replaces the waiting one.
##
## Bounded: at most MAX messages wait; the newest non-critical one is refused when full.

const MAX := 24
const KIND_RANK := {"speech": 0, "story": 1, "hint": 2, "tip": 2, "goal": 2}  # everything else 3

var waiting: Array[Dictionary] = []
var dropped_expired := 0
var refused := 0
var replaced := 0


## a: {id, kind, text, t, valid_s, critical, topic?}
func push(a: Dictionary, policy: String) -> void:
	if policy == "topic" and str(a.get("topic", "")) != "":
		for i: int in waiting.size():
			if str(waiting[i].get("topic", "")) == str(a.topic):
				waiting[i] = a
				replaced += 1
				return
	if waiting.size() >= MAX:
		if not bool(a.get("critical", false)):
			refused += 1
			return
		for i: int in range(waiting.size() - 1, -1, -1):
			if not bool(waiting[i].get("critical", false)):
				waiting.remove_at(i)
				refused += 1
				break
	waiting.append(a)


static func _before(a: Dictionary, b: Dictionary) -> bool:
	var ca := bool(a.get("critical", false))
	var cb := bool(b.get("critical", false))
	if ca != cb:
		return ca
	if ca:
		return float(a.t) + float(a.valid_s) < float(b.t) + float(b.valid_s)
	var ra := int(KIND_RANK.get(str(a.kind), 3))
	var rb := int(KIND_RANK.get(str(b.kind), 3))
	return ra < rb if ra != rb else float(a.t) < float(b.t)


## The next message to show at `now`, or {} when nothing true is waiting. `lead_s` is how long
## the bar needs before the player can have read it; a message that would run out sooner is
## dropped instead of shown.
func pop(now: float, lead_s: float = 0.0) -> Dictionary:
	var best := -1
	var i := 0
	while i < waiting.size():
		var a: Dictionary = waiting[i]
		if now + lead_s > float(a.t) + float(a.valid_s):
			waiting.remove_at(i)
			dropped_expired += 1
			continue
		if best < 0 or _before(a, waiting[best]):
			best = i
		i += 1
	if best < 0:
		return {}
	var out: Dictionary = waiting[best]
	waiting.remove_at(best)
	return out
