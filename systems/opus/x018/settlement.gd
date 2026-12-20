extends RefCounted
## [x007] Settlement receipts: one rule for every payment that crosses the line between a world
## save (slot) and its profile.
##
## A settlement is a payment whose two halves live in two files: a drive paid in the world and
## owned by the profile; away seconds owed by the profile and paid in the world; a one-shot Parts
## reward marked in the world and counted by the profile's shared Parts wallet. The files roll back
## independently (each falls back to its own .bak, Steam Cloud picks each file by time, the title's
## picker can start from an older checkpoint), so a load can pair a file from before a settlement
## with a file from after it, and the half that is "before" pays again.
##
## Rule: each settlement writes the same receipt into both files (profile["settled"][id] and the
## world's flags["settled"][id]) in the same write as its own half. When a world is entered,
## reconcile() compares the two books: a receipt on one side only means that side is older, and the
## receipt's *other half* is applied to it (charge the price that the older world still holds,
## grant the drive that the older profile lost, mark the one-shot as claimed, cap a stay at what the
## world already paid). Nothing is ever paid out of a receipt. No receipt on either side (every save
## written before this change) leaves the load exactly as it was.
##
## Receipt kinds (id → entry):
##   "game"          {kind, id}  (profile book only)   which campaign this profile is: a new game or a
##                   reset gets a new id, so a world from another campaign can never award a drive
##   "drive:<slot>"  {kind, slot, tier, token, cost, game}  world half: the price; profile half: the tier
##   "land"          {kind, upto}  (world book only)   paid-up-to mark of the away-seconds stream;
##                   the profile half is the world record's monotonic "away_total_s"
##   "once:<slot>:<flag>" {kind, slot, flag, rev}     world half: the flag; profile half: the Parts
##                   inside the shared wallet with receipt revision >= rev
##   "once:<slot>:<key>" {kind, slot, flag, rev, gate: true}  [x018] the same receipt for a reward
##                   whose world marker also pays world-local money or replays world work (a goal,
##                   a woken base, a hex, a Lumi level). The marker is never set from a receipt:
##                   the reward fires again on an older world (its cubes, seeds, unlocks were lost
##                   with that world) and only its Parts half is skipped (pay_parts_once).

const CampaignParts := preload("res://systems/campaign_parts.gd")
const KEY := "settled"
const MAX_ONCE := 96


static func book(d: Dictionary) -> Dictionary:
	var b: Variant = d.get(KEY)
	return b if b is Dictionary else {}


static func _open(d: Dictionary) -> Dictionary:
	if not d.get(KEY) is Dictionary:
		d[KEY] = {}
	return d[KEY]


## A clean copy of a book read from disk (from_dict): only well-formed entries survive.
static func sanitize(b: Variant) -> Dictionary:
	var out := {}
	if not b is Dictionary:
		return out
	for id: Variant in b:
		var e: Variant = b[id]
		if id is String and e is Dictionary and e.get("kind") is String:
			out[id] = (e as Dictionary).duplicate(true)
	return out


# --- Campaign identity -----------------------------------------------------------------------------

## A new book for a brand-new profile (no file yet) or a reset campaign.
static func new_book() -> Dictionary:
	return {"game": {"kind": "game", "id": Crypto.new().generate_random_bytes(8).hex_encode()}}


## This profile's campaign id, created on first use for a profile written before receipts existed.
static func game_id() -> String:
	var b := _open(CradleMode.profile)
	if not b.get("game") is Dictionary or str(b["game"].get("id", "")) == "":
		b["game"] = new_book()["game"]
	return str(b["game"]["id"])


# --- Drive: price in the world, tier in the profile ----------------------------------------------

static func drive_id(slot: int) -> String:
	return "drive:%d" % slot


## World half, written by the same save_game that spends the price. Returns the entry it replaced.
static func stage_drive(tier: int, token: String, cost: Dictionary) -> Variant:
	var id := drive_id(SaveManager.slot)
	var b := _open(GameState.flags)
	var previous: Variant = b.get(id)
	b[id] = {"kind": "drive", "slot": SaveManager.slot, "tier": tier, "token": token, "cost": cost.duplicate(), "game": game_id()}
	return previous


## A refused save_game: the world half goes back to what it was.
static func unstage_drive(previous: Variant) -> void:
	var b := _open(GameState.flags)
	var id := drive_id(SaveManager.slot)
	if previous is Dictionary:
		b[id] = previous
	else:
		b.erase(id)
	if b.is_empty():
		GameState.flags.erase(KEY)


## Profile half, published by the profile write that also publishes the tier.
static func commit_drive() -> void:
	var e: Variant = book(GameState.flags).get(drive_id(SaveManager.slot))
	if e is Dictionary and not CradleMode.profile.is_empty():
		_open(CradleMode.profile)[drive_id(SaveManager.slot)] = (e as Dictionary).duplicate(true)


# --- One-shot Parts rewards (world flag, shared wallet) ------------------------------------------

## A world-local "already paid" flag whose Parts go into the profile's shared wallet. Only needed
## while the wallet is shared: a lone world rolls its flag and its Parts back together.
static func note_once(flag: String, gate: bool = false) -> void:
	if not CampaignParts._active():
		return
	var rev := int(CampaignParts.receipt(CradleMode.profile).get("rev", 0))
	var pending: Variant = SaveManager.get("_write_parts")
	if pending is Dictionary:
		rev = maxi(rev, int(pending.get("rev", 0)))
	var e := {"kind": "once", "slot": SaveManager.slot, "flag": flag, "rev": rev + 1}
	if gate:
		e["gate"] = true  # [x018]
	var id := once_id(flag)
	_open(GameState.flags)[id] = e
	_open(CradleMode.profile)[id] = e.duplicate()
	_prune(GameState.flags)
	_prune(CradleMode.profile)


## [x018] Kept per family (the key before its first ':', "once" for X007's beetle flags), so a
## stream of hex receipts never pushes a goal's or a base's receipt out of the book.
static func _family(e: Dictionary) -> String:
	var f := str(e.get("flag", ""))
	return f.get_slice(":", 0) if e.get("gate", false) and ":" in f else "once"


static func _prune(d: Dictionary) -> void:
	var b := _open(d)
	var fams := {}
	for id: String in b:
		if str(b[id].get("kind")) == "once":
			var fam := _family(b[id])
			if not fams.has(fam):
				fams[fam] = []
			fams[fam].append(id)
	for fam: String in fams:
		var once: Array = fams[fam]
		if once.size() <= MAX_ONCE:
			continue
		once.sort_custom(func(a: String, c: String) -> bool: return int(b[a].get("rev", 0)) < int(b[c].get("rev", 0)))
		for i: int in once.size() - MAX_ONCE:
			b.erase(once[i])


static func once_id(flag: String) -> String:
	return "once:%d:%s" % [SaveManager.slot, flag]


# --- [x018] One-shot Parts whose world marker stays the world's own -------------------------------

## False when the shared wallet already holds this reward's Parts while this world forgot paying
## them (an older world file was loaded, reconcile copied the receipt into its book). Always true
## for a lone world (its flag and its Parts roll back together) and on saves without receipts.
static func parts_due(key: String) -> bool:
	if not CampaignParts._active():
		return true
	var e: Variant = book(GameState.flags).get(once_id(key))
	return not (e is Dictionary and e.get("gate", false))


## The receipt of a one-shot reward's Parts half, written in the same frame as the Parts, so both
## reach the world and the profile with the same checkpoint.
static func note_parts(key: String) -> void:
	note_once(key, true)


## Pays `amount` Parts for the one-shot `key` unless the wallet already holds them. Returns the Parts paid.
static func pay_parts_once(key: String, amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	if not parts_due(key):
		print("[settle] %s: its Parts are already in the wallet" % key)
		return 0.0
	GameState.add_currency("parts", BigNum.from_float(amount))
	note_parts(key)
	return amount


# --- Away seconds: owed by the profile record, paid in the world --------------------------------

## The world's paid-up-to mark of the away stream, or -1 for a world written before it existed.
static func land_paid_upto() -> float:
	var e: Variant = book(GameState.flags).get("land")
	return float(e.get("upto", -1.0)) if e is Dictionary else -1.0


static func land_record(upto: float) -> void:
	_open(GameState.flags)["land"] = {"kind": "land", "upto": upto}


# --- Reconcile ------------------------------------------------------------------------------------

## Called when a world is entered (SaveManager.load_game, after GameState.from_dict and before the
## shared Parts wallet is restored). `loaded` is the raw world dictionary that was read.
## Returns the ids it settled (for logs and tests).
static func reconcile(loaded: Dictionary = {}) -> Array:
	var done: Array = []
	if CradleMode.profile.is_empty() or SaveManager.slot == CradleMode.LEGACY_CHALLENGE_SLOT:
		return done
	var pb := book(CradleMode.profile)
	var wb := book(GameState.flags)
	# Drive, profile older than the world: the world paid, the profile lost the tier. Only for this
	# same campaign (a reset profile never takes a drive from an imported world). Changes the
	# profile in memory; its next write publishes it (and until then every load repeats this).
	var wd: Variant = wb.get(drive_id(SaveManager.slot))
	var game: Variant = pb.get("game")
	if wd is Dictionary and GameState.flags.get("drive_payment") == wd.get("token") \
			and game is Dictionary and str(game.get("id", "")) != "" and game.get("id") == wd.get("game"):
		if Homeward.drive() < int(wd.get("tier", 0)):
			Homeward.state()["drive"] = int(wd["tier"])
			Homeward.mirror_stats()
			done.append("drive->profile")
		if not pb.get(drive_id(SaveManager.slot)) is Dictionary or pb[drive_id(SaveManager.slot)].get("token") != wd.get("token"):
			_open(CradleMode.profile)[drive_id(SaveManager.slot)] = (wd as Dictionary).duplicate(true)
	# Drive, world older than the profile: the profile owns a drive this world never paid for.
	var pd: Variant = pb.get(drive_id(SaveManager.slot))
	if pd is Dictionary and int(pd.get("slot", -1)) == SaveManager.slot and pd.get("cost") is Dictionary \
			and Homeward.drive() >= int(pd.get("tier", 99)) and GameState.flags.get("drive_payment") != pd.get("token") \
			and int(GameState.stats.get("drive_tier", 0)) < int(pd.get("tier", 99)):
		for k: String in pd["cost"]:
			var id := Homeward._cur(k)
			var have := GameState.get_currency(id)
			var price := BigNum.from_float(float(pd["cost"][k]))
			GameState.spend(id, price if have.gte(price) else have)
		GameState.flags["drive_payment"] = pd["token"]
		GameState.stats["drive_tier"] = float(pd["tier"])
		GameState.inc_stat("drive_upgrades")
		_open(GameState.flags)[drive_id(SaveManager.slot)] = (pd as Dictionary).duplicate(true)
		done.append("drive->world")
	# One-shots, world older than the wallet the profile will restore.
	if CampaignParts._active():
		var prof_rev := int(CampaignParts.receipt(CradleMode.profile).get("rev", 0))
		var world_rev := int(CampaignParts.receipt(loaded).get("rev", 0))
		for id: String in pb:
			var e: Dictionary = pb[id]
			if str(e.get("kind")) != "once" or int(e.get("slot", -1)) != SaveManager.slot:
				continue
			var rev := int(e.get("rev", 0))
			if e.get("gate", false):
				# [x018] Only the receipt: the reward's world half is paid again when it fires again.
				if rev <= prof_rev and world_rev < rev and not wb.has(id):
					_open(GameState.flags)[id] = e.duplicate()
					done.append(id)
				continue
			if rev <= prof_rev and world_rev < rev and not GameState.flags.has(str(e["flag"])):
				GameState.flags[str(e["flag"])] = true
				_open(GameState.flags)[id] = e.duplicate()
				done.append(id)
	if not done.is_empty():
		print("[settle] slot %d: %s" % [SaveManager.slot, ", ".join(done)])
	return done
