extends RefCounted
## [f119] What a Continue owes a rare part signal that was in its final seconds when the game was
## saved. WorldEvents.resume_saved() drops such a signal without a word in two cases:
##   - its part was dug up but the save was written before the events ticked again (dug while a
##     menu or a launch held the events, or in the save's own frame): the bonus was never paid;
##   - under 2 s were left: the beam is gone after the load with no "faded" line, and the event
##     is not put on the recent list.
## settle() pays or fades those two through the game's own _pay and _finish, once, and leaves
## every other saved event to resume_saved(). Call it on the line before resume_saved(), so a
## dig made while a menu held the first frame after the load is seen too. Not wired in: docs/fable/F119.md has the integration point.

const ID: String = "rare_part_signal"
const MIN_RESUME_S: float = 2.0  # resume_saved's own limit


## Returns "paid", "faded" or "" (nothing owed here).
static func settle(ev: WorldEvents) -> String:
	if ev == null or ev.world == null or not ev.active.is_empty():
		return ""
	var st: Dictionary = WorldEvents.persist_state()
	var rec: Variant = st.get("active")
	if not (rec is Dictionary) or str((rec as Dictionary).get("id", "")) != ID:
		return ""
	var saved: Dictionary = rec
	var field: HexField = ev.world.field
	var part: int = int(saved.get("part", -1))
	if part < 0 or part >= field.part_pos.size():
		return ""
	var found: bool = field.part_found[part] == 1
	var left: float = float(saved.get("left", 0.0))
	if not found and left >= MIN_RESUME_S:
		return ""  # resume_saved puts the beam back
	var d: Dictionary = WorldEvents.def(ID)
	ev.active = {"id": ID, "name": str(d.get("name", ID)), "left": left, "dur": float(d.get("duration_s", 120)),
		"hint": "", "progress": "", "pos": null, "part": part}
	if found:
		var got: String = ev._pay(d.get("reward", {}), field.part_pos[part], ID)
		ev._finish(true, TranslationServer.translate("That was the signal: a stash with a rare part inside. %s") % got)
		return "paid"
	ev._finish(false, TranslationServer.translate("The signal faded. The part is still down there; the detector will find it."))
	return "faded"
