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
	# The three currencies only (Cubes, Parts, Seeds), as numbers for the card.
	var money: Dictionary = save.get("currencies", {})
	for k: String in ["cubes", "seeds"]:
		out[k] = BigNum.from_serialized(money[k]).to_float() if money.has(k) else 0.0
	out["parts"] = BigNum.from_serialized(money["parts"]).to_float() if money.has("parts") else float((save.get("parts", []) as Array).size())
	if not ws.is_empty() and ws[cur] is Dictionary and CradleMode.CampaignParts.campaign(ws[cur]):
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
	var nm: String = str(prof.get("name", "")).strip_edges()
	return nm if nm != "" else TranslationServer.translate("Profile %d") % n


## A typed name made safe: trimmed, one line, at most NAME_MAX characters (pure).
static func clean_name(s: String) -> String:
	var t: String = s.replace("\n", " ").replace("\t", " ").strip_edges()
	return t.substr(0, NAME_MAX).strip_edges()


static func profile_file(n: int) -> String:
	return SaveManager.profile_dir(n).path_join(CradleMode.PROFILE_FILE)


## Reads profile n from disk (the live profile for the current one).
static func read_profile(n: int) -> Dictionary:
	if n == SaveManager.profile_slot and not CradleMode.profile.is_empty() and (FileAccess.file_exists(profile_file(n)) or not CradleMode.persist):
		return CradleMode.profile
	# Apply the same world selection as Continue before reading a parked
	# world's money or play time. A missing profile must still look empty.
	var saved := SaveManager.read_save(profile_file(n))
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
	return card


## Renames profile n (written to its profile.save; it syncs to the cloud like any save).
static func rename(n: int, new_name: String) -> bool:
	var nm: String = clean_name(new_name)
	if nm == "":
		return false
	if n == SaveManager.profile_slot:
		CradleMode.profile["name"] = nm
		if CradleMode.persist:
			return CradleMode.save_profile()
		return true
	var d: Dictionary = SaveManager.read_save(profile_file(n))
	if d.is_empty():
		d = CradleMode.default_profile()
	d["name"] = nm
	d["saved_unix"] = Time.get_unix_time_from_system()
	DirAccess.make_dir_recursive_absolute(SaveManager.profile_dir(n))
	var ok: bool = SaveManager.write_dict(profile_file(n), d)
	if ok:
		SteamService.on_saved(profile_file(n))
	return ok


## When a profile was last played, in local time, for the Profiles page: "Today, 19:30",
## "Yesterday, 08:05", "28 Nov, 19:30", "28 Nov 2025" (a year ago or more, or a clock set back);
## "" without a stamp. Reads the clock for the date shown only (see tests/test_offline_gone.gd).
static func played_on(saved_unix: float) -> String:
	if saved_unix <= 0.0:
		return ""
	var bias_s: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return played_on_at(saved_unix, Time.get_unix_time_from_system(), bias_s)


## played_on with the clock and the time zone (seconds east of UTC) passed in (pure).
static func played_on_at(saved_unix: float, now_unix: float, bias_s: int) -> String:
	if saved_unix <= 0.0:
		return ""
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(int(saved_unix) + bias_s)
	var n: Dictionary = Time.get_datetime_dict_from_unix_time(int(now_unix) + bias_s)
	var day_saved: int = floori((saved_unix + bias_s) / 86400.0)
	var day_now: int = floori((now_unix + bias_s) / 86400.0)
	var clock: String = "%02d:%02d" % [int(d["hour"]), int(d["minute"])]
	if day_saved == day_now:
		# TRANSLATORS: Profiles page, last played: "Today, 19:30".
		return TranslationServer.translate("Today, %s") % clock
	if day_saved == day_now - 1:
		# TRANSLATORS: Profiles page, last played: "Yesterday, 19:30".
		return TranslationServer.translate("Yesterday, %s") % clock
	var months: Array[String] = [TranslationServer.translate("Jan"), TranslationServer.translate("Feb"), TranslationServer.translate("Mar"),
		TranslationServer.translate("Apr"), TranslationServer.translate("May"), TranslationServer.translate("Jun"), TranslationServer.translate("Jul"),
		TranslationServer.translate("Aug"), TranslationServer.translate("Sep"), TranslationServer.translate("Oct"), TranslationServer.translate("Nov"),
		TranslationServer.translate("Dec")]
	var mon: String = months[clampi(int(d["month"]) - 1, 0, 11)]
	if int(d["year"]) == int(n["year"]) and day_saved < day_now:
		return "%d %s, %s" % [int(d["day"]), mon, clock]
	return "%d %s %d" % [int(d["day"]), mon, int(d["year"])]


## "2:05 h" style play time (pure).
static func hours(s: float) -> String:
	var m: int = int(s / 60.0)
	@warning_ignore("integer_division")
	return TranslationServer.translate("%d:%02d h") % [m / 60, m % 60]
