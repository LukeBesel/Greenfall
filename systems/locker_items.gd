extends RefCounted
## Travel carries the player's equipment, achievements and Codex. Each world's
## triggers, pending CD locations, local wallet and buildings stay in its save.
## The revision follows the wardrobe into a slot. An older slot contributes its
## purchases, but cannot replace newer choices or resurrect deleted outfits.

const OWNED := ["pet_friends", "skins_unlocked", "style_bought", "style_earned", "ship_fittings", "treasures",
	"trinkets", "shards_found", "museum_eggs", "codex", "visions_found", "games_won"]
const CHOICES := ["patch_skin", "lumi_style", "lumi_looks", "designs_looks_only"]
const SECRETS := ["jukebox_encore", "egg_lost_cat", "race_oc_chase", "race_tw_grand"]


static func _dict(src: Dictionary, key: String) -> Dictionary:
	var value: Variant = src.get(key)
	return value if value is Dictionary else {}


static func _owned(a: Dictionary, b: Dictionary, key: String) -> Array:
	var ids := []
	for src: Dictionary in [a, b]:
		if src.get(key) is Array:
			for id: Variant in src[key]:
				if id is String and id != "" and id not in ids:
					ids.append(id)
	return ids


## The same receipt can appear on both planets. Never add counts or pay twice.
static func _best(a: Dictionary, b: Dictionary, key: String) -> Dictionary:
	var counts := {}
	for source: Dictionary in [_dict(a, key), _dict(b, key)]:
		for id: String in source:
			counts[id] = maxi(int(counts.get(id, 0)), int(source[id]))
	return counts


## Older worlds can have independent unlock dates or a plain true. Keep the
## first known date without firing another unlock or copying its local trigger.
static func _achievements(shared: Dictionary, local: Dictionary) -> Dictionary:
	var awards := {}
	for src: Dictionary in [_dict(shared, "achievements"), _dict(local, "achievements")]:
		for id: String in src:
			var stamp: Variant = src[id]
			var prior: Variant = awards.get(id)
			if stamp is int or stamp is float:
				if prior == null or prior is bool or stamp < prior:
					awards[id] = stamp
			elif stamp is bool and stamp and prior == null:
				awards[id] = true
	return awards


## A pre-companion save can record only the workbench repair. Mirror Glim.st()
## when the title archives that save without loading its world first.
static func _found_companion(flags: Dictionary) -> bool:
	var g := _dict(flags, "glim")
	if g.has("found"):
		return bool(g["found"])
	return bool(flags.get("glim_repaired", false)) and not bool(flags.get("glim_repair_pending", false))


## Each copy has one play, including two copies with the same track ID. Older
## worlds had independent cases. Import each one once, then trust the latest
## case, even when empty. A permanent master retires its remaining previews.
static func _case(old: Dictionary, local: Dictionary, recent: bool, imported: bool, masters: Array) -> Array:
	var sources := []
	if not recent or not (local.get("scratched") is Array):
		sources.append(old)
	if recent or not imported:
		sources.append(local)
	var discs := []
	for src: Dictionary in sources:
		if src.get("scratched") is Array:
			for id: Variant in src["scratched"]:
				if id is String and id != "" and id not in masters:
					discs.append(id)
	return discs


static func _merge(shared: Dictionary, local: Dictionary, world: String) -> Dictionary:
	var rev := int(shared.get("locker_revision", 0))
	var recent := int(local.get("locker_revision", 0)) >= rev
	var out := {"locker_revision": maxi(rev, int(local.get("locker_revision", 0)))}
	# photo_taught: whoever can take photos gets wildlife visits on every planet (systems/events.gd).
	for flag: String in ["locker_owned", "glim_repaired", "cat_friend", "cat_styled", "legacy_cats", "photo_taught"]:
		if local.get(flag, false) or shared.get(flag, false):
			out[flag] = true
	# Builds made once for the whole game (the camera robot) are not paid for again on the next planet.
	var builds := {}
	for source: Dictionary in [shared, local]:
		var had := _dict(source, "yard_global")
		for id: Variant in had:
			if had[id] is bool and had[id]:
				builds[id] = true
	if not builds.is_empty():
		out["yard_global"] = builds
	# A companion travels like a worn outfit. Preserve explicit solo and hat removal.
	for source: Dictionary in ([shared, local] if recent else [local, shared]):
		if source.has("trail_cat"):
			out["trail_cat"] = int(source["trail_cat"])
		for i in preload("res://fauna/trail_cat.gd").NAMES.size():
			var key := "cat_hat_" + str(i)
			if source.get(key) is String:
				out[key] = source[key]
	out["design_best"] = _best(shared, local, "design_best")
	out["throw_best"] = _best(shared, local, "throw_best")  # planet/games/free_throw.gd
	out["achievements"] = _achievements(shared, local)
	var uniforms := {}
	for src: Dictionary in ([shared, local] if recent else [local, shared]):
		var jobs := _dict(src, "robot_designs")
		for job: String in jobs:
			var look := _dict(jobs, job)
			# Each channel can be reset to stock independently. Older saves
			# may have just the paint, or just the lights.
			for field: String in ["theme", "glow"]:
				if look.get(field) is String:
					if not uniforms.has(job):
						uniforms[job] = {}
					uniforms[job][field] = look[field]
	out["robot_designs"] = uniforms
	for key: String in OWNED:
		out[key] = _owned(shared, local, key)
	# Keep a museum record without copying local egg triggers, unfinished
	# puzzles, world-space spawn coordinates or the building itself.
	for id: String in _owned(shared, local, "eggs_found"):
		if id not in out["museum_eggs"]:
			out["museum_eggs"].append(id)
	# Gnomes are individually pocketed. Archive their numbered slots for the
	# display while leaving each local chain's triggers and payout untouched.
	var gnomes := []
	for slots: Variant in [shared.get("museum_gnomes"), local.get("museum_gnomes"), local.get("egg_gnomes_parts")]:
		if slots is Array:
			for slot: Variant in slots:
				if (slot is int or slot is float) and int(slot) not in gnomes:
					gnomes.append(int(slot))
	out["museum_gnomes"] = gnomes
	if shared.get("museum_established", false) or local.get("museum_established", false) or local.get("museum_built", false):
		out["museum_established"] = true
	var hull := _dict(local, "ship_style")
	var old_hull := _dict(shared, "ship_style")
	var ship := {"owned": _owned(old_hull, hull, "owned")}
	for slot: String in ShipStyle.KEY.values():
		var paint: Variant = hull.get(slot, old_hull.get(slot)) if recent else old_hull.get(slot, hull.get(slot))
		if paint is String:
			ship[slot] = paint
	out["ship_style"] = ship
	for key: String in CHOICES:
		if (recent and local.has(key)) or not shared.has(key):
			if local.has(key):
				out[key] = local[key]
		else:
			out[key] = shared[key]
	var g := _dict(local, "glim")
	var old_g := _dict(shared, "glim")
	var glim := {"owned": _owned(old_g, g, "owned"), "tiers": _best(old_g, g, "tiers"),
		"found": _found_companion(shared) or _found_companion(local)}
	if old_g.has("hat_progress") or g.has("hat_progress"):
		# Both counters only advance. A visit to a stale world cannot undo a
		# recent find or add its old dry spell a second time.
		glim["hat_progress"] = _best(old_g, g, "hat_progress")
	# An explicit blank initial is a choice too. Returning to a world with
	# an old letter must not stitch it back on.
	for slot: String in Glim.DEFAULT_LOOK.keys() + ["hat_initial"]:
		var equipped: Variant = g.get(slot, old_g.get(slot)) if recent else old_g.get(slot, g.get(slot))
		if equipped is String:
			glim[slot] = Glim.clean_initial(equipped) if slot == "hat_initial" else equipped
	out["glim"] = glim
	var s := _dict(local, "songs")
	var old_s := _dict(shared, "songs")
	var songs := {"found": _owned(old_s, s, "found"), "secrets": _owned(old_s, s, "secrets")}
	for secret: String in SECRETS:
		if local.get(secret, false) and secret not in songs["secrets"]:
			songs["secrets"].append(secret)
	if s.get("first_cd", false) or old_s.get("first_cd", false):
		songs["first_cd"] = true
		var had := old_s if old_s.get("first_cd", false) else s
		if had.has("first_id"):
			songs["first_id"] = had["first_id"]
	songs["plays"] = _best(old_s, s, "plays")
	songs["scratched"] = _case(old_s, s, recent, _dict(shared, "case_worlds").has(world), songs["found"])
	out["songs"] = songs
	var r := _dict(local, "radio")
	var old_r := _dict(shared, "radio")
	var radio := {"unlocked": _owned(old_r, r, "unlocked")}
	var song: Variant = r.get("song", old_r.get("song")) if recent else old_r.get("song", r.get("song"))
	if song is String:
		radio["song"] = song
	out["radio"] = radio
	return out.duplicate(true)


## Called only on departure, never from a general profile save or during previews.
static func archive(profile: Dictionary, flags: Dictionary) -> void:
	# The fittings belong to the rocket. Leave the towns' reward flags and
	# quest counts on Verdance so another planet cannot redeem them.
	flags["ship_fittings"] = Array(HubPlan.rocket_fittings(flags))
	var shared := _dict(profile, "locker")
	var world := str(int(profile.get("current", 0)))
	var merged := _merge(shared, flags, world)
	# Title-screen selection archives a disk snapshot without rewriting that
	# slot. Keep the migration receipt in the profile so a revisit is safe.
	var imported := _dict(shared, "case_worlds").duplicate()
	imported[world] = true
	merged["case_worlds"] = imported
	if flags.has("songs") or not merged["songs"]["scratched"].is_empty():
		var songs := _dict(flags, "songs")
		songs["scratched"] = merged["songs"]["scratched"].duplicate()
		flags["songs"] = songs
	merged["locker_revision"] += 1
	flags["locker_revision"] = merged["locker_revision"]
	profile["locker"] = merged


static func restore(profile: Dictionary, flags: Dictionary, stats: Dictionary) -> void:
	var shared := _dict(profile, "locker")
	if shared.is_empty():
		return
	var items := _merge(shared, flags, str(int(profile.get("current", 0))))
	var jobs := _dict(flags, "robot_designs")
	# Earned suits and their lights travel. Parts and contract liveries stay local.
	for job: String in items["robot_designs"]:
		var look := _dict(jobs, job)
		look.merge(items["robot_designs"][job], true)
		jobs[job] = look
	flags["robot_designs"] = jobs
	items.erase("robot_designs")
	for key: String in ["glim", "songs", "radio", "ship_style"]:
		var bucket := _dict(flags, key)
		bucket.merge(items[key], true)
		flags[key] = bucket
		items.erase(key)
	flags.merge(items, true)
	stats["cds_found"] = maxi(int(stats.get("cds_found", 0)), flags["songs"]["found"].size())
	for key: String in ["treasures", "trinkets", "shards_found"]:
		var stat := key if key == "shards_found" else key + "_found"
		stats[stat] = maxi(int(stats.get(stat, 0)), flags[key].size())
