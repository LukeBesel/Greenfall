extends RefCounted
## F133: a no-repeat shuffle for the CD player's "random songs".
##
## Every owned song is heard once before any is heard again. The collection may change
## between picks: a new CD joins the round in progress at a random place, a song that is
## gone leaves it. A round never opens with the song that closed the one before, so no
## song plays twice in a row while there are two.
##
## One-use discs (scratched CDs) are never part of a round. The only way one comes out
## of next() is allow_once(id): the player's own choice, for one copy, used up by the
## pick that returns it. With no consent the bag cannot name a disc at all, because it
## never reads the case.
##
## Pure and seeded. State is three plain arrays (to_dict / from_dict). Nothing here
## touches the game; the caller plays what next() returns.

var ahead: Array[String] = []  # still to come this round, next first
var heard: Array[String] = []  # already played this round
var last: String = ""
var once: Array[String] = []  # one-use discs the player asked for, oldest first
var rng := RandomNumberGenerator.new()


func _init(seed_: int = 0) -> void:
	if seed_ != 0:
		rng.seed = seed_
	else:
		rng.randomize()


## The player chose to hear this one-use disc in the mix: one copy, one time. `discs` is
## the discs on hand now. False when every copy on hand is already spoken for.
func allow_once(id: String, discs: Array) -> bool:
	if once.count(id) >= discs.count(id):
		return false
	once.append(id)
	return true


## Call when the case changes outside the bag (a disc played by hand, lost, or its song
## now owned): a consent does not outlive the disc it was given for.
func sync_discs(discs: Array, owned: Array = []) -> void:
	var i: int = 0
	while i < once.size():
		if once.count(once[i]) > discs.count(once[i]) or owned.has(once[i]):
			once.remove_at(i)
		else:
			i += 1


## Takes a consent back (the player changed their mind, or the disc is gone).
func withdraw(id: String) -> bool:
	var i: int = once.find(id)
	if i < 0:
		return false
	once.remove_at(i)
	return true


## The next thing to play: {"id": song, "one_use": bool}, or {} when there is nothing.
## `owned` is the playable collection now. `discs` is the one-use discs on hand now
## (ids, may repeat); it is only used to drop consents whose disc is no longer there.
## The bag never picks from it.
func next(owned: Array, discs: Array = []) -> Dictionary:
	sync_discs(discs, owned)
	if not once.is_empty():
		var id: String = once.pop_front()
		last = id
		return {"id": id, "one_use": true}
	_sync(owned)
	if ahead.is_empty():
		_new_round(owned)
	if ahead.is_empty():
		return {}
	var pick: String = ahead.pop_front()
	heard.append(pick)
	last = pick
	return {"id": pick, "one_use": false}


## A song was played some other way (picked by hand, the first song of a session):
## it counts as heard this round.
func note_played(id: String, owned: Array) -> void:
	if not owned.has(id):
		return
	_sync(owned)
	ahead.erase(id)
	if not heard.has(id):
		heard.append(id)
	last = id


## What the round still holds, without changing it (for a "next up" line or a test).
func peek(owned: Array) -> Array[String]:
	var copy: Array[String] = []
	for id: String in ahead:
		if owned.has(id):
			copy.append(id)
	return copy


func _sync(owned: Array) -> void:
	for list: Array[String] in [ahead, heard]:
		for i: int in range(list.size() - 1, -1, -1):
			if not owned.has(list[i]):
				list.remove_at(i)
	for id: Variant in owned:
		var s: String = str(id)
		if not ahead.has(s) and not heard.has(s):
			# A new CD: somewhere in what is left of this round. A song that left and came
			# back straight after playing counts as heard, so it is never next to itself.
			if s == last and ahead.is_empty():
				heard.append(s)
			else:
				ahead.insert(rng.randi_range(1 if s == last else 0, ahead.size()), s)


func _new_round(owned: Array) -> void:
	heard.clear()
	ahead.clear()
	for id: Variant in owned:
		if not ahead.has(str(id)):
			ahead.append(str(id))
	for i: int in range(ahead.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: String = ahead[i]
		ahead[i] = ahead[j]
		ahead[j] = t
	if ahead.size() > 1 and ahead[0] == last:
		var k: int = rng.randi_range(1, ahead.size() - 1)
		ahead[0] = ahead[k]
		ahead[k] = last


func to_dict() -> Dictionary:
	return {"ahead": ahead.duplicate(), "heard": heard.duplicate(), "last": last, "once": once.duplicate()}


func from_dict(d: Dictionary) -> void:
	ahead.assign(d.get("ahead", []))
	heard.assign(d.get("heard", []))
	last = str(d.get("last", ""))
	once.assign(d.get("once", []))
