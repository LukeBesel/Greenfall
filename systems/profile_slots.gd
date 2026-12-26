class_name ProfileSlots
extends RefCounted
## [worlds2] The three save profiles (SaveManager.profile_dir: user://saves/p1..p3). Each holds its
## own Cradle Mode profile (profile.save: worlds, Starseeds, Heirlooms, the profile's name) and its
## worlds' save slots; settings are shared. This reads summaries for the title screen
## (ui/profile_picker.gd) and renames profiles. Pure helpers take dictionaries so tests need no files.

const NAME_MAX: int = 24

## Dev (title shots): summaries shown in place of slots' files, {n: summary}.
static var dev_summaries: Dictionary = {}


## A title-screen summary from a profile dict and its current world's save dict (pure):
## {empty, name, time_s, worlds, world, district, bloom_pct, saved_unix}.
static func summary_from(prof: Dictionary, save: Dictionary, n: int) -> Dictionary:
	var empty: bool = save.is_empty() and prof.is_empty()
	var out: Dictionary = {"empty": empty, "name": display_name(prof, n), "time_s": 0.0, "worlds": 0, "world": "",
		"district": "", "bloom_pct": 0, "saved_unix": 0.0}
	if empty:
		return out
	var ws: Array = prof.get("worlds", [])
	var cur: int = clampi(int(prof.get("current", 0)), 0, maxi(ws.size() - 1, 0))
	var t: float = 0.0
	for i: int in ws.size():
		if i != cur and ws[i] is Dictionary:
			t += float(((ws[i] as Dictionary).get("stats", {}) as Dictionary).get("time_played", 0.0))
	t += float((save.get("stats", {}) as Dictionary).get("time_played", 0.0))
	out["time_s"] = t
	out["worlds"] = maxi(ws.size(), 1)
	out["world"] = str((ws[cur] as Dictionary).get("name", "Verdance")) if not ws.is_empty() and ws[cur] is Dictionary else "Verdance"
	out["planet"] = Currencies.world_planet(ws[cur]) if not ws.is_empty() and ws[cur] is Dictionary else Currencies.VERDANCE  # [planets-money] whose money
	var flags: Dictionary = save.get("flags", {})
	out["district"] = str(flags.get("last_district", "")) if flags.get("last_district", "") != "<null>" else ""
	var total: int = maxi(Bloom.milestones().size(), 1)
	out["bloom_pct"] = int(round(100.0 * float((flags.get("bloom_done", []) as Array).size()) / float(total)))
	# The two currencies (Cubes and Parts), as numbers for the card.
	var money: Dictionary = save.get("currencies", {})
	out["cubes"] = BigNum.from_serialized(money["cubes"]).to_float() if money.has("cubes") else 0.0
	out["parts"] = BigNum.from_serialized(money["parts"]).to_float() if money.has("parts") else float((save.get("parts", []) as Array).size())
	if not ws.is_empty() and ws[cur] is Dictionary and CradleMode.CampaignParts.campaign(ws[cur]) and not CradleMode.CampaignParts.own(flags):
		var wallet := CradleMode.CampaignParts.receipt(prof)
		var checkpoint := CradleMode.CampaignParts.receipt(save)
		if int(checkpoint.get("rev", 0)) > int(wallet.get("rev", 0)):
			wallet = checkpoint
		if not wallet.is_empty():
			out["parts"] = BigNum.from_serialized(wallet["amount"]).to_float()
	out["saved_unix"] = maxf(float(save.get("saved_unix", 0.0)), float(prof.get("saved_unix", 0.0)))
	return out


## The profile's own name, or "Profile N".
static func display_name(prof: Dictionary, n: int) -> String:
	# Names already on disk (older builds, hand edits, cloud copies) get the same cleaning as typed ones.
	var raw: Variant = prof.get("name", "")
	var nm: String = clean_name(raw) if raw is String else ""
	return nm if nm != "" else TranslationServer.translate("Profile %d") % n


## A typed name made safe: trimmed, one line, at most `max_len` characters (pure).
static func clean_name(s: String, max_len: int = NAME_MAX) -> String:
	var t := RegEx.create_from_string(r"[\p{Cc}\p{Zl}\p{Zp}]").sub(s, " ", true).strip_edges()
	if t.length() <= max_len:
		return t
	# Never split an accented letter, flag pair or joined emoji at the limit.
	var cluster := RegEx.create_from_string(r"\X")
	var end := 0
	while end < max_len:
		var found := cluster.search(t, end)
		if not found or found.get_end() > max_len:
			break
		end = found.get_end()
	if end == 0:
		end = max_len  # one oversized cluster (a letter with stacked marks): keep it visible
	return t.left(end).strip_edges()


static func profile_file(n: int) -> String:
	return SaveManager.profile_dir(n).path_join(CradleMode.PROFILE_FILE)


## Reads profile n from disk (the live profile for the current one).
static func read_profile(n: int) -> Dictionary:
	if n == SaveManager.profile_slot and not CradleMode.profile.is_empty() and (FileAccess.file_exists(profile_file(n)) or not CradleMode.persist):
		return CradleMode.profile
	# Apply the same world selection as Continue before reading a parked
	# world's money or play time. A missing profile must still look empty.
	var saved := CradleMode.read_profile_copy(profile_file(n))  # [O012]
	return CradleMode.from_dict(saved) if not saved.is_empty() else {}


static func summary(n: int) -> Dictionary:
	if dev_summaries.has(n):
		return dev_summaries[n]
	var prof: Dictionary = read_profile(n)
	var slot: int = 0
	var ws: Array = prof.get("worlds", [])
	if not ws.is_empty():
		var cur: int = clampi(int(prof.get("current", 0)), 0, ws.size() - 1)
		slot = int((ws[cur] as Dictionary).get("slot", 0))
	var sp: String = SaveManager.profile_dir(n).path_join("slot_%d.save" % slot)
	var save := SaveManager.read_world(sp)
	var card := summary_from(prof, save, n)
	# An unreadable slot with no profile file must never offer an unconfirmed
	# Play action over files that may still be recoverable.
	if save.is_empty() and (FileAccess.file_exists(sp) or FileAccess.file_exists(sp + ".tmp")):
		card["empty"] = false
		card["unreadable"] = true
		card["starts_again"] = CradleMode.cut_landing_in(prof, 0, SaveManager.profile_dir(n))
	return card


## Whether somebody has played in profile n: it has a world's save (or one a crash left half-renamed).
static func played(n: int) -> bool:
	if dev_summaries.has(n):
		return not bool(dev_summaries[n]["empty"])
	var dir: String = SaveManager.profile_dir(n)
	if not DirAccess.dir_exists_absolute(dir):  # never played: no folder yet (listing it logs an error)
		return false
	for nm: String in DirAccess.get_files_at(dir):
		if nm.begins_with("slot_") and (nm.ends_with(".save") or nm.ends_with(".save.tmp")):
			return true
	return false


## Whether a new profile can go in slot n without asking: nothing there, or only a name (renamed, or
## started over and never played). A profile that lists several planets is never free, even when their
## saves are missing.
static func is_free(n: int) -> bool:
	return not played(n) and (read_profile(n).get("worlds", []) as Array).size() <= 1


## Renames profile n (written to its profile.save; it syncs to the cloud like any save).
static func rename(n: int, new_name: String) -> bool:
	var nm: String = clean_name(new_name)
	if nm == "" or profile_unreadable(n):
		return false
	if n == SaveManager.profile_slot:
		CradleMode.profile["name"] = nm
		if CradleMode.persist:
			return CradleMode.save_profile()
		return true
	var d: Dictionary = CradleMode.read_profile_copy(profile_file(n))  # [O012]
	if d.is_empty():  # no profile file at all (profile_unreadable above): a new, named profile
		d = CradleMode.default_profile()
	d["name"] = nm
	d["saved_unix"] = Time.get_unix_time_from_system()
	DirAccess.make_dir_recursive_absolute(SaveManager.profile_dir(n))
	var ok: bool = SaveManager.write_dict(profile_file(n), d)
	if ok:
		SteamService.on_saved(profile_file(n))
	return ok


## [O125] Profile n has profile files but none of them reads as a profile (torn, emptied
## or wrong-typed main, .tmp and .bak). A rename then writes nothing: it used to write a
## blank one-world profile over them and rotate the last copies away, so a later recovery
## (by hand or by a tool) had nothing left to work from.
static func profile_unreadable(n: int) -> bool:
	var p := profile_file(n)
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		if FileAccess.file_exists(p + ext):
			return CradleMode.read_profile_copy(p).is_empty()
	return false


## "2:05 h" style play time (pure).
static func hours(s: float) -> String:
	var m: int = int(s / 60.0)
	@warning_ignore("integer_division")
	return TranslationServer.translate("%d:%02d h") % [m / 60, m % 60]


## "23 Dec 18:05", in this computer's time.
static func date_text(unix: float) -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(unix + Time.get_time_zone_from_system().get("bias", 0) * 60))
	var months: Array[String] = []
	for m: String in [TranslationServer.translate("Jan"), TranslationServer.translate("Feb"), TranslationServer.translate("Mar"),
			TranslationServer.translate("Apr"), TranslationServer.translate("May"), TranslationServer.translate("Jun"),
			TranslationServer.translate("Jul"), TranslationServer.translate("Aug"), TranslationServer.translate("Sep"),
			TranslationServer.translate("Oct"), TranslationServer.translate("Nov"), TranslationServer.translate("Dec")]:
		months.append(m)
	return "%d %s %02d:%02d" % [dt["day"], months[int(dt["month"]) - 1], dt["hour"], dt["minute"]]


## A save set aside, or a side copy, still lies in profile n: a new game there would erase it.
static func has_kept(n: int) -> bool:
	var dir: String = SaveManager.profile_dir(n)
	if not DirAccess.dir_exists_absolute(dir):  # as in played(): listing a missing folder logs an error
		return false
	for nm: String in DirAccess.get_files_at(dir):
		var low: String = nm.to_lower()
		if low.begins_with("slot_") and (".save.broken" in low or ".save.v" in low or ".save.other" in low):
			return true
	return false
