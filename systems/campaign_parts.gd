extends RefCounted
## Each campaign world keeps its own local money, and its own Parts if it was
## landed on since 26 Dec 2026 (flag OWN: Lucas, "start from nothing on every
## planet"). Worlds from before that share one purse in the profile, as they
## did. A world of its own still writes the receipt, with the shared amount
## untouched in it, because its revision also guards one-shot rewards and
## drives. A world checkpoint carries the same receipt so a crash between
## writing the world and its profile can be recovered in either direction.
## Revisions, never the larger balance or elapsed time, decide what is newer.

const KEY := "campaign_parts"
const OWN := "own_parts"


## Whether these flags belong to a world whose Parts stay its own.
static func own(flags: Variant) -> bool:
	return flags is Dictionary and bool((flags as Dictionary).get(OWN, false))


static func campaign(w: Dictionary) -> bool:
	if int(w.get("slot", -1)) == CradleMode.LEGACY_CHALLENGE_SLOT:
		return false
	if w.has("planet"):
		var k := Homeward._planet_of(w)
		return k >= 0 and k < Homeward.planets().size()
	return int(w.get("index", -1)) == 0


static func _slots() -> Dictionary:
	var out := {}
	for w: Dictionary in CradleMode.worlds():
		var s := int(w.get("slot", -1))
		if s >= 0 and s not in out and campaign(w):
			out[s] = w
	return out


static func _active() -> bool:
	if CradleMode.profile.is_empty():
		return false
	var here := CradleMode.current_world()
	if SaveManager.slot != int(here.get("slot", -1)) or not campaign(here):
		return false
	# The first visit to another planet starts sharing. A single world
	# needs no second save file or extra profile writes.
	return CradleMode.profile.has(KEY) or _slots().size() > 1


static func receipt(d: Dictionary) -> Dictionary:
	var r: Variant = d.get(KEY)
	if not r is Dictionary or not r.get("slots") is Array or not SaveManager._number(r.get("rev")) or int(r["rev"]) < 1:
		return {}
	var a: Variant = r.get("amount")
	if not a is Array or a.size() != 2 or not SaveManager._number(a[0]) or not SaveManager._number(a[1]) or float(a[0]) < 0.0:
		return {}
	var slots: Array = []
	for s: Variant in r["slots"]:
		if SaveManager._number(s) and int(s) >= 0 and int(s) != CradleMode.LEGACY_CHALLENGE_SLOT and int(s) not in slots:
			slots.append(int(s))
	if slots.is_empty():
		return {}
	return {"rev": int(r["rev"]), "amount": a.duplicate(), "carry": _fraction(r.get("carry")), "slots": slots}


static func _fraction(f: Variant) -> float:
	return float(f) if SaveManager._number(f) and f >= 0.0 and f < 1.0 else 0.0


static func _carry(flags: Dictionary) -> float:
	var carry: Variant = flags.get("whole_carry")
	return _fraction(carry.get("parts")) if carry is Dictionary else 0.0


## Only accept recorded, valid levels from an older parked slot. Never
## turn a corrupt level into a fully upgraded tool or infer a purchase.
static func _fitted_tools(levels: Dictionary) -> Dictionary:
	var fitted := {}
	for id: String in levels:
		var level: Variant = levels[id]
		if Economy.upgrade_defs.get(id, {}).get("travels", false) and SaveManager._number(level) \
				and level >= 1 and level <= Economy.upgrade_max(id) and level == int(level):
			fitted[id] = int(level)
	return fitted


## A legacy world contributed an independent balance exactly once. A
## stamped world is already a copy of the shared balance, even after an
## older backup of a different planet has replaced its main file.
static func recover(current: Dictionary) -> Dictionary:
	if not _active():
		return {}
	var best := receipt(CradleMode.profile)
	var legacy := {}
	var slots := _slots()
	for s: int in slots:
		if s != SaveManager.slot and not CradleMode.persist:
			continue
		# A parked world can already share Parts or the rocket but still
		# hold Lumi's best gear. One read covers all three migrations.
		var counted: bool = s != SaveManager.slot and s in best.get("slots", [])
		if counted and slots[s].get("rocket_checked", false) and slots[s].get("tools_checked", false):
			continue
		var data := current if s == SaveManager.slot else SaveManager.read_world(SaveManager.slot_path(s))
		if data.is_empty() or not SaveManager.well_formed(data):
			continue
		if s != SaveManager.slot:
			CradleMode.archive_rocket(slots[s], data.get("flags", {}))
			CradleMode.archive_tools(slots[s], _fitted_tools(data.get("upgrades", {})))
		if counted:
			continue
		var saved := receipt(data)
		if saved.is_empty():
			if not data.has(KEY) and s not in best.get("slots", []) and not own(data.get("flags")):
				# Keep only the balance as the next globe can be a large file.
				var old := SaveManager.migrate(data)
				var parts := BigNum.from_serialized(old.get("currencies", {}).get("parts"))
				legacy[s] = {"amount": parts.add_f(RobotParts.items_value(old.get("parts", []))),
					"carry": _carry(old.get("flags", {}))}
		elif s in saved["slots"] and int(saved["rev"]) > int(best.get("rev", 0)):
			best = saved
	var included: Array = best.get("slots", [])
	var amount := BigNum.from_serialized(best.get("amount"))
	var carry := float(best.get("carry", 0.0))
	for s: int in legacy:
		if s in included:
			continue
		amount = amount.add(legacy[s]["amount"])
		carry += float(legacy[s]["carry"])
		included.append(s)
	if included.is_empty():
		return {}
	var extra := Currencies.have_units(carry)
	var wallet := {"rev": maxi(int(best.get("rev", 0)), 1), "amount": amount.add_f(extra).serialize(),
		"carry": _fraction(carry - extra), "slots": included}
	CradleMode.profile[KEY] = wallet
	return wallet


## Called after a load or immediately after the arrival kit. Only a first
## landing can add that kit to the balance. Until the new slot reaches disk
## its grant stays in memory, so a cancelled landing is safe to retry.
static func restore(data: Dictionary = {}) -> void:
	var wallet := recover(data)
	if wallet.is_empty() or own(GameState.flags):
		return
	var total := BigNum.from_serialized(wallet["amount"])
	if data.is_empty() and SaveManager.slot not in wallet["slots"]:
		total = total.add(GameState.get_currency("parts"))
	GameState.currencies["parts"] = total
	if not GameState.flags.get("whole_carry") is Dictionary:
		GameState.flags["whole_carry"] = {}
	GameState.flags["whole_carry"]["parts"] = wallet["carry"]
	GameState._keep_whole("parts")
	GameState.parts.clear()  # legacy held items were folded above


static func _next(amount: BigNum, flags: Dictionary, held: Array) -> Dictionary:
	var wallet := receipt(CradleMode.profile)
	var slots: Array = wallet.get("slots", [])
	if SaveManager.slot not in slots:
		slots.append(SaveManager.slot)
	if own(flags):
		return {"rev": int(wallet.get("rev", 0)) + 1, "amount": wallet.get("amount", BigNum.zero().serialize()),
			"carry": float(wallet.get("carry", 0.0)), "slots": slots}
	return {"rev": int(wallet.get("rev", 0)) + 1, "amount": amount.add_f(RobotParts.items_value(held)).serialize(),
		"carry": _carry(flags), "slots": slots}


## The main thread captures this alongside GameState.to_dict. Never sample
## live currencies at worker completion, play can continue during the write.
static func stamp(data: Dictionary) -> Dictionary:
	if not _active():
		return {}
	var saved := _next(BigNum.from_serialized(data["currencies"].get("parts")), data["flags"], data["parts"])
	data[KEY] = saved
	return saved


## No-save runs have no departure checkpoint to recover.
static func leave_in_memory() -> void:
	if CradleMode.persist or SaveManager.slot == CradleMode.LEGACY_CHALLENGE_SLOT or Homeward.current_planet() < 0:
		return
	CradleMode.profile[KEY] = _next(GameState.get_currency("parts"), GameState.flags, GameState.parts)
