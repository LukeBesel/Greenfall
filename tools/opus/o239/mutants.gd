extends RefCounted
## O239: planted faults in the completion-cue path of SphereCrew, used to
## check that a smaller set of O041 ledger runs still notices each kind of
## cue error the full set notices. Not wired into the game.

const NAMES := ["double_cue", "drop_finished_on_save", "cue_clean_paint", "erase_keeps_pending", "never_done", "reload_forgets_pending", "lumi_steals_cue", "cue_off_by_one"]


static func script_for(name: String) -> Script:
	match name:
		"double_cue": return DoubleCue
		"drop_finished_on_save": return DropFinished
		"cue_clean_paint": return CueClean
		"erase_keeps_pending": return EraseKeeps
		"never_done": return NeverDone
		"reload_forgets_pending": return ReloadForgets
		"lumi_steals_cue": return LumiSteals
		"cue_off_by_one": return OffByOne
	return null


## Every completion cue is sent twice.
class DoubleCue extends SphereCrew:
	var _hit := false
	func _completed_patch(seed_: int, z: Dictionary, seen: Dictionary) -> int:
		_hit = false
		var once := func(_n: int) -> void: _hit = true
		area_finished.connect(once)
		var n := super(seed_, z, seen)
		area_finished.disconnect(once)
		if _hit:
			area_finished.emit(n)
		return n


## A save drops tiles that finished before the zone poll (lost cue after Continue).
class DropFinished extends SphereCrew:
	func to_dict() -> Dictionary:
		var d := super()
		d["finished_area"] = []
		return d


## Paint over clean ground arms a cue.
class CueClean extends SphereCrew:
	func set_zone_cell(role: String, cell: int, on: bool) -> void:
		super(role, cell, on)
		if on and role == "clean":
			_pending_area[cell] = true


## Erasing a painted tile leaves it armed.
class EraseKeeps extends SphereCrew:
	func set_zone_cell(role: String, cell: int, on: bool) -> void:
		var had := _pending_area.has(cell)
		super(role, cell, on)
		if not on and had:
			_pending_area[cell] = true


## Some finished tiles never leave the paint (a lost completion).
class NeverDone extends SphereCrew:
	func zone_cell_done(role: String, c: int) -> bool:
		if role == "clean" and c % 5 == 0:
			return false
		return super(role, c)


## A load forgets which painted tiles were worked (no cue after Continue).
class ReloadForgets extends SphereCrew:
	func from_dict(d: Dictionary) -> void:
		super(d)
		_pending_area.clear()


## A tile cleaned outside the crew's own pickup is disarmed (Lumi's pickups
## and anything else that clears junk between polls lose their cue).
class LumiSteals extends SphereCrew:
	func prune_zones() -> int:
		for c: int in _pending_area.keys():
			if cells != null and not cells.is_dirty(c) and not _claimed.has(c):
				var mine := false
				for u: Dictionary in units:
					if int(u.job) == c or unit_cell(u) == c:
						mine = true
						break
				if not mine:
					_pending_area.erase(c)
		return super()


## Cues report one tile more than the patch.
class OffByOne extends SphereCrew:
	func _completed_patch(seed_: int, z: Dictionary, seen: Dictionary) -> int:
		var got: Array = []
		var grab := func(n: int) -> void: got.append(n)
		area_finished.connect(grab)
		# Swallow the real cue by blocking signals while the base code runs.
		set_block_signals(true)
		var before := _pending_area.duplicate()
		var n := super(seed_, z, seen)
		set_block_signals(false)
		area_finished.disconnect(grab)
		var worked := false
		for c: Variant in before:
			if not _pending_area.has(c) and not z.has(c):
				worked = true
		if worked and n > 0:
			area_finished.emit(n + 1)
		return n
